defmodule QuintessenceElixir.IntegrationTest do
  use ExUnit.Case, async: false
  alias QuintessenceElixir.{SessionManager, TaskManager, TurnProcessor, ToolExecutor}

  setup do
    # Clean up ETS tables before each test
    :ets.delete_all_objects(:sessions)
    :ets.delete_all_objects(:tasks)
    :ets.delete_all_objects(:turns)
    :ets.delete_all_objects(:tool_executions)
    :ets.delete_all_objects(:active_executions)
    :ok
  end

  describe "end-to-end session and task workflow" do
    test "complete session lifecycle with task execution" do
      # 1. Create a session
      user_id = "integration_test_user"
      config = %{model: "gpt-4", temperature: 0.7}

      {:ok, session} = SessionManager.create_session(user_id, config)
      assert session.user_id == user_id
      assert session.state == :active

      # 2. Create a task for the session
      task_type = "analysis"
      payload = %{data: "integration test data"}

      {:ok, task} = TaskManager.create_task(session.id, task_type, payload)
      assert task.session_id == session.id
      assert task.type == task_type
      assert task.status == :queued

      # 3. Process a turn for the session
      input = "Please analyze this data and run a command"

      # Mock the AI response to include tool calls
      turn_result = %{
        content: "I'll analyze the data and run a command for you.",
        model: "gpt-4",
        usage: %{prompt_tokens: 50, completion_tokens: 30, total_tokens: 80},
        tool_calls: [
          %{type: "command", command: "ls", args: ["-la"]},
          %{type: "file_operation", operation: "read", path: "/tmp/test.txt"}
        ]
      }

      # Simulate turn processing (in real implementation, this would call AI)
      {:ok, processed_result} = simulate_turn_processing(session.id, input, turn_result)

      # 4. Verify turn was processed
      {:ok, turns} = TurnProcessor.list_session_turns(session.id)
      assert length(turns) == 1

      turn = hd(turns)
      assert turn.session_id == session.id
      assert turn.input == input
      assert turn.status == :completed
      assert length(turn.tools_used) == 2  # Two tool calls

      # 5. Verify tool executions were recorded
      stats = ToolExecutor.get_stats()
      assert stats.total >= 2  # At least 2 tool executions

      # 6. Verify session is still active
      {:ok, updated_session} = SessionManager.get_session(session.id)
      assert updated_session.state == :active
    end
  end

  describe "concurrent session handling" do
    test "multiple sessions can operate concurrently" do
      # Create multiple sessions
      sessions = Enum.map(1..5, fn i ->
        {:ok, session} = SessionManager.create_session("user_#{i}")
        session
      end)

      # Create tasks for each session
      tasks = Enum.map(sessions, fn session ->
        {:ok, task} = TaskManager.create_task(session.id, "test_task", %{index: session.id})
        task
      end)

      # Verify all sessions and tasks exist
      all_sessions = SessionManager.list_sessions()
      assert length(all_sessions) == 5

      # Verify tasks are distributed across sessions
      session_task_counts = Enum.reduce(tasks, %{}, fn task, acc ->
        Map.update(acc, task.session_id, 1, &(&1 + 1))
      end)

      assert map_size(session_task_counts) == 5  # Each session has one task
      assert Enum.all?(session_task_counts, fn {_session_id, count} -> count == 1 end)
    end
  end

  describe "error handling and recovery" do
    test "session recovers from task failures" do
      # Create session
      {:ok, session} = SessionManager.create_session("test_user")

      # Create a task that will fail
      {:ok, task} = TaskManager.create_task(session.id, "failing_task", %{will_fail: true})

      # Simulate task failure
      TaskManager.update_task_status(task.id, :failed, nil, "Simulated failure")

      # Verify session is still active
      {:ok, updated_session} = SessionManager.get_session(session.id)
      assert updated_session.state == :active

      # Verify task status
      {:ok, failed_task} = TaskManager.get_task(task.id)
      assert failed_task.status == :failed
      assert failed_task.error == "Simulated failure"

      # Create another task to verify session continues to work
      {:ok, new_task} = TaskManager.create_task(session.id, "recovery_task", %{data: "test"})
      assert new_task.status == :queued
    end
  end

  # Helper functions

  defp simulate_turn_processing(session_id, input, mock_result) do
    # Simulate the turn processing pipeline
    turn_id = "turn_#{System.system_time(:millisecond)}"

    # Create turn record
    turn = %QuintessenceElixir.TurnProcessor.Turn{
      id: turn_id,
      session_id: session_id,
      status: :processing,
      input: input,
      tools_used: [],
      created_at: DateTime.utc_now(),
      started_at: DateTime.utc_now(),
      timeout: 300
    }

    # Store turn
    :ets.insert(:turns, {turn_id, turn})

    # Process tool calls
    processed_result = process_mock_tool_calls(mock_result, turn_id, session_id)

    # Update turn with result
    updated_turn = %{
      turn |
      status: :completed,
      output: processed_result,
      completed_at: DateTime.utc_now()
    }

    :ets.insert(:turns, {turn_id, updated_turn})

    {:ok, processed_result}
  end

  defp process_mock_tool_calls(ai_response, turn_id, session_id) do
    tool_results = Enum.map(ai_response.tool_calls || [], fn tool_call ->
      case tool_call.type do
        "command" ->
          # Simulate command execution
          {:ok, execution_id} = ToolExecutor.execute_command(
            tool_call.command,
            tool_call.args || [],
            timeout: 10,
            approval_required: false
          )

          %{type: "command", execution_id: execution_id, status: "completed"}

        "file_operation" ->
          # Simulate file operation
          {:ok, execution_id} = ToolExecutor.execute_file_operation(
            tool_call.operation,
            tool_call.path,
            nil,
            approval_required: false
          )

          %{type: "file_operation", execution_id: execution_id, status: "completed"}

        _ ->
          %{type: tool_call.type, status: "unknown", error: "Unsupported tool type"}
      end
    end)

    # Return response with tool results
    %{ai_response |
      tools_used: tool_results,
      tool_calls: nil
    }
  end
end
