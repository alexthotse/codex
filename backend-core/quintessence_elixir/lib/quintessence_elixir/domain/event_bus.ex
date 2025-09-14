defmodule QuintessenceElixir.EventBus do
  @moduledoc """
  Event Bus GenServer for pub/sub messaging between components.
  Provides asynchronous event routing, filtering, and persistence.
  """

  use GenServer
  require Logger

  defmodule Event do
    @moduledoc """
    Event data structure.
    """
    defstruct [
      :id,
      :type,
      :payload,
      :source,
      :timestamp,
      :correlation_id,
      :metadata
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Publish an event to the bus.
  """
  def publish(event_type, payload, opts \\ []) do
    GenServer.cast(__MODULE__, {:publish, event_type, payload, opts})
  end

  @doc """
  Subscribe to events of a specific type.
  """
  def subscribe(event_type, subscriber_pid \\ self()) do
    GenServer.call(__MODULE__, {:subscribe, event_type, subscriber_pid})
  end

  @doc """
  Unsubscribe from events.
  """
  def unsubscribe(event_type, subscriber_pid \\ self()) do
    GenServer.call(__MODULE__, {:unsubscribe, event_type, subscriber_pid})
  end

  @doc """
  Get event history for a type.
  """
  def get_event_history(event_type, limit \\ 100) do
    GenServer.call(__MODULE__, {:get_event_history, event_type, limit})
  end

  @doc """
  Broadcast an event to all subscribers.
  """
  def broadcast(event) do
    GenServer.cast(__MODULE__, {:broadcast, event})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Event Bus")

    # Initialize ETS tables
    :ets.new(:event_subscribers, [:named_table, :bag, :protected])
    :ets.new(:event_history, [:named_table, :ordered_set, :protected])

    # Start event processing
    Process.send_after(self(), :process_events, 100)

    {:ok, %{event_queue: :queue.new(), processing: false, next_event_id: 1}}
  end

  @impl true
  def handle_call({:subscribe, event_type, subscriber_pid}, _from, state) do
    # Monitor the subscriber to clean up dead processes
    Process.monitor(subscriber_pid)

    # Add subscription
    :ets.insert(:event_subscribers, {event_type, subscriber_pid})

    Logger.info("Process #{inspect(subscriber_pid)} subscribed to #{event_type}")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:unsubscribe, event_type, subscriber_pid}, _from, state) do
    :ets.match_delete(:event_subscribers, {event_type, subscriber_pid})
    Logger.info("Process #{inspect(subscriber_pid)} unsubscribed from #{event_type}")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_event_history, event_type, limit}, _from, state) do
    # Get recent events of this type
    events = :ets.select(:event_history, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :type, :"$2"}, {:const, event_type}}
      ], [:"$2"]}
    ])

    # Sort by timestamp (most recent first) and limit
    recent_events = events
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(limit)

    {:reply, recent_events, state}
  end

  @impl true
  def handle_cast({:publish, event_type, payload, opts}, state) do
    correlation_id = Keyword.get(opts, :correlation_id, generate_correlation_id())
    source = Keyword.get(opts, :source, self())
    metadata = Keyword.get(opts, :metadata, %{})

    event = %Event{
      id: generate_event_id(state.next_event_id),
      type: event_type,
      payload: payload,
      source: source,
      timestamp: DateTime.utc_now(),
      correlation_id: correlation_id,
      metadata: metadata
    }

    # Add to processing queue
    new_queue = :queue.in(event, state.event_queue)
    new_state = %{state | event_queue: new_queue, next_event_id: state.next_event_id + 1}

    # Trigger processing if not already processing
    if not state.processing do
      Process.send_after(self(), :process_events, 0)
      {:noreply, %{new_state | processing: true}}
    else
      {:noreply, new_state}
    end
  end

  @impl true
  def handle_cast({:broadcast, event}, state) do
    # Store event in history
    :ets.insert(:event_history, {event.timestamp, event})

    # Get subscribers for this event type
    subscribers = :ets.lookup(:event_subscribers, event.type)

    # Send event to all subscribers
    Enum.each(subscribers, fn {_type, subscriber_pid} ->
      send(subscriber_pid, {:event, event})
    end)

    Logger.debug("Broadcasted event #{event.type} to #{length(subscribers)} subscribers")
    {:noreply, state}
  end

  @impl true
  def handle_info(:process_events, state) do
    case :queue.out(state.event_queue) do
      {{:value, event}, new_queue} ->
        # Broadcast the event
        broadcast(event)

        # Continue processing
        Process.send_after(self(), :process_events, 0)
        {:noreply, %{state | event_queue: new_queue, processing: true}}

      {:empty, _queue} ->
        # No more events to process
        {:noreply, %{state | processing: false}}
    end
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    # Remove all subscriptions for the dead process
    :ets.match_delete(:event_subscribers, {:_, pid})
    Logger.info("Cleaned up subscriptions for dead process #{inspect(pid)}")
    {:noreply, state}
  end

  # Helper Functions

  defp generate_event_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "event_#{timestamp}_#{next_id}"
  end

  defp generate_correlation_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  # Convenience functions for common events

  @doc """
  Publish a session event.
  """
  def publish_session_event(session_id, event_type, payload) do
    publish("session.#{event_type}", payload, source: self(), metadata: %{session_id: session_id})
  end

  @doc """
  Publish a task event.
  """
  def publish_task_event(task_id, event_type, payload) do
    publish("task.#{event_type}", payload, source: self(), metadata: %{task_id: task_id})
  end

  @doc """
  Publish a turn event.
  """
  def publish_turn_event(turn_id, event_type, payload) do
    publish("turn.#{event_type}", payload, source: self(), metadata: %{turn_id: turn_id})
  end

  @doc """
  Subscribe to session events.
  """
  def subscribe_to_sessions(subscriber_pid \\ self()) do
    subscribe("session.*", subscriber_pid)
  end

  @doc """
  Subscribe to task events.
  """
  def subscribe_to_tasks(subscriber_pid \\ self()) do
    subscribe("task.*", subscriber_pid)
  end

  @doc """
  Subscribe to turn events.
  """
  def subscribe_to_turns(subscriber_pid \\ self()) do
    subscribe("turn.*", subscriber_pid)
  end
end
