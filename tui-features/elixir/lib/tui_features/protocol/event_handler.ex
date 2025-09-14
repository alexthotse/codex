defmodule TUIFeatures.Protocol.EventHandler do
  @moduledoc """
  Event handler for processing protocol events and updating TUI state.

  This module handles all EventMsg types from the protocol, maps them to TUI state updates,
  manages error handling and user notifications, and routes events to appropriate components.
  """

  use GenServer
  require Logger

  alias TUIFeatures.Protocol.Types

  # Client API

  @doc """
  Starts the event handler.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Processes an event from the protocol.
  """
  @spec handle_event(Types.Event.t()) :: :ok
  def handle_event(event) do
    GenServer.cast(__MODULE__, {:handle_event, event})
  end

  @doc """
  Registers a component to receive specific event types.
  """
  @spec register_handler(atom(), pid()) :: :ok
  def register_handler(event_type, handler_pid) do
    GenServer.call(__MODULE__, {:register_handler, event_type, handler_pid})
  end

  @doc """
  Unregisters a component handler.
  """
  @spec unregister_handler(atom(), pid()) :: :ok
  def unregister_handler(event_type, handler_pid) do
    GenServer.call(__MODULE__, {:unregister_handler, event_type, handler_pid})
  end

  @doc """
  Gets the current event statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    state = %{
      handlers: %{},
      event_stats: %{
        total_events: 0,
        events_by_type: %{},
        errors: [],
        last_event_at: nil
      },
      error_handlers: []
    }

    Logger.info("EventHandler initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:register_handler, event_type, handler_pid}, _from, state) do
    new_handlers = Map.update(
      state.handlers,
      event_type,
      [handler_pid],
      fn pids -> [handler_pid | pids] |> Enum.uniq() end
    )

    Logger.debug("Registered handler for #{event_type}: #{inspect(handler_pid)}")
    {:reply, :ok, %{state | handlers: new_handlers}}
  end

  @impl true
  def handle_call({:unregister_handler, event_type, handler_pid}, _from, state) do
    new_handlers = Map.update(
      state.handlers,
      event_type,
      [],
      fn pids -> Enum.reject(pids, &(&1 == handler_pid)) end
    )

    Logger.debug("Unregistered handler for #{event_type}: #{inspect(handler_pid)}")
    {:reply, :ok, %{state | handlers: new_handlers}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.event_stats, state}
  end

  @impl true
  def handle_cast({:handle_event, event}, state) do
    Logger.debug("Processing event: #{event.id}")

    # Update statistics
    event_type = get_event_type(event.msg)
    new_stats = %{
      state.event_stats |
      total_events: state.event_stats.total_events + 1,
      events_by_type: Map.update(state.event_stats.events_by_type, event_type, 1, &(&1 + 1)),
      last_event_at: DateTime.utc_now()
    }

    # Process the event
    case process_event(event, state) do
      {:ok, new_state} ->
        {:noreply, %{new_state | event_stats: new_stats}}

      {:error, reason} ->
        Logger.error("Failed to process event #{event.id}: #{inspect(reason)}")
        error_stats = %{new_stats | errors: [reason | new_stats.errors] |> Enum.take(10)}
        {:noreply, %{state | event_stats: error_stats}}
    end
  end

  # Private functions

  defp process_event(event, state) do
    try do
      # Route event to appropriate handlers
      route_event(event, state)

      # Handle event-specific processing
      handle_event_specific(event.msg, state)

      {:ok, state}
    rescue
      e ->
        Logger.error("Exception processing event #{event.id}: #{inspect(e)}")
        {:error, {:exception, e}}
    end
  end

  defp route_event(event, state) do
    event_type = get_event_type(event.msg)

    # Send to registered handlers
    case Map.get(state.handlers, event_type, []) do
      [] ->
        Logger.debug("No handlers registered for event type: #{event_type}")

      handlers ->
        Enum.each(handlers, fn handler_pid ->
          send(handler_pid, {:protocol_event, event})
        end)
    end

    # Send to wildcard handlers
    case Map.get(state.handlers, :all, []) do
      [] -> :ok
      wildcard_handlers ->
        Enum.each(wildcard_handlers, fn handler_pid ->
          send(handler_pid, {:protocol_event, event})
        end)
    end
  end

  defp handle_event_specific(event_msg, state) do
    case event_msg do
      {:error, error_event} ->
        handle_error_event(error_event, state)

      {:task_started, task_event} ->
        handle_task_started_event(task_event, state)

      {:task_complete, task_event} ->
        handle_task_complete_event(task_event, state)

      {:token_count, token_event} ->
        handle_token_count_event(token_event, state)

      {:agent_message, message_event} ->
        handle_agent_message_event(message_event, state)

      {:user_message, message_event} ->
        handle_user_message_event(message_event, state)

      {:agent_message_delta, delta_event} ->
        handle_agent_message_delta_event(delta_event, state)

      {:agent_reasoning, reasoning_event} ->
        handle_agent_reasoning_event(reasoning_event, state)

      {:session_configured, session_event} ->
        handle_session_configured_event(session_event, state)

      {:exec_command_begin, exec_event} ->
        handle_exec_command_begin_event(exec_event, state)

      {:exec_command_output_delta, delta_event} ->
        handle_exec_command_output_delta_event(delta_event, state)

      {:exec_command_end, end_event} ->
        handle_exec_command_end_event(end_event, state)

      {:exec_approval_request, approval_event} ->
        handle_exec_approval_request_event(approval_event, state)

      {:apply_patch_approval_request, patch_event} ->
        handle_patch_approval_request_event(patch_event, state)

      {:mcp_tool_call_begin, mcp_event} ->
        handle_mcp_tool_call_begin_event(mcp_event, state)

      {:mcp_tool_call_end, mcp_event} ->
        handle_mcp_tool_call_end_event(mcp_event, state)

      {:shutdown_complete} ->
        handle_shutdown_complete_event(state)

      _ ->
        Logger.debug("Unhandled event type: #{inspect(event_msg)}")
    end
  end

  # Event-specific handlers

  defp handle_error_event(%Types.ErrorEvent{message: message}, _state) do
    Logger.error("Protocol error: #{message}")
    # TODO: Send notification to UI
    :ok
  end

  defp handle_task_started_event(%Types.TaskStartedEvent{model_context_window: window}, _state) do
    Logger.info("Task started with context window: #{inspect(window)}")
    # TODO: Update UI task status
    :ok
  end

  defp handle_task_complete_event(%Types.TaskCompleteEvent{last_agent_message: message}, _state) do
    Logger.info("Task completed")
    if message do
      Logger.debug("Last agent message: #{message}")
    end
    # TODO: Update UI task status and show completion
    :ok
  end

  defp handle_token_count_event(%Types.TokenCountEvent{info: info}, _state) do
    if info do
      Logger.debug("Token usage - Total: #{info.total_token_usage.total_tokens}, Last: #{info.last_token_usage.total_tokens}")
      # TODO: Update UI token display
    end
    :ok
  end

  defp handle_agent_message_event(%Types.AgentMessageEvent{message: message}, _state) do
    Logger.debug("Agent message: #{String.slice(message, 0, 100)}...")
    # TODO: Add message to chat display
    :ok
  end

  defp handle_user_message_event(%Types.UserMessageEvent{message: message, kind: kind}, _state) do
    Logger.debug("User message (#{inspect(kind)}): #{String.slice(message, 0, 100)}...")
    # TODO: Add message to chat display
    :ok
  end

  defp handle_agent_message_delta_event(%Types.AgentMessageDeltaEvent{delta: delta}, _state) do
    # TODO: Stream delta to chat display
    :ok
  end

  defp handle_agent_reasoning_event(%Types.AgentReasoningEvent{text: text}, _state) do
    Logger.debug("Agent reasoning: #{String.slice(text, 0, 100)}...")
    # TODO: Update reasoning display
    :ok
  end

  defp handle_session_configured_event(%Types.SessionConfiguredEvent{
    session_id: session_id,
    model: model,
    reasoning_effort: effort
  }, _state) do
    Logger.info("Session configured: #{session_id} with model #{model} (effort: #{inspect(effort)})")
    # TODO: Update UI session info
    :ok
  end

  defp handle_exec_command_begin_event(%Types.ExecCommandBeginEvent{
    call_id: call_id,
    command: command,
    cwd: cwd
  }, _state) do
    Logger.info("Command started: #{inspect(command)} in #{cwd}")
    # TODO: Show command execution indicator
    :ok
  end

  defp handle_exec_command_output_delta_event(%Types.ExecCommandOutputDeltaEvent{
    call_id: call_id,
    stream: stream,
    chunk: chunk
  }, _state) do
    # TODO: Stream output to terminal display
    :ok
  end

  defp handle_exec_command_end_event(%Types.ExecCommandEndEvent{
    call_id: call_id,
    exit_code: exit_code,
    stdout: stdout,
    stderr: stderr
  }, _state) do
    Logger.info("Command completed with exit code: #{exit_code}")
    if stderr != "" do
      Logger.warn("Command stderr: #{stderr}")
    end
    # TODO: Update command display with results
    :ok
  end

  defp handle_exec_approval_request_event(%Types.ExecApprovalRequestEvent{
    call_id: call_id,
    command: command,
    cwd: cwd,
    reason: reason
  }, _state) do
    Logger.info("Command approval requested: #{inspect(command)}")
    if reason do
      Logger.info("Reason: #{reason}")
    end
    # TODO: Show approval dialog to user
    :ok
  end

  defp handle_patch_approval_request_event(%Types.ApplyPatchApprovalRequestEvent{
    call_id: call_id,
    changes: changes,
    reason: reason
  }, _state) do
    Logger.info("Patch approval requested with #{map_size(changes)} changes")
    if reason do
      Logger.info("Reason: #{reason}")
    end
    # TODO: Show patch approval dialog
    :ok
  end

  defp handle_mcp_tool_call_begin_event(%Types.McpToolCallBeginEvent{
    call_id: call_id,
    invocation: invocation
  }, _state) do
    Logger.info("MCP tool call started: #{invocation.tool} on #{invocation.server}")
    # TODO: Show tool call indicator
    :ok
  end

  defp handle_mcp_tool_call_end_event(%Types.McpToolCallEndEvent{
    call_id: call_id,
    invocation: invocation,
    duration: duration,
    result: result
  }, _state) do
    case result do
      {:ok, _} -> Logger.info("MCP tool call completed successfully")
      {:error, error} -> Logger.error("MCP tool call failed: #{error}")
    end
    # TODO: Update tool call status
    :ok
  end

  defp handle_shutdown_complete_event(_state) do
    Logger.info("Shutdown complete")
    # TODO: Handle application shutdown
    :ok
  end

  # Helper functions

  defp get_event_type(event_msg) do
    case event_msg do
      {:error, _} -> :error
      {:task_started, _} -> :task_started
      {:task_complete, _} -> :task_complete
      {:token_count, _} -> :token_count
      {:agent_message, _} -> :agent_message
      {:user_message, _} -> :user_message
      {:agent_message_delta, _} -> :agent_message_delta
      {:agent_reasoning, _} -> :agent_reasoning
      {:session_configured, _} -> :session_configured
      {:exec_command_begin, _} -> :exec_command_begin
      {:exec_command_output_delta, _} -> :exec_command_output_delta
      {:exec_command_end, _} -> :exec_command_end
      {:exec_approval_request, _} -> :exec_approval_request
      {:apply_patch_approval_request, _} -> :apply_patch_approval_request
      {:mcp_tool_call_begin, _} -> :mcp_tool_call_begin
      {:mcp_tool_call_end, _} -> :mcp_tool_call_end
      {:shutdown_complete} -> :shutdown_complete
      _ -> :unknown
    end
  end
end
