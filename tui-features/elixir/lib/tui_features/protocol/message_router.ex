defmodule TUIFeatures.Protocol.MessageRouter do
  @moduledoc """
  Message router for handling message routing, prioritization, and performance monitoring.

  This module routes incoming messages to appropriate handlers, manages outgoing message queuing,
  handles protocol version compatibility, and provides performance monitoring capabilities.
  """

  use GenServer
  require Logger

  alias TUIFeatures.Protocol.Types
  alias TUIFeatures.Protocol.EventHandler

  # Client API

  @doc """
  Starts the message router.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Routes an event to the appropriate handlers.
  """
  @spec route_event(Types.Event.t()) :: :ok
  def route_event(event) do
    GenServer.cast(__MODULE__, {:route_event, event})
  end

  @doc """
  Queues an outgoing message with specified priority.
  """
  @spec queue_message(term(), Types.message_priority()) :: :ok
  def queue_message(message, priority \\ :normal) do
    GenServer.cast(__MODULE__, {:queue_message, message, priority})
  end

  @doc """
  Gets routing statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Registers a route for specific message types.
  """
  @spec register_route(atom(), pid()) :: :ok
  def register_route(message_type, handler_pid) do
    GenServer.call(__MODULE__, {:register_route, message_type, handler_pid})
  end

  @doc """
  Checks protocol version compatibility.
  """
  @spec check_version_compatibility(Types.protocol_version()) :: {:ok, boolean()} | {:error, term()}
  def check_version_compatibility(version) do
    GenServer.call(__MODULE__, {:check_version_compatibility, version})
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    config = Keyword.get(opts, :config, %{})

    state = %{
      config: config,
      routes: %{},
      message_queues: %{
        critical: :queue.new(),
        high: :queue.new(),
        normal: :queue.new(),
        low: :queue.new()
      },
      stats: %{
        messages_routed: 0,
        messages_queued: 0,
        routing_errors: 0,
        avg_routing_time: 0,
        last_activity: nil
      },
      protocol_versions: %{
        supported: ["1.0", "1.1"],
        current: "1.1"
      },
      performance_monitor: %{
        enabled: Keyword.get(config, :performance_monitoring, true),
        routing_times: [],
        max_samples: 1000
      }
    }

    Logger.info("MessageRouter initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:register_route, message_type, handler_pid}, _from, state) do
    new_routes = Map.update(
      state.routes,
      message_type,
      [handler_pid],
      fn pids -> [handler_pid | pids] |> Enum.uniq() end
    )

    Logger.debug("Registered route for #{message_type}: #{inspect(handler_pid)}")
    {:reply, :ok, %{state | routes: new_routes}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_call({:check_version_compatibility, version}, _from, state) do
    compatible = version in state.protocol_versions.supported
    {:reply, {:ok, compatible}, state}
  end

  @impl true
  def handle_cast({:route_event, event}, state) do
    start_time = if state.performance_monitor.enabled do
      System.monotonic_time(:microsecond)
    else
      nil
    end

    case route_message(event, state) do
      {:ok, new_state} ->
        end_time = if state.performance_monitor.enabled do
          System.monotonic_time(:microsecond)
        else
          nil
        end

        routing_time = if start_time && end_time do
          end_time - start_time
        else
          0
        end

        updated_stats = update_performance_stats(state.stats, routing_time, state.performance_monitor)
        final_state = %{new_state | stats: updated_stats}

        {:noreply, final_state}

      {:error, reason} ->
        Logger.error("Failed to route event #{event.id}: #{inspect(reason)}")
        error_stats = %{state.stats |
          routing_errors: state.stats.routing_errors + 1,
          last_activity: DateTime.utc_now()
        }
        {:noreply, %{state | stats: error_stats}}
    end
  end

  @impl true
  def handle_cast({:queue_message, message, priority}, state) do
    queue = Map.get(state.message_queues, priority, :queue.new())
    new_queue = :queue.in(message, queue)
    new_queues = Map.put(state.message_queues, priority, new_queue)

    new_stats = %{state.stats |
      messages_queued: state.stats.messages_queued + 1,
      last_activity: DateTime.utc_now()
    }

    Logger.debug("Queued message with priority #{priority}")
    {:noreply, %{state | message_queues: new_queues, stats: new_stats}}
  end

  @impl true
  def handle_info(:process_queues, state) do
    # Process queued messages in priority order
    new_state = process_message_queues(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:send_message, message}, state) do
    # Send message via protocol client
    # This would typically call ProtocolClient.send_message/1
    Logger.debug("Sending queued message: #{inspect(message)}")
    {:noreply, state}
  end

  # Private functions

  defp route_message(event, state) do
    try do
      # Determine message type for routing
      message_type = get_message_type(event.msg)

      # Find registered handlers
      handlers = Map.get(state.routes, message_type, []) ++
                 Map.get(state.routes, :all, [])

      if handlers == [] do
        Logger.debug("No handlers registered for message type: #{message_type}")
      else
        # Route to all registered handlers
        Enum.each(handlers, fn handler_pid ->
          send(handler_pid, {:routed_message, event})
        end)
      end

      # Always route to EventHandler for general processing
      EventHandler.handle_event(event)

      new_stats = %{state.stats |
        messages_routed: state.stats.messages_routed + 1,
        last_activity: DateTime.utc_now()
      }

      {:ok, %{state | stats: new_stats}}
    rescue
      e ->
        Logger.error("Exception routing message #{event.id}: #{inspect(e)}")
        {:error, {:routing_exception, e}}
    end
  end

  defp get_message_type(event_msg) do
    case event_msg do
      {:error, _} -> :error
      {:task_started, _} -> :task_lifecycle
      {:task_complete, _} -> :task_lifecycle
      {:token_count, _} -> :usage
      {:agent_message, _} -> :conversation
      {:user_message, _} -> :conversation
      {:agent_message_delta, _} -> :conversation
      {:agent_reasoning, _} -> :reasoning
      {:session_configured, _} -> :session
      {:exec_command_begin, _} -> :command_execution
      {:exec_command_output_delta, _} -> :command_execution
      {:exec_command_end, _} -> :command_execution
      {:exec_approval_request, _} -> :approval
      {:apply_patch_approval_request, _} -> :approval
      {:mcp_tool_call_begin, _} -> :mcp
      {:mcp_tool_call_end, _} -> :mcp
      {:shutdown_complete} -> :system
      _ -> :unknown
    end
  end

  defp process_message_queues(state) do
    # Process messages in priority order
    priorities = [:critical, :high, :normal, :low]

    Enum.reduce(priorities, state, fn priority, acc_state ->
      queue = Map.get(acc_state.message_queues, priority)
      case :queue.out(queue) do
        {{:value, message}, new_queue} ->
          # Send message
          Process.send_after(self(), {:send_message, message}, 0)
          new_queues = Map.put(acc_state.message_queues, priority, new_queue)
          %{acc_state | message_queues: new_queues}

        {:empty, _} ->
          acc_state
      end
    end)
  end

  defp update_performance_stats(stats, routing_time, monitor) do
    if monitor.enabled && routing_time > 0 do
      new_times = [routing_time | monitor.routing_times] |> Enum.take(monitor.max_samples)
      avg_time = Enum.sum(new_times) / length(new_times)

      %{stats |
        avg_routing_time: avg_time,
        performance_monitor: %{monitor | routing_times: new_times}
      }
    else
      stats
    end
  end

  # Protocol version compatibility checking

  defmodule VersionChecker do
    @moduledoc """
    Handles protocol version compatibility checking and negotiation.
    """

    @supported_versions ["1.0", "1.1", "2.0-alpha"]
    @current_version "1.1"

    @doc """
    Checks if a protocol version is compatible.
    """
    @spec compatible?(String.t()) :: boolean()
    def compatible?(version) do
      version in @supported_versions
    end

    @doc """
    Gets the current protocol version.
    """
    @spec current_version() :: String.t()
    def current_version do
      @current_version
    end

    @doc """
    Gets all supported versions.
    """
    @spec supported_versions() :: [String.t()]
    def supported_versions do
      @supported_versions
    end

    @doc """
    Negotiates the best protocol version from a list of client-supported versions.
    """
    @spec negotiate_version([String.t()]) :: {:ok, String.t()} | {:error, :no_compatible_version}
    def negotiate_version(client_versions) do
      # Find the highest version that both client and server support
      compatible_versions = client_versions -- (client_versions -- @supported_versions)

      case compatible_versions do
        [] ->
          {:error, :no_compatible_version}

        versions ->
          # Return the highest compatible version
          {:ok, Enum.max(versions, &version_compare/2)}
      end
    end

    defp version_compare(v1, v2) do
      # Simple version comparison (could be enhanced for semantic versioning)
      case {String.split(v1, "."), String.split(v2, ".")} do
        {[maj1, min1 | _], [maj2, min2 | _]} ->
          case {String.to_integer(maj1), String.to_integer(min1)} do
            {maj1_int, min1_int} when maj1_int > maj2_int -> true
            {maj1_int, min1_int} when maj1_int < maj2_int -> false
            {_, min1_int} when min1_int > min2_int -> true
            _ -> false
          end

        _ ->
          v1 > v2
      end
    end
  end
end
