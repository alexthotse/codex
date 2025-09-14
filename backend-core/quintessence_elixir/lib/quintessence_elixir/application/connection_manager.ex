defmodule QuintessenceElixir.ConnectionManager do
  @moduledoc """
  Connection Manager GenServer for managing TUI client connections.
  Handles connection lifecycle, monitoring, and cleanup.
  """

  use GenServer
  require Logger

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new connection.
  """
  def register_connection(pid, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:register_connection, pid, metadata})
  end

  @doc """
  Get connection info.
  """
  def get_connection(connection_id) do
    GenServer.call(__MODULE__, {:get_connection, connection_id})
  end

  @doc """
  List all active connections.
  """
  def list_connections do
    GenServer.call(__MODULE__, :list_connections)
  end

  @doc """
  Force disconnect a connection.
  """
  def disconnect_connection(connection_id) do
    GenServer.call(__MODULE__, {:disconnect_connection, connection_id})
  end

  @doc """
  Get connection statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Connection Manager")

    # Initialize ETS table for connections
    :ets.new(:connection_info, [:named_table, :set, :protected])

    # Start cleanup timer
    Process.send_after(self(), :cleanup_stale_connections, 30_000)  # 30 seconds

    {:ok, %{connections: %{}, next_id: 1, stats: %{total: 0, active: 0, disconnected: 0}}}
  end

  @impl true
  def handle_call({:register_connection, pid, metadata}, _from, state) do
    connection_id = generate_connection_id(state.next_id)

    connection_info = %{
      id: connection_id,
      pid: pid,
      connected_at: DateTime.utc_now(),
      last_seen: DateTime.utc_now(),
      metadata: metadata,
      status: :active
    }

    # Store in ETS
    :ets.insert(:connection_info, {connection_id, connection_info})

    # Monitor the connection process
    Process.monitor(pid)

    new_stats = Map.update!(state.stats, :total, &(&1 + 1))
    new_stats = Map.update!(new_stats, :active, &(&1 + 1))

    Logger.info("Registered connection #{connection_id} for process #{inspect(pid)}")

    new_state = %{state | next_id: state.next_id + 1, stats: new_stats}

    {:reply, {:ok, connection_id}, new_state}
  end

  @impl true
  def handle_call({:get_connection, connection_id}, _from, state) do
    case :ets.lookup(:connection_info, connection_id) do
      [{^connection_id, connection}] -> {:reply, {:ok, connection}, state}
      [] -> {:reply, {:error, :connection_not_found}, state}
    end
  end

  @impl true
  def handle_call(:list_connections, _from, state) do
    connections = :ets.tab2list(:connection_info)
    connection_list = Enum.map(connections, fn {_id, conn} -> conn end)
    {:reply, connection_list, state}
  end

  @impl true
  def handle_call({:disconnect_connection, connection_id}, _from, state) do
    case :ets.lookup(:connection_info, connection_id) do
      [{^connection_id, connection}] ->
        # Kill the connection process
        Process.exit(connection.pid, :disconnect)

        # Update status
        updated_connection = %{connection | status: :disconnected}
        :ets.insert(:connection_info, {connection_id, updated_connection})

        new_stats = Map.update!(state.stats, :active, &max(0, &1 - 1))
        new_stats = Map.update!(new_stats, :disconnected, &(&1 + 1))

        Logger.info("Disconnected connection #{connection_id}")
        {:reply, :ok, %{state | stats: new_stats}}
      [] ->
        {:reply, {:error, :connection_not_found}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
    # Find the connection that died
    case :ets.select(:connection_info, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :pid, :"$2"}, {:const, pid}}
      ], [:"$1"]}
    ]) do
      [connection_id] ->
        case :ets.lookup(:connection_info, connection_id) do
          [{^connection_id, connection}] ->
            updated_connection = %{
              connection |
              status: :disconnected,
              metadata: Map.put(connection.metadata, :disconnect_reason, reason)
            }
            :ets.insert(:connection_info, {connection_id, updated_connection})

            new_stats = Map.update!(state.stats, :active, &max(0, &1 - 1))
            new_stats = Map.update!(new_stats, :disconnected, &(&1 + 1))

            Logger.info("Connection #{connection_id} died: #{inspect(reason)}")
            {:noreply, %{state | stats: new_stats}}
          [] ->
            {:noreply, state}
        end
      [] ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:cleanup_stale_connections, state) do
    # Find connections that haven't been seen for more than 5 minutes
    stale_threshold = DateTime.add(DateTime.utc_now(), -300, :second)

    stale_connections = :ets.select(:connection_info, [
      {{:"$1", :"$2"}, [
        {:andalso,
          {:==, {:map_get, :status, :"$2"}, {:const, :active}},
          {:<, {:map_get, :last_seen, :"$2"}, {:const, stale_threshold}}
        }
      ], [:"$1"]}
    ])

    # Mark stale connections as disconnected
    Enum.each(stale_connections, fn connection_id ->
      case :ets.lookup(:connection_info, connection_id) do
        [{^connection_id, connection}] ->
          updated_connection = %{
            connection |
            status: :stale,
            metadata: Map.put(connection.metadata, :disconnect_reason, :stale)
          }
          :ets.insert(:connection_info, {connection_id, updated_connection})

          Logger.warning("Marked connection #{connection_id} as stale")
        [] -> :ok
      end
    end)

    if length(stale_connections) > 0 do
      new_stats = Map.update!(state.stats, :active, &max(0, &1 - length(stale_connections)))
      new_stats = Map.update!(new_stats, :disconnected, &(&1 + length(stale_connections)))

      # Schedule next cleanup
      Process.send_after(self(), :cleanup_stale_connections, 30_000)
      {:noreply, %{state | stats: new_stats}}
    else
      # Schedule next cleanup
      Process.send_after(self(), :cleanup_stale_connections, 30_000)
      {:noreply, state}
    end
  end

  # Helper Functions

  defp generate_connection_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "conn_#{timestamp}_#{next_id}"
  end

  # Public API for updating connection activity

  @doc """
  Update the last seen timestamp for a connection.
  """
  def update_activity(connection_id) do
    GenServer.cast(__MODULE__, {:update_activity, connection_id})
  end

  @impl true
  def handle_cast({:update_activity, connection_id}, state) do
    case :ets.lookup(:connection_info, connection_id) do
      [{^connection_id, connection}] ->
        updated_connection = %{connection | last_seen: DateTime.utc_now()}
        :ets.insert(:connection_info, {connection_id, updated_connection})
      [] ->
        Logger.warning("Attempted to update activity for unknown connection #{connection_id}")
    end
    {:noreply, state}
  end
end
