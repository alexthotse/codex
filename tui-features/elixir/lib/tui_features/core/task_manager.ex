defmodule TUIFeatures.Core.TaskManager do
  @moduledoc """
  Task manager for orchestrating background tasks and operations.

  This module manages background task execution, prioritization, progress tracking,
  and provides a clean API for task lifecycle management.
  """

  use GenServer
  require Logger

  # Client API

  @doc """
  Starts the task manager.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a new background task.
  """
  @spec start_task(String.t(), (() -> term()), keyword()) :: {:ok, String.t()} | {:error, term()}
  def start_task(name, fun, opts \\ []) do
    GenServer.call(__MODULE__, {:start_task, name, fun, opts})
  end

  @doc """
  Gets the status of a task.
  """
  @spec get_task_status(String.t()) :: {:ok, map()} | {:error, :task_not_found}
  def get_task_status(task_id) do
    GenServer.call(__MODULE__, {:get_task_status, task_id})
  end

  @doc """
  Cancels a running task.
  """
  @spec cancel_task(String.t()) :: :ok | {:error, term()}
  def cancel_task(task_id) do
    GenServer.call(__MODULE__, {:cancel_task, task_id})
  end

  @doc """
  Lists all tasks with their status.
  """
  @spec list_tasks() :: [map()]
  def list_tasks do
    GenServer.call(__MODULE__, :list_tasks)
  end

  @doc """
  Gets task statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Registers a task progress callback.
  """
  @spec register_progress_callback(String.t(), pid()) :: :ok
  def register_progress_callback(task_id, callback_pid) do
    GenServer.call(__MODULE__, {:register_progress_callback, task_id, callback_pid})
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    max_concurrent = Keyword.get(opts, :max_concurrent, 10)
    task_timeout = Keyword.get(opts, :task_timeout, 300_000) # 5 minutes

    state = %{
      tasks: %{},
      running_tasks: %{},
      task_queue: :queue.new(),
      max_concurrent: max_concurrent,
      task_timeout: task_timeout,
      task_counter: 0,
      stats: %{
        total_tasks: 0,
        completed_tasks: 0,
        failed_tasks: 0,
        cancelled_tasks: 0,
        avg_execution_time: 0
      },
      execution_times: []
    }

    Logger.info("TaskManager initialized with max_concurrent: #{max_concurrent}")
    {:ok, state}
  end

  @impl true
  def handle_call({:start_task, name, fun, opts}, _from, state) do
    task_id = generate_task_id(state)
    priority = Keyword.get(opts, :priority, :normal)
    timeout = Keyword.get(opts, :timeout, state.task_timeout)

    task_info = %{
      id: task_id,
      name: name,
      fun: fun,
      priority: priority,
      timeout: timeout,
      status: :queued,
      created_at: DateTime.utc_now(),
      started_at: nil,
      completed_at: nil,
      progress_callbacks: [],
      result: nil,
      error: nil
    }

    new_tasks = Map.put(state.tasks, task_id, task_info)
    new_state = %{state |
      tasks: new_tasks,
      task_counter: state.task_counter + 1,
      stats: %{state.stats | total_tasks: state.stats.total_tasks + 1}
    }

    # Try to start the task immediately or queue it
    final_state = maybe_start_task(task_id, new_state)

    Logger.info("Task #{task_id} (#{name}) queued")
    {:reply, {:ok, task_id}, final_state}
  end

  @impl true
  def handle_call({:get_task_status, task_id}, _from, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        {:reply, {:error, :task_not_found}, state}

      task_info ->
        status = %{
          id: task_info.id,
          name: task_info.name,
          status: task_info.status,
          progress: get_task_progress(task_info),
          created_at: task_info.created_at,
          started_at: task_info.started_at,
          completed_at: task_info.completed_at,
          result: task_info.result,
          error: task_info.error
        }
        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:cancel_task, task_id}, _from, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        {:reply, {:error, :task_not_found}, state}

      task_info ->
        case task_info.status do
          :running ->
            # Cancel the running task
            case Map.get(state.running_tasks, task_id) do
              nil ->
                {:reply, {:error, :task_not_running}, state}

              task_pid ->
                Process.exit(task_pid, :kill)
                updated_task = %{task_info |
                  status: :cancelled,
                  completed_at: DateTime.utc_now(),
                  error: :cancelled
                }
                new_tasks = Map.put(state.tasks, task_id, updated_task)
                new_running = Map.delete(state.running_tasks, task_id)
                new_stats = %{state.stats | cancelled_tasks: state.stats.cancelled_tasks + 1}

                Logger.info("Task #{task_id} cancelled")
                {:reply, :ok, %{state |
                  tasks: new_tasks,
                  running_tasks: new_running,
                  stats: new_stats
                }}
            end

          :queued ->
            # Remove from queue
            updated_task = %{task_info |
              status: :cancelled,
              completed_at: DateTime.utc_now(),
              error: :cancelled
            }
            new_tasks = Map.put(state.tasks, task_id, updated_task)
            new_stats = %{state.stats | cancelled_tasks: state.stats.cancelled_tasks + 1}

            Logger.info("Queued task #{task_id} cancelled")
            {:reply, :ok, %{state |
              tasks: new_tasks,
              stats: new_stats
            }}

          _ ->
            {:reply, {:error, :task_not_cancellable}, state}
        end
    end
  end

  @impl true
  def handle_call(:list_tasks, _from, state) do
    tasks = Enum.map(state.tasks, fn {_id, task} ->
      %{
        id: task.id,
        name: task.name,
        status: task.status,
        priority: task.priority,
        created_at: task.created_at,
        started_at: task.started_at
      }
    end)
    {:reply, tasks, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_call({:register_progress_callback, task_id, callback_pid}, _from, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        {:reply, {:error, :task_not_found}, state}

      task_info ->
        updated_callbacks = [callback_pid | task_info.progress_callbacks] |> Enum.uniq()
        updated_task = %{task_info | progress_callbacks: updated_callbacks}
        new_tasks = Map.put(state.tasks, task_id, updated_task)

        Logger.debug("Registered progress callback for task #{task_id}")
        {:reply, :ok, %{state | tasks: new_tasks}}
    end
  end

  @impl true
  def handle_info({:task_started, task_id, pid}, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        Logger.warn("Received start notification for unknown task: #{task_id}")
        {:noreply, state}

      task_info ->
        updated_task = %{task_info |
          status: :running,
          started_at: DateTime.utc_now()
        }
        new_tasks = Map.put(state.tasks, task_id, updated_task)
        new_running = Map.put(state.running_tasks, task_id, pid)

        Logger.debug("Task #{task_id} started")
        {:noreply, %{state |
          tasks: new_tasks,
          running_tasks: new_running
        }}
    end
  end

  @impl true
  def handle_info({:task_completed, task_id, result}, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        Logger.warn("Received completion notification for unknown task: #{task_id}")
        {:noreply, state}

      task_info ->
        execution_time = if task_info.started_at do
          DateTime.diff(DateTime.utc_now(), task_info.started_at, :millisecond)
        else
          0
        end

        updated_task = %{task_info |
          status: :completed,
          completed_at: DateTime.utc_now(),
          result: result
        }
        new_tasks = Map.put(state.tasks, task_id, updated_task)
        new_running = Map.delete(state.running_tasks, task_id)
        new_execution_times = [execution_time | state.execution_times] |> Enum.take(100)
        avg_time = Enum.sum(new_execution_times) / length(new_execution_times)
        new_stats = %{state.stats |
          completed_tasks: state.stats.completed_tasks + 1,
          avg_execution_time: avg_time
        }

        # Notify progress callbacks
        Enum.each(task_info.progress_callbacks, fn callback_pid ->
          send(callback_pid, {:task_completed, task_id, result})
        end)

        Logger.info("Task #{task_id} completed in #{execution_time}ms")

        # Try to start next queued task
        final_state = %{state |
          tasks: new_tasks,
          running_tasks: new_running,
          execution_times: new_execution_times,
          stats: new_stats
        }

        {:noreply, maybe_start_next_task(final_state)}
    end
  end

  @impl true
  def handle_info({:task_failed, task_id, error}, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        Logger.warn("Received failure notification for unknown task: #{task_id}")
        {:noreply, state}

      task_info ->
        updated_task = %{task_info |
          status: :failed,
          completed_at: DateTime.utc_now(),
          error: error
        }
        new_tasks = Map.put(state.tasks, task_id, updated_task)
        new_running = Map.delete(state.running_tasks, task_id)
        new_stats = %{state.stats | failed_tasks: state.stats.failed_tasks + 1}

        # Notify progress callbacks
        Enum.each(task_info.progress_callbacks, fn callback_pid ->
          send(callback_pid, {:task_failed, task_id, error})
        end)

        Logger.error("Task #{task_id} failed: #{inspect(error)}")

        # Try to start next queued task
        final_state = %{state |
          tasks: new_tasks,
          running_tasks: new_running,
          stats: new_stats
        }

        {:noreply, maybe_start_next_task(final_state)}
    end
  end

  @impl true
  def handle_info({:task_progress, task_id, progress}, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        Logger.warn("Received progress notification for unknown task: #{task_id}")
        {:noreply, state}

      task_info ->
        # Notify progress callbacks
        Enum.each(task_info.progress_callbacks, fn callback_pid ->
          send(callback_pid, {:task_progress, task_id, progress})
        end)

        {:noreply, state}
    end
  end

  # Private functions

  defp generate_task_id(state) do
    "task-#{state.task_counter + 1}"
  end

  defp maybe_start_task(task_id, state) do
    running_count = map_size(state.running_tasks)

    if running_count < state.max_concurrent do
      case Map.get(state.tasks, task_id) do
        nil ->
          state

        task_info ->
          # Start the task
          task_pid = spawn_link(fn ->
            execute_task(task_id, task_info)
          end)

          updated_task = %{task_info |
            status: :running,
            started_at: DateTime.utc_now()
          }
          new_tasks = Map.put(state.tasks, task_id, updated_task)
          new_running = Map.put(state.running_tasks, task_id, task_pid)

          %{state |
            tasks: new_tasks,
            running_tasks: new_running
          }
      end
    else
      # Queue the task
      new_queue = :queue.in(task_id, state.task_queue)
      %{state | task_queue: new_queue}
    end
  end

  defp maybe_start_next_task(state) do
    case :queue.out(state.task_queue) do
      {{:value, task_id}, new_queue} ->
        new_state = %{state | task_queue: new_queue}
        maybe_start_task(task_id, new_state)

      {:empty, _} ->
        state
    end
  end

  defp execute_task(task_id, task_info) do
    # Notify that task has started
    send(__MODULE__, {:task_started, task_id, self()})

    try do
      # Set up task monitoring
      Process.flag(:trap_exit, true)

      # Execute the task function with timeout
      result = case :timer.tc(fn -> task_info.fun.() end, task_info.timeout) do
        {execution_time, {:ok, task_result}} ->
          Logger.debug("Task #{task_id} completed successfully in #{execution_time}µs")
          {:ok, task_result}

        {execution_time, {:error, error}} ->
          Logger.error("Task #{task_id} returned error in #{execution_time}µs: #{inspect(error)}")
          {:error, error}

        {:timeout, _} ->
          Logger.error("Task #{task_id} timed out after #{task_info.timeout}ms")
          {:error, :timeout}
      end

      # Send completion notification
      case result do
        {:ok, task_result} ->
          send(__MODULE__, {:task_completed, task_id, task_result})

        {:error, error} ->
          send(__MODULE__, {:task_failed, task_id, error})
      end

    rescue
      e ->
        Logger.error("Task #{task_id} crashed: #{inspect(e)}")
        send(__MODULE__, {:task_failed, task_id, {:exception, e}})
    end
  end

  defp get_task_progress(_task_info) do
    # In a real implementation, this would track progress
    # For now, return a simple progress indicator
    %{completed: 0, total: 100, percentage: 0}
  end
end
