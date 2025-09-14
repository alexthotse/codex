defmodule QuintessenceElixir.MessageProcessor do
  @moduledoc """
  Message Processor GenServer for processing incoming protocol messages.
  Handles message validation, routing, and response coordination.
  """

  use GenServer
  require Logger

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Process an incoming message.
  """
  def process_message(connection_id, message) do
    GenServer.cast(__MODULE__, {:process_message, connection_id, message})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Message Processor")
    {:ok, %{processed_count: 0}}
  end

  @impl true
  def handle_cast({:process_message, connection_id, message}, state) do
    # Validate message
    case validate_message(message) do
      {:ok, validated_message} ->
        # Route message to appropriate handler
        route_message(connection_id, validated_message)
        new_count = state.processed_count + 1
        {:noreply, %{state | processed_count: new_count}}
      {:error, errors} ->
        # Send validation error response
        QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
          type: "error",
          error: "Validation failed",
          details: errors
        })
        {:noreply, state}
    end
  end

  # Helper Functions

  defp validate_message(message) do
    # Basic message validation
    cond do
      not is_map(message) ->
        {:error, ["Message must be a JSON object"]}
      not Map.has_key?(message, "type") ->
        {:error, ["Message must have a 'type' field"]}
      not is_binary(message["type"]) ->
        {:error, ["Message 'type' must be a string"]}
      true ->
        {:ok, message}
    end
  end

  defp route_message(connection_id, %{"type" => type} = message) do
    # Route based on message type
    case type do
      "ping" ->
        handle_ping(connection_id, message)
      "create_session" ->
        handle_create_session(connection_id, message)
      "process_turn" ->
        handle_process_turn(connection_id, message)
      "create_task" ->
        handle_create_task(connection_id, message)
      "get_session_status" ->
        handle_get_session_status(connection_id, message)
      "list_sessions" ->
        handle_list_sessions(connection_id, message)
      _ ->
        QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
          type: "error",
          error: "Unknown message type: #{type}"
        })
    end
  end

  # Message Handlers

  defp handle_ping(connection_id, _message) do
    QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
      type: "pong",
      timestamp: DateTime.utc_now()
    })
  end

  defp handle_create_session(connection_id, message) do
    user_id = message["user_id"] || "anonymous"
    config = message["config"] || %{}

    case QuintessenceElixir.SessionManager.create_session(user_id, config) do
      {:ok, session} ->
        QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
          type: "session_created",
          session_id: session.id,
          config: session.config
        })
      {:error, reason} ->
        QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
          type: "error",
          error: reason
        })
    end
  end

  defp handle_process_turn(connection_id, message) do
    session_id = message["session_id"]
    input = message["input"]

    if session_id && input do
      # Process turn asynchronously
      Task.async(fn ->
        case QuintessenceElixir.TurnProcessor.process_turn(session_id, input) do
          {:ok, result} ->
            QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
              type: "turn_completed",
              session_id: session_id,
              result: result
            })
          {:error, error} ->
            QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
              type: "turn_failed",
              session_id: session_id,
              error: inspect(error)
            })
        end
      end)
    else
      QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
        type: "error",
        error: "Missing session_id or input"
      })
    end
  end

  defp handle_create_task(connection_id, message) do
    session_id = message["session_id"]
    task_type = message["task_type"]
    payload = message["payload"] || %{}

    if session_id && task_type do
      case QuintessenceElixir.TaskManager.create_task(session_id, task_type, payload) do
        {:ok, task} ->
          QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
            type: "task_created",
            task_id: task.id,
            status: task.status
          })
        {:error, reason} ->
          QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
            type: "error",
            error: reason
          })
      end
    else
      QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
        type: "error",
        error: "Missing session_id or task_type"
      })
    end
  end

  defp handle_get_session_status(connection_id, message) do
    session_id = message["session_id"]

    if session_id do
      case QuintessenceElixir.SessionManager.get_session(session_id) do
        {:ok, session} ->
          QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
            type: "session_status",
            session_id: session.id,
            status: session.state,
            last_activity: session.last_activity
          })
        {:error, :session_not_found} ->
          QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
            type: "error",
            error: "Session not found"
          })
      end
    else
      QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
        type: "error",
        error: "Missing session_id"
      })
    end
  end

  defp handle_list_sessions(connection_id, _message) do
    sessions = QuintessenceElixir.SessionManager.list_sessions()

    session_list = Enum.map(sessions, fn session ->
      %{
        id: session.id,
        user_id: session.user_id,
        state: session.state,
        created_at: session.created_at,
        last_activity: session.last_activity
      }
    end)

    QuintessenceElixir.ProtocolServer.send_to_connection(connection_id, %{
      type: "sessions_list",
      sessions: session_list
    })
  end
end
