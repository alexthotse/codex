defmodule QuintessenceElixir.TaskManagerTest do
  use ExUnit.Case, async: false
  alias QuintessenceElixir.TaskManager

  setup do
    # Clean up ETS tables before each test
    :ets.delete_all_objects(:tasks)
    :ets.delete_all_objects(:task_queue)
    :ets.delete_all_objects(:active_executions)
    :ok
  end

  describe "create_task/4" do
    test "creates a task with valid parameters" do
      session_id = "session_123"
      type = "analysis"
      payload = %{data: "test"}

      {:ok, task} = TaskManager.create_task(session_id, type, payload)

      assert task.id =~ ~r/^task_/
      assert task.type == type
      assert task.session_id == session_id
      assert task.status == :queued
      assert task.payload == payload
      assert task.priority == :normal
      assert task.retry_count == 0
    end

    test "creates task with custom options" do
      session_id = "session_123"
      type = "analysis"
      payload = %{data: "test"}
      opts = [priority: :high, timeout: 120, max_retries: 5]

      {:ok, task} = TaskManager.create_task(session_id, type, payload, opts)

      assert task.priority == :high
      assert task.timeout == 120
      assert task.max_retries == 5
    end
  end

  describe "get_task/1" do
    test "returns task when found" do
      {:ok, task} = TaskManager.create_task("session_123", "analysis", %{data: "test"})

      {:ok, retrieved_task} = TaskManager.get_task(task.id)

      assert retrieved_task.id == task.id
      assert retrieved_task.type == task.type
    end

    test "returns error when task not found" do
      assert {:error, :task_not_found} = TaskManager.get_task("nonexistent")
    end
  end

  describe "cancel_task/1" do
    test "cancels a queued task" do
      {:ok, task} = TaskManager.create_task("session_123", "analysis", %{data: "test"})

      :ok = TaskManager.cancel_task(task.id)

      {:ok, cancelled_task} = TaskManager.get_task(task.id)
      assert cancelled_task.status == :cancelled
    end

    test "returns error for nonexistent task" do
      assert {:error, :task_not_found} = TaskManager.cancel_task("nonexistent")
    end
  end

  describe "list_session_tasks/1" do
    test "returns tasks for specific session" do
      session_id = "session_123"

      {:ok, task1} = TaskManager.create_task(session_id, "analysis", %{data: "test1"})
      {:ok, task2} = TaskManager.create_task(session_id, "search", %{data: "test2"})
      {:ok, _task3} = TaskManager.create_task("other_session", "analysis", %{data: "test3"})

      tasks = TaskManager.list_session_tasks(session_id)

      assert length(tasks) == 2
      task_ids = Enum.map(tasks, & &1.id)
      assert task1.id in task_ids
      assert task2.id in task_ids
    end

    test "returns empty list when no tasks for session" do
      assert [] = TaskManager.list_session_tasks("nonexistent_session")
    end
  end

  describe "get_stats/0" do
    test "returns task statistics" do
      {:ok, _task1} = TaskManager.create_task("session_123", "analysis", %{data: "test1"})
      {:ok, _task2} = TaskManager.create_task("session_123", "search", %{data: "test2"})

      stats = TaskManager.get_stats()

      assert stats.total == 2
      assert stats.active == 0
      assert stats.completed == 0
      assert stats.failed == 0
    end
  end

  describe "update_task_status/3" do
    test "updates task status to completed" do
      {:ok, task} = TaskManager.create_task("session_123", "analysis", %{data: "test"})
      result = %{output: "completed successfully"}

      TaskManager.update_task_status(task.id, :completed, result)

      {:ok, updated_task} = TaskManager.get_task(task.id)
      assert updated_task.status == :completed
      assert updated_task.result == result
      assert updated_task.completed_at != nil
    end

    test "updates task status to failed" do
      {:ok, task} = TaskManager.create_task("session_123", "analysis", %{data: "test"})
      error = "Task failed"

      TaskManager.update_task_status(task.id, :failed, nil, error)

      {:ok, updated_task} = TaskManager.get_task(task.id)
      assert updated_task.status == :failed
      assert updated_task.error == error
      assert updated_task.completed_at != nil
    end

    test "ignores nonexistent task" do
      # Should not crash
      TaskManager.update_task_status("nonexistent", :completed, %{})
    end
  end
end
