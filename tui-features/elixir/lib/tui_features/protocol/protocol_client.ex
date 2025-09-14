defmodule TUIFeatures.Protocol.ProtocolClient do
  @moduledoc """
  Protocol client for bidirectional communication with the backend.

  This module manages the connection to the backend, handles message serialization/deserialization,
  implements connection management and reconnection logic, and provides a clean API for
  sending submissions and receiving events.
  """

  use GenServer
  require Logger

  alias TUIFeatures.Protocol.Types
  alias TUIFeatures.Protocol.MessageRouter

  # Client API

  @doc """
  Starts the protocol client.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Sends a submission to the backend.
  """
  @spec send_submission(Types.Submission.t()) :: :ok | {:error, term()}
  def send_submission(submission) do
    GenServer.call(__MODULE__, {:send_submission, submission})
  end

  @doc """
  Gets the current connection state.
  """
  @spec get_connection_state() :: Types.connection_state()
  def get_connection_state do
    GenServer.call(__MODULE__, :get_connection_state)
  end

  @doc """
  Forces a reconnection attempt.
  """
  @spec reconnect() :: :ok
  def reconnect do
    GenServer.cast(__MODULE__, :reconnect)
  end

  @doc """
  Gets connection statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    transport = Keyword.get(opts, :transport, :channel)
    config = Keyword.get(opts, :config, %{})

    state = %{
      transport: transport,
      config: config,
      connection_state: :disconnected,
      connection_pid: nil,
      message_queue: :queue.new(),
      pending_submissions: %{},
      stats: %{
        messages_sent: 0,
        messages_received: 0,
        connection_attempts: 0,
        last_connected_at: nil,
        errors: []
      },
      reconnect_timer: nil,
      reconnect_attempts: 0,
      max_reconnect_attempts: Keyword.get(config, :max_reconnect_attempts, 10),
      reconnect_interval: Keyword.get(config, :reconnect_interval, 1000)
    }

    Logger.info("ProtocolClient initialized with transport: #{transport}")

    # Start connection attempt
    {:ok, state, {:continue, :connect}}
  end

  @impl true
  def handle_continue(:connect, state) do
    case connect_transport(state.transport, state.config) do
      {:ok, connection_pid} ->
        Logger.info("Successfully connected to backend")
        new_state = %{state |
          connection_state: :connected,
          connection_pid: connection_pid,
          stats: %{state.stats |
            connection_attempts: state.stats.connection_attempts + 1,
            last_connected_at: DateTime.utc_now()
          },
          reconnect_attempts: 0
        }
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Failed to connect to backend: #{inspect(reason)}")
        new_state = %{state |
          connection_state: :failed,
          stats: %{state.stats |
            connection_attempts: state.stats.connection_attempts + 1,
            errors: [reason | state.stats.errors] |> Enum.take(10)
          }
        }
        {:noreply, schedule_reconnect(new_state)}
    end
  end

  @impl true
  def handle_call({:send_submission, submission}, _from, state) do
    case state.connection_state do
      :connected ->
        case send_message(submission, state) do
          :ok ->
            submission_id = submission.id
            new_state = %{state |
              pending_submissions: Map.put(state.pending_submissions, submission_id, submission),
              stats: %{state.stats | messages_sent: state.stats.messages_sent + 1}
            }
            {:reply, :ok, new_state}

          {:error, reason} ->
            Logger.error("Failed to send submission #{submission.id}: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      _ ->
        # Queue message for later sending
        new_state = %{state |
          message_queue: :queue.in(submission, state.message_queue)
        }
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_connection_state, _from, state) do
    {:reply, state.connection_state, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_cast(:reconnect, state) do
    Logger.info("Manual reconnection requested")
    {:noreply, %{state | connection_state: :disconnected}, {:continue, :connect}}
  end

  @impl true
  def handle_info({:transport_message, message}, state) do
    case Jason.decode(message) do
      {:ok, decoded} ->
        case parse_event(decoded) do
          {:ok, event} ->
            # Route the event through the message router
            MessageRouter.route_event(event)
            new_state = %{state |
              stats: %{state.stats | messages_received: state.stats.messages_received + 1}
            }
            {:noreply, new_state}

          {:error, reason} ->
            Logger.error("Failed to parse event: #{inspect(reason)}")
            {:noreply, state}
        end

      {:error, reason} ->
        Logger.error("Failed to decode JSON message: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:transport_connected, _pid}, state) do
    Logger.info("Transport connection established")
    new_state = %{state |
      connection_state: :connected,
      stats: %{state.stats |
        last_connected_at: DateTime.utc_now()
      }
    }

    # Send queued messages
    {:noreply, send_queued_messages(new_state)}
  end

  @impl true
  def handle_info({:transport_disconnected, reason}, state) do
    Logger.warn("Transport disconnected: #{inspect(reason)}")
    new_state = %{state |
      connection_state: :disconnected,
      connection_pid: nil
    }
    {:noreply, schedule_reconnect(new_state)}
  end

  @impl true
  def handle_info({:transport_error, error}, state) do
    Logger.error("Transport error: #{inspect(error)}")
    new_state = %{state |
      stats: %{state.stats |
        errors: [error | state.stats.errors] |> Enum.take(10)
      }
    }
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:reconnect_timeout, state) do
    Logger.info("Attempting reconnection...")
    {:noreply, %{state | reconnect_timer: nil}, {:continue, :connect}}
  end

  # Private functions

  defp connect_transport(:channel, config) do
    # Connect via Elixir channels (for local communication)
    connect_channel_transport(config)
  end

  defp connect_transport(:tcp, config) do
    # Connect via TCP
    connect_tcp_transport(config)
  end

  defp connect_transport(:websocket, config) do
    # Connect via WebSocket
    connect_websocket_transport(config)
  end

  defp connect_transport(:stdio, config) do
    # Connect via stdin/stdout
    connect_stdio_transport(config)
  end

  defp connect_channel_transport(_config) do
    # Implementation for channel-based transport
    # This would typically involve connecting to a named process or registry
    {:error, :not_implemented}
  end

  defp connect_tcp_transport(config) do
    host = Keyword.get(config, :host, "localhost")
    port = Keyword.get(config, :port, 8080)

    # Implementation for TCP transport
    # This would involve establishing a TCP connection
    Logger.info("Connecting to TCP: #{host}:#{port}")
    {:error, :not_implemented}
  end

  defp connect_websocket_transport(config) do
    url = Keyword.get(config, :url, "ws://localhost:8080/ws")

    # Implementation for WebSocket transport
    # This would involve establishing a WebSocket connection
    Logger.info("Connecting to WebSocket: #{url}")
    {:error, :not_implemented}
  end

  defp connect_stdio_transport(_config) do
    # Implementation for stdio transport
    # This would involve setting up stdin/stdout communication
    Logger.info("Connecting via stdio")
    {:error, :not_implemented}
  end

  defp send_message(message, state) do
    with {:ok, json} <- Jason.encode(message) do
      # Send via the appropriate transport
      send_via_transport(json, state)
    end
  end

  defp send_via_transport(_json, _state) do
    # Implementation depends on transport type
    {:error, :not_implemented}
  end

  defp parse_event(decoded) do
    # Parse the decoded JSON into an Event struct
    # This would involve pattern matching on the decoded structure
    try do
      event = %Types.Event{
        id: decoded["id"],
        msg: parse_event_msg(decoded["msg"])
      }
      {:ok, event}
    rescue
      e -> {:error, {:parse_error, e}}
    end
  end

  defp parse_event_msg(msg_data) do
    # Parse event message based on type
    # This is a simplified version - full implementation would handle all event types
    case msg_data["type"] do
      "error" ->
        {:error, %Types.ErrorEvent{message: msg_data["message"]}}

      "task_started" ->
        {:task_started, %Types.TaskStartedEvent{model_context_window: msg_data["model_context_window"]}}

      "agent_message" ->
        {:agent_message, %Types.AgentMessageEvent{message: msg_data["message"]}}

      _ ->
        # Default case for unhandled event types
        {:error, %Types.ErrorEvent{message: "Unknown event type: #{msg_data["type"]}"}}
    end
  end

  defp schedule_reconnect(state) do
    if state.reconnect_attempts < state.max_reconnect_attempts do
      interval = state.reconnect_interval * :math.pow(2, state.reconnect_attempts)
      timer = Process.send_after(self(), :reconnect_timeout, trunc(interval))
      %{state |
        connection_state: :reconnecting,
        reconnect_timer: timer,
        reconnect_attempts: state.reconnect_attempts + 1
      }
    else
      Logger.error("Max reconnection attempts reached")
      %{state | connection_state: :failed}
    end
  end

  defp send_queued_messages(state) do
    # Send all queued messages
    case :queue.out(state.message_queue) do
      {{:value, submission}, new_queue} ->
        case send_message(submission, state) do
          :ok ->
            send_queued_messages(%{state | message_queue: new_queue})
          {:error, _reason} ->
            # Re-queue the message and stop sending
            %{state | message_queue: :queue.in_r(submission, new_queue)}
        end

      {:empty, _queue} ->
        state
    end
  end
end
