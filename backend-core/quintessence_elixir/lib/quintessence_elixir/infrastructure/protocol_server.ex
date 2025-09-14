defmodule QuintessenceElixir.ProtocolServer do
  @moduledoc """
  Protocol Server GenServer for handling TUI communication.
  Manages bidirectional message passing, serialization, and connection handling.
  """

  use GenServer
  require Logger

  defmodule Connection do
    @moduledoc """
    Connection data structure.
    """
    defstruct [
      :id,
      :pid,
      :session_id,
      :connected_at,
      :last_activity,
      :metadata
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new TUI connection.
  """
  def register_connection(connection_pid, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:register_connection, connection_pid, metadata})
  end

  @doc """
  Send a message to a specific connection.
  """
  def send_to_connection(connection_id, message) do
    GenServer.cast(__MODULE__, {:send_to_connection, connection_id, message})
  end

  @doc """
  Broadcast a message to all connections.
  """
  def broadcast_message(message, exclude_connection_id \\ nil) do
    GenServer.cast(__MODULE__, {:broadcast_message, message, exclude_connection_id})
  end

  @doc """
  Send a message to all connections for a specific session.
  """
  def send_to_session(session_id, message) do
    GenServer.cast(__MODULE__, {:send_to_session, session_id, message})
  end

  @doc """
  Handle incoming message from TUI.
  """
  def handle_incoming_message(connection_id, message) do
    GenServer.cast(__MODULE__, {:handle_incoming_message, connection_id, message})
  end

  @doc """
  Unregister a connection.
  """
  def unregister_connection(connection_id) do
    GenServer.call(__MODULE__, {:unregister_connection, connection_id})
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
    Logger.info("Starting Protocol Server")

    # Initialize ETS table for connections
    :ets.new(:connections, [:named_table, :set, :protected])

    # Subscribe to event bus for internal events
    QuintessenceElixir.EventBus.subscribe_to_sessions()
    QuintessenceElixir.EventBus.subscribe_to_tasks()
    QuintessenceElixir.EventBus.subscribe_to_turns()

    {:ok, %{connections: %{}, next_connection_id: 1, stats: %{total_connections: 0, active_connections: 0, messages_received: 0, messages_sent: 0}}}
  end

  @impl true
  def handle_call({:register_connection, connection_pid, metadata}, _from, state) do
    connection_id = generate_connection_id(state.next_connection_id)

    connection = %Connection{
      id: connection_id,
      pid: connection_pid,
      session_id: nil,
      connected_at: DateTime.utc_now(),
      last_activity: DateTime.utc_now(),
      metadata: metadata
    }

    # Store connection
    :ets.insert(:connections, {connection_id, connection})

    # Monitor the connection process
    Process.monitor(connection_pid)

    new_stats = Map.update!(state.stats, :total_connections, &(&1 + 1))
    new_stats = Map.update!(new_stats, :active_connections, &(&1 + 1))

    Logger.info("Registered connection #{connection_id}")

    new_state = %{state | next_connection_id: state.next_connection_id + 1, stats: new_stats}

    {:reply, {:ok, connection_id}, new_state}
  end

  @impl true
  def handle_call({:unregister_connection, connection_id}, _from, state) do
    case :ets.lookup(:connections, connection_id) do
      [{^connection_id, connection}] ->
        :ets.delete(:connections, connection_id)

        new_stats = Map.update!(state.stats, :active_connections, &max(0, &1 - 1))

        Logger.info("Unregistered connection #{connection_id}")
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
  def handle_cast({:send_to_connection, connection_id, message}, state) do
    case :ets.lookup(:connections, connection_id) do
      [{^connection_id, connection}] ->
        send_message_to_connection(connection, message)
        new_stats = Map.update!(state.stats, :messages_sent, &(&1 + 1))
        {:noreply, %{state | stats: new_stats}}
      [] ->
        Logger.warning("Attempted to send message to unknown connection #{connection_id}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:broadcast_message, message, exclude_connection_id}, state) do
    connections = :ets.tab2list(:connections)

    sent_count = Enum.reduce(connections, 0, fn {_id, connection}, acc ->
      if connection.id != exclude_connection_id do
        send_message_to_connection(connection, message)
        acc + 1
      else
        acc
      end
    end)

    new_stats = Map.update!(state.stats, :messages_sent, &(&1 + sent_count))

    Logger.debug("Broadcasted message to #{sent_count} connections")
    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def handle_cast({:send_to_session, session_id, message}, state) do
    # Find all connections for this session
    session_connections = :ets.select(:connections, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :session_id, :"$2"}, {:const, session_id}}
      ], [:"$2"]}
    ])

    sent_count = Enum.reduce(session_connections, 0, fn connection, acc ->
      send_message_to_connection(connection, message)
      acc + 1
    end)

    new_stats = Map.update!(state.stats, :messages_sent, &(&1 + sent_count))

    Logger.debug("Sent message to #{sent_count} connections for session #{session_id}")
    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def handle_cast({:handle_incoming_message, connection_id, message}, state) do
    new_stats = Map.update!(state.stats, :messages_received, &(&1 + 1))

    # Update connection activity
    case :ets.lookup(:connections, connection_id) do
      [{^connection_id, connection}] ->
        updated_connection = %{connection | last_activity: DateTime.utc_now()}
        :ets.insert(:connections, {connection_id, updated_connection})
      [] ->
        Logger.warning("Received message from unknown connection #{connection_id}")
    end

    # Process the incoming message
    process_incoming_message(connection_id, message)

    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    # Find and remove the dead connection
    case :ets.select(:connections, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :pid, :"$2"}, {:const, pid}}
      ], [:"$1"]}
    ]) do
      [connection_id] ->
        :ets.delete(:connections, connection_id)
        new_stats = Map.update!(state.stats, :active_connections, &max(0, &1 - 1))

        Logger.info("Connection #{connection_id} disconnected")
        {:noreply, %{state | stats: new_stats}}
      [] ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:event, event}, state) do
    # Forward internal events to TUI connections
    broadcast_event_to_tui(event)
    {:noreply, state}
  end

  # Helper Functions

  defp generate_connection_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "conn_#{timestamp}_#{next_id}"
  end

  defp send_message_to_connection(connection, message) do
    # Serialize message for TUI
    serialized_message = serialize_message(message)

    # Send to connection process
    send(connection.pid, {:protocol_message, serialized_message})
  end

  defp serialize_message(message) do
    # Convert internal message format to TUI protocol format
    # This would handle JSON serialization, message type encoding, etc.
    Jason.encode!(message)
  end

  defp process_incoming_message(connection_id, message) do
    # Deserialize and route incoming message
    case deserialize_message(message) do
      {:ok, parsed_message} ->
        route_message(connection_id, parsed_message)
      {:error, error} ->
        Logger.error("Failed to deserialize message from #{connection_id}: #{inspect(error)}")
        # Send error response back to connection
        send_to_connection(connection_id, %{type: "error", error: "Invalid message format"})
    end
  end

  defp deserialize_message(message) do
    # Parse incoming message from TUI
    Jason.decode(message)
  end

  defp route_message(connection_id, %{"type" => "create_session"} = message) do
    # Handle session creation
    user_id = message["user_id"] || "anonymous"
    config = message["config"] || %{}

    case QuintessenceElixir.SessionManager.create_session(user_id, config) do
      {:ok, session} ->
        # Associate connection with session
        update_connection_session(connection_id, session.id)

        # Send success response
        send_to_connection(connection_id, %{
          type: "session_created",
          session_id: session.id,
          config: session.config
        })

        # Publish event
        QuintessenceElixir.EventBus.publish_session_event(session.id, "created", %{user_id: user_id})
      {:error, reason} ->
        send_to_connection(connection_id, %{type: "error", error: reason})
    end
  end

  defp route_message(connection_id, %{"type" => "process_turn"} = message) do
    session_id = message["session_id"]
    input = message["input"]

    if session_id && input do
      # Process turn asynchronously
      Task.async(fn ->
        case QuintessenceElixir.TurnProcessor.process_turn(session_id, input) do
          {:ok, result} ->
            send_to_connection(connection_id, %{
              type: "turn_completed",
              session_id: session_id,
              result: result
            })
          {:error, error} ->
            send_to_connection(connection_id, %{
              type: "turn_failed",
              session_id: session_id,
              error: inspect(error)
            })
        end
      end)
    else
      send_to_connection(connection_id, %{type: "error", error: "Missing session_id or input"})
    end
  end

  defp route_message(connection_id, %{"type" => "create_task"} = message) do
    session_id = message["session_id"]
    task_type = message["task_type"]
    payload = message["payload"] || %{}

    if session_id && task_type do
      case QuintessenceElixir.TaskManager.create_task(session_id, task_type, payload) do
        {:ok, task} ->
          send_to_connection(connection_id, %{
            type: "task_created",
            task_id: task.id,
            status: task.status
          })
        {:error, reason} ->
          send_to_connection(connection_id, %{type: "error", error: reason})
      end
    else
      send_to_connection(connection_id, %{type: "error", error: "Missing session_id or task_type"})
    end
  end

  defp route_message(_connection_id, message) do
    Logger.warning("Unknown message type: #{inspect(message)}")
  end

  defp update_connection_session(connection_id, session_id) do
    case :ets.lookup(:connections, connection_id) do
      [{^connection_id, connection}] ->
        updated_connection = %{connection | session_id: session_id}
        :ets.insert(:connections, {connection_id, updated_connection})
      [] -> :ok
    end
  end

  defp broadcast_event_to_tui(event) do
    # Convert internal event to TUI message format
    tui_message = %{
      type: "event",
      event_type: event.type,
      payload: event.payload,
      timestamp: event.timestamp,
      correlation_id: event.correlation_id
    }

    # Send to all relevant connections
    case event.type do
      "session." <> _ -> broadcast_message(tui_message)
      "task." <> _ -> broadcast_message(tui_message)
      "turn." <> _ -> broadcast_message(tui_message)
      _ -> :ok  # Don't broadcast unknown event types
    end
  end
end
