defmodule QuintessenceElixir.AI.ML.OpenSWE.TaskManager do
  @moduledoc """
  Task Manager for OpenSWE operations.

  Manages the execution and coordination of complex software engineering tasks
  across multiple OpenSWE components, providing orchestration and monitoring
  capabilities for multi-step operations.
  """

  use GenServer
  require Logger

  defmodule SWETask do
    @moduledoc "Structure for SWE tasks"
    defstruct [
      :id,
      :type,
      :description,
      :status,
      :steps,
      :current_step,
      :context,
      :result,
      :error,
      :progress,
      :estimated_completion,
      :created_at,
      :updated_at,
      :priority,
      :dependencies,
      :metadata
    ]
  end

  defmodule TaskStep do
    @moduledoc "Structure for task steps"
    defstruct [
      :id,
      :description,
      :action,
      :status,
      :result,
      :error,
      :started_at,
      :completed_at,
      :estimated_duration
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a complex SWE task with multiple steps.
  """
  def execute_complex_task(task_description, context \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_complex_task, task_description, context, opts}, :infinity)
  end

  @doc """
  Get task status and progress.
  """
  def get_task_status(task_id) do
    GenServer.call(__MODULE__, {:get_task_status, task_id})
  end

  @doc """
  Cancel a running task.
  """
  def cancel_task(task_id) do
    GenServer.call(__MODULE__, {:cancel_task, task_id})
  end

  @doc """
  List all active tasks.
  """
  def list_active_tasks do
    GenServer.call(__MODULE__, :list_active_tasks)
  end

  @doc """
  Get task execution history.
  """
  def get_task_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_task_history, opts})
  end

  @doc """
  Update task priority.
  """
  def update_task_priority(task_id, priority) do
    GenServer.call(__MODULE__, {:update_task_priority, task_id, priority})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting OpenSWE Task Manager")

    # Initialize task storage
    :ets.new(:swe_tasks, [:named_table, :set, :protected, read_concurrency: true])
    :ets.new(:task_history, [:named_table, :ordered_set, :protected])

    {:ok, %{
      next_task_id: 1,
      active_tasks: %{},
      max_concurrent_tasks: Keyword.get(opts, :max_concurrent_tasks, 5),
      task_timeout: Keyword.get(opts, :task_timeout, 300)
    }}
  end

  @impl true
  def handle_call({:execute_complex_task, description, context, opts}, from, state) do
    # Check if we can accept more tasks
    if map_size(state.active_tasks) >= state.max_concurrent_tasks do
      {:reply, {:error, :max_concurrent_tasks_reached}, state}
    else
      task_id = generate_task_id(state.next_task_id)
      priority = Keyword.get(opts, :priority, :normal)

      # Create task with steps
      task = create_task_from_description(task_id, description, context, priority, opts)

      # Store task
      :ets.insert(:swe_tasks, {task_id, task})

      # Start task execution asynchronously
      pid = spawn_link(fn -> execute_task_async(task, from) end)

      new_active_tasks = Map.put(state.active_tasks, task_id, pid)
      new_state = %{state |
        next_task_id: state.next_task_id + 1,
        active_tasks: new_active_tasks
      }

      # Don't reply here - the async process will reply
      {:noreply, new_state}
    end
  end

  @impl true
  def handle_call({:get_task_status, task_id}, _from, state) do
    case :ets.lookup(:swe_tasks, task_id) do
      [{^task_id, task}] ->
        progress = calculate_task_progress(task)
        {:reply, {:ok, Map.put(task, :progress, progress)}, state}
      [] ->
        {:reply, {:error, :task_not_found}, state}
    end
  end

  @impl true
  def handle_call({:cancel_task, task_id}, _from, state) do
    case Map.get(state.active_tasks, task_id) do
      nil ->
        {:reply, {:error, :task_not_active}, state}
      pid ->
        Process.exit(pid, :kill)

        case :ets.lookup(:swe_tasks, task_id) do
          [{^task_id, task}] ->
            updated_task = %{task | status: :cancelled, updated_at: DateTime.utc_now()}
            :ets.insert(:swe_tasks, {task_id, updated_task})
          [] -> :ok
        end

        new_active_tasks = Map.delete(state.active_tasks, task_id)
        new_state = %{state | active_tasks: new_active_tasks}

        Logger.info("Cancelled SWE task #{task_id}")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:list_active_tasks, _from, state) do
    active_task_ids = Map.keys(state.active_tasks)
    active_tasks = Enum.map(active_task_ids, fn task_id ->
      case :ets.lookup(:swe_tasks, task_id) do
        [{^task_id, task}] -> Map.put(task, :progress, calculate_task_progress(task))
        [] -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)

    {:reply, active_tasks, state}
  end

  @impl true
  def handle_call({:get_task_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)
    status_filter = Keyword.get(opts, :status)

    history = :ets.tab2list(:task_history)
    |> Enum.sort_by(fn {_id, entry} -> entry.completed_at end, :desc)
    |> Enum.take(limit)

    if status_filter do
      history = Enum.filter(history, fn {_id, entry} -> entry.status == status_filter end)
    end

    {:reply, {:ok, Enum.map(history, fn {_id, entry} -> entry end)}, state}
  end

  @impl true
  def handle_call({:update_task_priority, task_id, priority}, _from, state) do
    case :ets.lookup(:swe_tasks, task_id) do
      [{^task_id, task}] ->
        updated_task = %{task | priority: priority, updated_at: DateTime.utc_now()}
        :ets.insert(:swe_tasks, {task_id, updated_task})
        {:reply, :ok, state}
      [] ->
        {:reply, {:error, :task_not_found}, state}
    end
  end

  @impl true
  def handle_info({:task_step_completed, task_id, step_id, result}, state) do
    update_task_step(task_id, step_id, :completed, result)
    {:noreply, state}
  end

  @impl true
  def handle_info({:task_step_failed, task_id, step_id, error}, state) do
    update_task_step(task_id, step_id, :failed, nil, error)
    {:noreply, state}
  end

  @impl true
  def handle_info({:task_completed, task_id, result}, state) do
    complete_task(task_id, result)
    new_active_tasks = Map.delete(state.active_tasks, task_id)
    {:noreply, %{state | active_tasks: new_active_tasks}}
  end

  @impl true
  def handle_info({:task_failed, task_id, error}, state) do
    fail_task(task_id, error)
    new_active_tasks = Map.delete(state.active_tasks, task_id)
    {:noreply, %{state | active_tasks: new_active_tasks}}
  end

  # Task Execution

  defp execute_task_async(task, from) do
    start_time = System.monotonic_time(:millisecond)

    try do
      Logger.info("Starting complex SWE task execution: #{task.id}")

      # Execute task steps
      result = execute_task_steps(task)

      execution_time = System.monotonic_time(:millisecond) - start_time
      Logger.info("Complex SWE task #{task.id} completed in #{execution_time}ms")

      # Reply to caller
      GenServer.reply(from, {:ok, result})

    catch
      kind, reason ->
        error = {kind, reason, __STACKTRACE__}
        Logger.error("Complex SWE task #{task.id} failed: #{inspect(error)}")

        # Reply to caller
        GenServer.reply(from, {:error, error})
    end
  end

  defp execute_task_steps(task) do
    Enum.reduce_while(task.steps, %{results: [], errors: []}, fn step, acc ->
      Logger.info("Executing step #{step.id} for task #{task.id}: #{step.description}")

      case execute_step(step, task) do
        {:ok, result} ->
          # Notify step completion
          send(__MODULE__, {:task_step_completed, task.id, step.id, result})
          {:cont, %{acc | results: acc.results ++ [result]}}
        {:error, error} ->
          # Notify step failure
          send(__MODULE__, {:task_step_failed, task.id, step.id, error})
          {:halt, %{acc | errors: acc.errors ++ [error]}}
      end
    end)
    |> format_task_result()
  end

  defp execute_step(step, task) do
    case step.action do
      :analyze_code ->
        QuintessenceElixir.AI.ML.OpenSWE.CodeAnalysis.analyze(task.context["code"] || "", :auto)
      :refactor_code ->
        QuintessenceElixir.AI.ML.OpenSWE.Refactoring.refactor(task.context["code"] || "", :auto)
      :generate_code ->
        QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration.generate(step.description, task.context)
      :edit_files ->
        operations = task.context["edit_operations"] || []
        QuintessenceElixir.AI.ML.OpenSWE.Editing.apply_operations(operations)
      :review_code ->
        QuintessenceElixir.AI.ML.OpenSWE.SWECapabilities.review_code(task.context["code"] || "", [])
      :detect_bugs ->
        QuintessenceElixir.AI.ML.OpenSWE.SWECapabilities.detect_bugs(task.context["code"] || "", :auto)
      :understand_project ->
        QuintessenceElixir.AI.ML.OpenSWE.ProjectUnderstanding.analyze_project(task.context["project_path"] || ".")
      :generate_tests ->
        QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration.generate_tests(task.context["code"] || "", :auto)
      :generate_docs ->
        QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration.generate_documentation(task.context["code"] || "", :auto)
      _ ->
        {:error, {:unknown_action, step.action}}
    end
  end

  # Task Creation and Management

  defp create_task_from_description(task_id, description, context, priority, opts) do
    # Parse description to determine task type and steps
    {task_type, steps} = parse_task_description(description, context)

    %SWETask{
      id: task_id,
      type: task_type,
      description: description,
      status: :running,
      steps: steps,
      current_step: 0,
      context: context,
      progress: 0,
      estimated_completion: DateTime.add(DateTime.utc_now(), 300, :second),  # 5 minutes default
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      priority: priority,
      dependencies: [],
      metadata: %{opts: opts}
    }
  end

  defp parse_task_description(description, context) do
    # Parse natural language description to determine task type and steps
    cond do
      String.contains?(description, "refactor") ->
        {:refactoring, create_refactoring_steps(description, context)}
      String.contains?(description, "analyze") or String.contains?(description, "review") ->
        {:analysis, create_analysis_steps(description, context)}
      String.contains?(description, "generate") ->
        {:generation, create_generation_steps(description, context)}
      String.contains?(description, "fix") or String.contains?(description, "bug") ->
        {:bug_fix, create_bug_fix_steps(description, context)}
      String.contains?(description, "test") ->
        {:testing, create_testing_steps(description, context)}
      true ->
        {:general, create_general_steps(description, context)}
    end
  end

  # Step Creation Functions

  defp create_refactoring_steps(description, context) do
    [
      %TaskStep{
        id: 1,
        description: "Analyze code for refactoring opportunities",
        action: :analyze_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      },
      %TaskStep{
        id: 2,
        description: "Apply automated refactoring",
        action: :refactor_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 60
      },
      %TaskStep{
        id: 3,
        description: "Verify refactoring results",
        action: :review_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      }
    ]
  end

  defp create_analysis_steps(description, context) do
    [
      %TaskStep{
        id: 1,
        description: "Perform static code analysis",
        action: :analyze_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 45
      },
      %TaskStep{
        id: 2,
        description: "Detect potential bugs",
        action: :detect_bugs,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      },
      %TaskStep{
        id: 3,
        description: "Generate analysis report",
        action: :review_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      }
    ]
  end

  defp create_generation_steps(description, context) do
    steps = [
      %TaskStep{
        id: 1,
        description: "Analyze requirements",
        action: :analyze_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      }
    ]

    # Add specific generation steps based on description
    cond do
      String.contains?(description, "test") ->
        steps ++ [
          %TaskStep{
            id: 2,
            description: "Generate test cases",
            action: :generate_tests,
            status: :pending,
            started_at: nil,
            completed_at: nil,
            estimated_duration: 60
          }
        ]
      String.contains?(description, "doc") ->
        steps ++ [
          %TaskStep{
            id: 2,
            description: "Generate documentation",
            action: :generate_docs,
            status: :pending,
            started_at: nil,
            completed_at: nil,
            estimated_duration: 45
          }
        ]
      true ->
        steps ++ [
          %TaskStep{
            id: 2,
            description: "Generate code",
            action: :generate_code,
            status: :pending,
            started_at: nil,
            completed_at: nil,
            estimated_duration: 60
          }
        ]
    end
  end

  defp create_bug_fix_steps(description, context) do
    [
      %TaskStep{
        id: 1,
        description: "Analyze code for bugs",
        action: :detect_bugs,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 45
      },
      %TaskStep{
        id: 2,
        description: "Generate fix suggestions",
        action: :analyze_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      },
      %TaskStep{
        id: 3,
        description: "Apply automated fixes",
        action: :edit_files,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 60
      }
    ]
  end

  defp create_testing_steps(description, context) do
    [
      %TaskStep{
        id: 1,
        description: "Analyze existing code",
        action: :analyze_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      },
      %TaskStep{
        id: 2,
        description: "Generate comprehensive tests",
        action: :generate_tests,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 90
      },
      %TaskStep{
        id: 3,
        description: "Review generated tests",
        action: :review_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      }
    ]
  end

  defp create_general_steps(description, context) do
    [
      %TaskStep{
        id: 1,
        description: "Analyze task requirements",
        action: :analyze_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      },
      %TaskStep{
        id: 2,
        description: "Execute task",
        action: :generate_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 60
      },
      %TaskStep{
        id: 3,
        description: "Review results",
        action: :review_code,
        status: :pending,
        started_at: nil,
        completed_at: nil,
        estimated_duration: 30
      }
    ]
  end

  # Task Update Functions

  defp update_task_step(task_id, step_id, status, result \\ nil, error \\ nil) do
    case :ets.lookup(:swe_tasks, task_id) do
      [{^task_id, task}] ->
        updated_steps = Enum.map(task.steps, fn step ->
          if step.id == step_id do
            %{step |
              status: status,
              result: result,
              error: error,
              completed_at: if(status in [:completed, :failed], do: DateTime.utc_now(), else: step.completed_at)
            }
          else
            step
          end
        end)

        updated_task = %{task |
          steps: updated_steps,
          current_step: step_id,
          updated_at: DateTime.utc_now()
        }

        :ets.insert(:swe_tasks, {task_id, updated_task})
      [] ->
        Logger.warning("Attempted to update step for non-existent task #{task_id}")
    end
  end

  defp complete_task(task_id, result) do
    case :ets.lookup(:swe_tasks, task_id) do
      [{^task_id, task}] ->
        completed_task = %{task |
          status: :completed,
          result: result,
          progress: 100,
          updated_at: DateTime.utc_now()
        }

        :ets.insert(:swe_tasks, {task_id, completed_task})

        # Move to history
        :ets.insert(:task_history, {task_id, completed_task})

        Logger.info("Completed SWE task #{task_id}")
      [] ->
        Logger.warning("Attempted to complete non-existent task #{task_id}")
    end
  end

  defp fail_task(task_id, error) do
    case :ets.lookup(:swe_tasks, task_id) do
      [{^task_id, task}] ->
        failed_task = %{task |
          status: :failed,
          error: error,
          updated_at: DateTime.utc_now()
        }

        :ets.insert(:swe_tasks, {task_id, failed_task})

        # Move to history
        :ets.insert(:task_history, {task_id, failed_task})

        Logger.error("Failed SWE task #{task_id}: #{inspect(error)}")
      [] ->
        Logger.warning("Attempted to fail non-existent task #{task_id}")
    end
  end

  # Utility Functions

  defp generate_task_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "swe_task_#{timestamp}_#{next_id}"
  end

  defp calculate_task_progress(task) do
    completed_steps = Enum.count(task.steps, & &1.status == :completed)
    total_steps = length(task.steps)

    if total_steps > 0 do
      (completed_steps / total_steps) * 100
    else
      0
    end
  end

  defp format_task_result(%{results: results, errors: []}) do
    %{status: :success, results: results}
  end

  defp format_task_result(%{results: results, errors: errors}) do
    %{status: :partial_success, results: results, errors: errors}
  end
end
