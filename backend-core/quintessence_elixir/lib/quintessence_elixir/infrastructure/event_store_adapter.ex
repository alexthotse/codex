defmodule QuintessenceElixir.Infrastructure.EventStoreAdapter do
  @moduledoc """
  Event store adapter implementing the EventStore port using ETS for in-memory storage.
  In production, this would be replaced with a proper event store like EventStoreDB.
  """

  @behaviour QuintessenceElixir.Ports.EventStore

  use GenServer

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl QuintessenceElixir.Ports.EventStore
  def append_events(stream_id, events) do
    GenServer.call(__MODULE__, {:append_events, stream_id, events})
  end

  @impl QuintessenceElixir.Ports.EventStore
  def read_events(stream_id) do
    GenServer.call(__MODULE__, {:read_events, stream_id})
  end

  @impl QuintessenceElixir.Ports.EventStore
  def read_events_from_version(stream_id, version) do
    GenServer.call(__MODULE__, {:read_events_from_version, stream_id, version})
  end

  # Server callbacks

  @impl GenServer
  def init(_opts) do
    # Create ETS table for event storage
    :ets.new(:event_store, [:named_table, :ordered_set, :protected])
    {:ok, %{}}
  end

  @impl GenServer
  def handle_call({:append_events, stream_id, events}, _from, state) do
    result = do_append_events(stream_id, events)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:read_events, stream_id}, _from, state) do
    result = do_read_events(stream_id)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:read_events_from_version, stream_id, version}, _from, state) do
    result = do_read_events_from_version(stream_id, version)
    {:reply, result, state}
  end

  # Private functions

  defp do_append_events(stream_id, events) do
    try do
      # Get current version for the stream
      current_version = get_stream_version(stream_id)

      # Add version and timestamp to events
      versioned_events = Enum.with_index(events, current_version + 1)
      |> Enum.map(fn {event, version} ->
        Map.put(event, :version, version)
        |> Map.put(:timestamp, DateTime.utc_now())
        |> Map.put(:stream_id, stream_id)
      end)

      # Store events
      Enum.each(versioned_events, fn event ->
        key = {stream_id, event.version}
        :ets.insert(:event_store, {key, event})
      end)

      :ok
    rescue
      e -> {:error, e}
    end
  end

  defp do_read_events(stream_id) do
    try do
      events = :ets.match_object(:event_store, {{stream_id, :_}, :_})
      |> Enum.map(fn {_key, event} -> event end)
      |> Enum.sort_by(& &1.version)

      {:ok, events}
    rescue
      e -> {:error, e}
    end
  end

  defp do_read_events_from_version(stream_id, version) do
    try do
      events = :ets.match_object(:event_store, {{stream_id, :_}, :_})
      |> Enum.map(fn {_key, event} -> event end)
      |> Enum.filter(&(&1.version >= version))
      |> Enum.sort_by(& &1.version)

      {:ok, events}
    rescue
      e -> {:error, e}
    end
  end

  defp get_stream_version(stream_id) do
    case :ets.match_object(:event_store, {{stream_id, :_}, :_}) do
      [] -> 0
      events ->
        events
        |> Enum.map(fn {_key, event} -> event.version end)
        |> Enum.max()
    end
  end
end
