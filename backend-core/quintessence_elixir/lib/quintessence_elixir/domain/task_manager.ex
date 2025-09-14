defmodule QuintessenceElixir.TaskManager do
  @moduledoc """
  Task Manager GenServer for managing background tasks and operations.
  Handles task creation, execution, state tracking, and resource allocation.
  """

  use GenServer
  require Logger

  defmodule Task do
    @moduledoc """
    Task data structure.
    """
    defstruct [
      :id,
      :type,
      :session_id,
      :status,
      :priority,
      :payload,
      :result,
      :error,
      :created_at,
      :started_at,
      :completed_at,
      :timeout,
      :retry_count,
      :max_retries,
      :worker_pid
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new task.
  """
  def create_task(session_id, type, payload, opts \\ []) do
    GenServer.call(__MODULE__, {:create_task, session_id, type, payload, opts})
  end

  @doc """
  Get task by ID.
  """
  def get_task(task_id) do
    GenServer.call(__MODULE__, {:get_task, task_id})
  end

  @doc """
  Cancel a task.
  """
  def cancel_task(task_id) do
    GenServer.call(__MODULE__, {:cancel_task, task_id})
  end

  @doc """
  List tasks for a session.
  """
  def list_session_tasks(session_id) do
    GenServer.call(__MODULE__, {:list_session_tasks, session_id})
  end

  @doc """
  Get task statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Update task status (internal use).
  """
  def update_task_status(task_id, status, result \\ nil, error \\ nil) do
    GenServer.cast(__MODULE__, {:update_task_status, task_id, status, result, error})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Task Manager")

    # Initialize optimized ETS tables for task storage
    :ets.new(:tasks, [
      :named_table,
      :set,
      :protected,
      read_concurrency: true,
      write_concurrency: :auto,
      decentralized_counters: true
    ])

    # Optimized task queue with priority ordering
    :ets.new(:task_queue, [
      :named_table,
      :ordered_set,
      :protected,
      read_concurrency: true
    ])

    # Task status index for faster queries
    :ets.new(:task_status_index, [
      :named_table,
      :bag,
      :protected,
      read_concurrency: true
    ])

    # Task session index for faster session-based queries
    :ets.new(:task_session_index, [
      :named_table,
      :bag,
      :protected,
      read_concurrency: true
    ])

    # Start task execution monitor
    Process.send_after(self(), :process_queue, 100)

    {:ok, %{
      next_id: 1,
      active_workers: %{},
      stats: %{total: 0, active: 0, completed: 0, failed: 0, cache_hits: 0, cache_misses: 0}
    }}
  end

  @impl true
  def handle_call({:create_task, session_id, type, payload, opts}, _from, state) do
    task_id = generate_task_id(state.next_id)

    priority = Keyword.get(opts, :priority, :normal)
    timeout = Keyword.get(opts, :timeout, 300)  # 5 minutes default
    max_retries = Keyword.get(opts, :max_retries, 3)

    task = %Task{
      id: task_id,
      type: type,
      session_id: session_id,
      status: :queued,
      priority: priority,
      payload: payload,
      created_at: DateTime.utc_now(),
      timeout: timeout,
      retry_count: 0,
      max_retries: max_retries
    }

    # Store task in optimized ETS tables
    :ets.insert(:tasks, {task_id, task})

    # Update indexes for faster queries
    :ets.insert(:task_status_index, {task.status, task_id})
    :ets.insert(:task_session_index, {session_id, task_id})

    # Add to priority queue with optimized ordering
    priority_value = priority_to_value(priority)
    :ets.insert(:task_queue, {{priority_value, task.created_at, task_id}, task_id})

    # Cache task for fast access
    QuintessenceElixir.CacheManager.put("task:#{task_id}", task,
      ttl: 1800, # 30 minutes TTL
      tags: ["task", "session:#{session_id}", "status:#{task.status}"]
    )

    Logger.info("Created task #{task_id} of type #{type} for session #{session_id}")

    new_state = %{state | next_id: state.next_id + 1, stats: Map.update!(state.stats, :total, &(&1 + 1))}

    {:reply, {:ok, task}, new_state}
  end

  @impl true
  def handle_call({:get_task, task_id}, _from, state) do
    # Try cache first for better performance
    case QuintessenceElixir.CacheManager.get("task:#{task_id}") do
      nil ->
        # Cache miss, lookup in ETS
        case :ets.lookup(:tasks, task_id) do
          [{^task_id, task}] ->
            # Cache the result for future requests
            QuintessenceElixir.CacheManager.put("task:#{task_id}", task,
              ttl: 900, # 15 minutes TTL
              tags: ["task", "session:#{task.session_id}", "status:#{task.status}"]
            )
            {:reply, {:ok, task}, %{state | stats: Map.update!(state.stats, :cache_misses, &(&1 + 1))}}
          [] ->
            {:reply, {:error, :task_not_found}, state}
        end
      cached_task ->
        {:reply, {:ok, cached_task}, %{state | stats: Map.update!(state.stats, :cache_hits, &(&1 + 1))}}
    end
  end

  @impl true
  def handle_call({:cancel_task, task_id}, _from, state) do
    case :ets.lookup(:tasks, task_id) do
      [{^task_id, task}] ->
        if task.worker_pid do
          Process.exit(task.worker_pid, :kill)
        end

        updated_task = %{task | status: :cancelled, completed_at: DateTime.utc_now()}
        :ets.insert(:tasks, {task_id, updated_task})

        # Update indexes
        :ets.match_delete(:task_status_index, {task.status, task_id})
        :ets.insert(:task_status_index, {:cancelled, task_id})

        # Remove from queue if still queued
        :ets.match_delete(:task_queue, {{:_, :_, task_id}, :_})

        # Update cache
        QuintessenceElixir.CacheManager.put("task:#{task_id}", updated_task,
          ttl: 1800,
          tags: ["task", "session:#{updated_task.session_id}", "status:cancelled"]
        )

        Logger.info("Cancelled task #{task_id}")
        {:reply, :ok, state}
      [] ->
        {:reply, {:error, :task_not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_session_tasks, session_id}, _from, state) do
    tasks = :ets.select(:tasks, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :session_id, :"$2"}, {:const, session_id}}
      ], [:"$2"]}
    ])
    {:reply, tasks, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_cast({:update_task_status, task_id, status, result, error}, state) do
    case :ets.lookup(:tasks, task_id) do
      [{^task_id, task}] ->
        updated_task = %{
          task |
          status: status,
          result: result,
          error: error,
          completed_at: if(status in [:completed, :failed, :cancelled], do: DateTime.utc_now(), else: task.completed_at),
          started_at: if(status == :running and is_nil(task.started_at), do: DateTime.utc_now(), else: task.started_at)
        }

        :ets.insert(:tasks, {task_id, updated_task})

        # Update indexes for the status change
        :ets.match_delete(:task_status_index, {task.status, task_id})
        :ets.insert(:task_status_index, {status, task_id})

        # Update cache with new status
        QuintessenceElixir.CacheManager.put("task:#{task_id}", updated_task,
          ttl: 1800,
          tags: ["task", "session:#{updated_task.session_id}", "status:#{status}"]
        )

        # Update stats
        new_stats = case status do
          :running -> Map.update!(state.stats, :active, &(&1 + 1))
          :completed -> state.stats |> Map.update!(:active, &max(0, &1 - 1)) |> Map.update!(:completed, &(&1 + 1))
          :failed -> state.stats |> Map.update!(:active, &max(0, &1 - 1)) |> Map.update!(:failed, &(&1 + 1))
          :cancelled -> state.stats |> Map.update!(:active, &max(0, &1 - 1))
          _ -> state.stats
        end

        Logger.info("Task #{task_id} status updated to #{status}")

        {:noreply, %{state | stats: new_stats}}
      [] ->
        Logger.warning("Attempted to update non-existent task #{task_id}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:process_queue, state) do
    max_concurrent = QuintessenceElixir.ConfigManager.get_config([:task, :max_concurrent])

    if map_size(state.active_workers) < max_concurrent do
      case get_next_task() do
        {:ok, task} ->
          # Use concurrency optimizer for better task execution
          case QuintessenceElixir.ConcurrencyOptimizer.execute_task(:cpu_pool, fn ->
            execute_task_with_optimization(task)
          end, timeout: task.timeout * 1000) do
            {:executing, task_id} ->
              updated_task = %{task | status: :running}
              :ets.insert(:tasks, {task.id, updated_task})

              new_active_workers = Map.put(state.active_workers, task.id, task_id)
              new_state = %{state | active_workers: new_active_workers}

              # Continue processing queue
              Process.send_after(self(), :process_queue, 50) # Faster processing
              {:noreply, new_state}

            {:queued, position} ->
              Logger.debug("Task #{task.id} queued at position #{position}")
              Process.send_after(self(), :process_queue, 100)
              {:noreply, state}

            {:error, reason} ->
              Logger.warning("Failed to execute task #{task.id}: #{inspect(reason)}")
              # Mark task as failed
              failed_task = %{task | status: :failed, error: inspect(reason), completed_at: DateTime.utc_now()}
              :ets.insert(:tasks, {task.id, failed_task})
              Process.send_after(self(), :process_queue, 100)
              {:noreply, state}
          end
        :empty ->
          # Queue is empty, check again later
          Process.send_after(self(), :process_queue, 1000)
          {:noreply, state}
      end
    else
      # At capacity, check again later
      Process.send_after(self(), :process_queue, 200)
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
    # Find task associated with this worker
    case Enum.find(state.active_workers, fn {_task_id, worker_pid} -> worker_pid == pid end) do
      {task_id, _} ->
        status = case reason do
          :normal -> :completed
          _ -> :failed
        end

        update_task_status(task_id, status)
        new_active_workers = Map.delete(state.active_workers, task_id)
        {:noreply, %{state | active_workers: new_active_workers}}
      nil ->
        {:noreply, state}
    end
  end

  # Helper Functions

  defp generate_task_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "task_#{timestamp}_#{next_id}"
  end

  defp priority_to_value(:high), do: 1
  defp priority_to_value(:normal), do: 2
  defp priority_to_value(:low), do: 3

  defp get_next_task do
    case :ets.first(:task_queue) do
      :"$end_of_table" -> :empty
      {priority_value, task_id} ->
        :ets.delete(:task_queue, {priority_value, task_id})
        case :ets.lookup(:tasks, task_id) do
          [{^task_id, task}] -> {:ok, task}
          [] -> get_next_task()  # Task was removed, try next
        end
    end
  end

  defp start_task_worker(task) do
    # Start a task worker process
    # This would typically delegate to a specific task handler based on task.type
    {:ok, pid} = Task.start_link(fn ->
      execute_task(task)
    end)
    {:ok, pid}
  end

  defp execute_task(task) do
    # Simulate task execution
    # In a real implementation, this would route to specific task handlers
    Process.sleep(1000)  # Simulate work

    result = %{message: "Task #{task.type} completed", payload: task.payload}
    QuintessenceElixir.TaskManager.update_task_status(task.id, :completed, result)
  end

  defp execute_task_with_optimization(task) do
    start_time = DateTime.utc_now()

    try do
      # Route to appropriate task handler based on type
      result = case task.type do
        "ai_inference" ->
          execute_ai_task(task)
        "file_processing" ->
          execute_file_task(task)
        "network_request" ->
          execute_network_task(task)
        _ ->
          execute_generic_task(task)
      end

      end_time = DateTime.utc_now()
      processing_time = DateTime.diff(end_time, start_time, :millisecond)

      Logger.debug("Task #{task.id} completed in #{processing_time}ms")

      # Update task status
      QuintessenceElixir.TaskManager.update_task_status(task.id, :completed, result)

      result
    catch
      kind, reason ->
        Logger.error("Task #{task.id} failed: #{inspect({kind, reason})}")
        QuintessenceElixir.TaskManager.update_task_status(task.id, :failed, nil, inspect(reason))
        {:error, {kind, reason}}
    end
  end

  defp execute_ai_task(task) do
    # Use AI/ML pool for AI tasks
    Logger.debug("Executing AI task: #{task.id}")

    # Simulate AI processing with potential for GPU acceleration
    Process.sleep(500) # Faster for optimized AI processing

    %{type: :ai_result, model: "optimized_model", output: "AI processing completed for #{task.payload}"}
  end

  defp execute_file_task(task) do
    # Use I/O pool for file operations
    Logger.debug("Executing file task: #{task.id}")

    # Simulate file processing
    Process.sleep(200) # Optimized file I/O

    %{type: :file_result, processed: true, path: task.payload["file_path"]}
  end

  defp execute_network_task(task) do
    # Use network pool for network operations
    Logger.debug("Executing network task: #{task.id}")

    # Simulate network request with connection pooling
    Process.sleep(300) # Optimized network call

    %{type: :network_result, status: 200, response: "Network request completed"}
  end

  defp execute_generic_task(task) do
    # Use CPU pool for general tasks
    Logger.debug("Executing generic task: #{task.id}")

    # Simulate general processing
    Process.sleep(100) # General task processing

    %{type: :generic_result, completed: true, data: task.payload}
  end
end
