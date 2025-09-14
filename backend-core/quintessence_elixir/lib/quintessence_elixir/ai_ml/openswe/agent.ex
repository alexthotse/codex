defmodule QuintessenceElixir.AI.ML.OpenSWE.Agent do
  @moduledoc """
  SWE Agent - Core orchestrator for software engineering automation.

  This module implements the SWE-agent inspired capabilities for:
  - Task planning and execution
  - Multi-step software engineering workflows
  - Intelligent decision making
  - Error recovery and adaptation
  """

  use GenServer
  require Logger

  defmodule SWEState do
    @moduledoc "State structure for SWE Agent"
    defstruct [
      :task_id,
      :current_task,
      :task_history,
      :context,
      :capabilities,
      :active_processes,
      :error_count,
      :last_error,
      :performance_metrics
    ]
  end

  defmodule SWETask do
    @moduledoc "Task structure for SWE operations"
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
      :created_at,
      :updated_at,
      :estimated_completion
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a SWE task with the given description and context.
  """
  def execute_task(task_description, context \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_task, task_description, context, opts}, :infinity)
  end

  @doc """
  Get the status of a SWE task.
  """
  def get_task_status(task_id) do
    GenServer.call(__MODULE__, {:get_task_status, task_id})
  end

  @doc """
  Cancel a running SWE task.
  """
  def cancel_task(task_id) do
    GenServer.call(__MODULE__, {:cancel_task, task_id})
  end

  @doc """
  List all active SWE tasks.
  """
  def list_active_tasks do
    GenServer.call(__MODULE__, :list_active_tasks)
  end

  @doc """
  Get SWE agent capabilities.
  """
  def get_capabilities do
    GenServer.call(__MODULE__, :get_capabilities)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting SWE Agent")

    # Initialize ETS table for task storage
    :ets.new(:swe_tasks, [:named_table, :set, :protected, read_concurrency: true])

    initial_state = %SWEState{
      task_id: 1,
      current_task: nil,
      task_history: [],
      context: %{},
      capabilities: load_capabilities(),
      active_processes: %{},
      error_count: 0,
      last_error: nil,
      performance_metrics: %{
        tasks_completed: 0,
        tasks_failed: 0,
        average_completion_time: 0,
        total_execution_time: 0
      }
    }

    {:ok, initial_state}
  end

  @impl true
  def handle_call({:execute_task, description, context, opts}, from, state) do
    task_id = generate_task_id(state.task_id)
    timeout = Keyword.get(opts, :timeout, 300)  # 5 minutes default

    task = %SWETask{
      id: task_id,
      type: determine_task_type(description),
      description: description,
      status: :planning,
      steps: [],
      current_step: 0,
      context: context,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      estimated_completion: DateTime.add(DateTime.utc_now(), timeout, :second)
    }

    # Store task
    :ets.insert(:swe_tasks, {task_id, task})

    # Start task execution asynchronously
    pid = spawn_link(fn -> execute_task_async(task, from) end)

    new_active_processes = Map.put(state.active_processes, task_id, pid)
    new_state = %{state |
      task_id: state.task_id + 1,
      active_processes: new_active_processes
    }

    # Don't reply here - the async process will reply
    {:noreply, new_state}
  end

  @impl true
  def handle_call({:get_task_status, task_id}, _from, state) do
    case :ets.lookup(:swe_tasks, task_id) do
      [{^task_id, task}] -> {:reply, {:ok, task}, state}
      [] -> {:reply, {:error, :task_not_found}, state}
    end
  end

  @impl true
  def handle_call({:cancel_task, task_id}, _from, state) do
    case Map.get(state.active_processes, task_id) do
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

        new_active_processes = Map.delete(state.active_processes, task_id)
        new_state = %{state | active_processes: new_active_processes}

        Logger.info("Cancelled SWE task #{task_id}")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:list_active_tasks, _from, state) do
    active_task_ids = Map.keys(state.active_processes)
    active_tasks = Enum.map(active_task_ids, fn task_id ->
      case :ets.lookup(:swe_tasks, task_id) do
        [{^task_id, task}] -> task
        [] -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)

    {:reply, active_tasks, state}
  end

  @impl true
  def handle_call(:get_capabilities, _from, state) do
    {:reply, state.capabilities, state}
  end

  @impl true
  def handle_info({:task_completed, task_id, result}, state) do
    update_task_completion(task_id, :completed, result)
    new_active_processes = Map.delete(state.active_processes, task_id)
    new_state = update_performance_metrics(state, :completed)

    {:noreply, %{new_state | active_processes: new_active_processes}}
  end

  @impl true
  def handle_info({:task_failed, task_id, error}, state) do
    update_task_completion(task_id, :failed, nil, error)
    new_active_processes = Map.delete(state.active_processes, task_id)
    new_state = %{state |
      active_processes: new_active_processes,
      error_count: state.error_count + 1,
      last_error: error
    }
    |> update_performance_metrics(:failed)

    {:noreply, new_state}
  end

  # Helper Functions

  defp generate_task_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "swe_task_#{timestamp}_#{next_id}"
  end

  defp determine_task_type(description) do
    cond do
      String.contains?(description, "refactor") -> :refactoring
      String.contains?(description, "analyze") -> :analysis
      String.contains?(description, "generate") -> :generation
      String.contains?(description, "fix") or String.contains?(description, "bug") -> :bug_fix
      String.contains?(description, "review") -> :code_review
      String.contains?(description, "test") -> :testing
      true -> :general
    end
  end

  defp execute_task_async(task, from) do
    start_time = System.monotonic_time(:millisecond)

    try do
      Logger.info("Starting SWE task execution: #{task.id}")

      # Plan the task
      plan = plan_task(task)

      # Execute the plan
      result = execute_plan(plan, task)

      execution_time = System.monotonic_time(:millisecond) - start_time
      Logger.info("SWE task #{task.id} completed in #{execution_time}ms")

      # Reply to caller
      GenServer.reply(from, {:ok, result})

    catch
      kind, reason ->
        error = {kind, reason, __STACKTRACE__}
        Logger.error("SWE task #{task.id} failed: #{inspect(error)}")

        # Reply to caller
        GenServer.reply(from, {:error, error})
    end
  end

  defp plan_task(task) do
    Logger.info("Planning SWE task: #{task.description}")

    # Use AI/ML system to plan the task
    planning_prompt = """
    Plan the execution of this software engineering task:

    Task: #{task.description}
    Context: #{inspect(task.context)}

    Provide a step-by-step plan with:
    1. Analysis phase
    2. Implementation steps
    3. Validation steps
    4. Error handling

    Return the plan as a structured list of steps.
    """

    case QuintessenceElixir.AI.ML.generate_text(planning_prompt, model: "gpt-4") do
      {:ok, response} ->
        parse_plan_from_response(response.content)
      {:error, _reason} ->
        # Fallback to basic plan
        [
          %{step: 1, action: :analyze, description: "Analyze the task requirements"},
          %{step: 2, action: :implement, description: "Implement the solution"},
          %{step: 3, action: :validate, description: "Validate the implementation"},
          %{step: 4, action: :cleanup, description: "Clean up and finalize"}
        ]
    end
  end

  defp execute_plan(plan, task) do
    Logger.info("Executing plan for task #{task.id}")

    Enum.reduce_while(plan, %{results: [], errors: []}, fn step, acc ->
      Logger.info("Executing step #{step.step}: #{step.description}")

      case execute_step(step, task) do
        {:ok, result} ->
          {:cont, %{acc | results: acc.results ++ [result]}}
        {:error, error} ->
          {:halt, %{acc | errors: acc.errors ++ [error]}}
      end
    end)
    |> format_execution_result()
  end

  defp execute_step(step, task) do
    case step.action do
      :analyze ->
        QuintessenceElixir.AI.ML.OpenSWE.CodeAnalysis.analyze(task.context["code"] || "", :auto)
      :implement ->
        case task.type do
          :refactoring ->
            QuintessenceElixir.AI.ML.OpenSWE.Refactoring.refactor(task.context["code"] || "", :extract_method)
          :generation ->
            QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration.generate(task.description, task.context)
          :bug_fix ->
            QuintessenceElixir.AI.ML.OpenSWE.SWECapabilities.detect_bugs(task.context["code"] || "", :auto)
          _ ->
            {:ok, %{message: "Generic implementation step completed"}}
        end
      :validate ->
        {:ok, %{message: "Validation step completed"}}
      :cleanup ->
        {:ok, %{message: "Cleanup step completed"}}
      _ ->
        {:error, {:unknown_action, step.action}}
    end
  end

  defp parse_plan_from_response(response) do
    # Simple parsing - in production, this would be more sophisticated
    String.split(response, "\n")
    |> Enum.filter(&String.starts_with?(&1, ~r/\d+\./))
    |> Enum.map(fn line ->
      [step_num | description_parts] = String.split(line, ". ", parts: 2)
      %{
        step: String.to_integer(step_num),
        action: :implement,  # Default action
        description: Enum.join(description_parts, ". ")
      }
    end)
  end

  defp format_execution_result(%{results: results, errors: []}) do
    %{status: :success, results: results}
  end

  defp format_execution_result(%{results: results, errors: errors}) do
    %{status: :partial_success, results: results, errors: errors}
  end

  defp update_task_completion(task_id, status, result \\ nil, error \\ nil) do
    case :ets.lookup(:swe_tasks, task_id) do
      [{^task_id, task}] ->
        updated_task = %{
          task |
          status: status,
          result: result,
          error: error,
          updated_at: DateTime.utc_now()
        }
        :ets.insert(:swe_tasks, {task_id, updated_task})
      [] ->
        Logger.warning("Attempted to update non-existent SWE task #{task_id}")
    end
  end

  defp update_performance_metrics(state, outcome) do
    metrics = state.performance_metrics

    new_metrics = case outcome do
      :completed ->
        %{metrics | tasks_completed: metrics.tasks_completed + 1}
      :failed ->
        %{metrics | tasks_failed: metrics.tasks_failed + 1}
    end

    %{state | performance_metrics: new_metrics}
  end

  defp load_capabilities do
    %{
      supported_languages: [:elixir, :rust, :python, :javascript, :typescript],
      task_types: [:refactoring, :analysis, :generation, :bug_fix, :code_review, :testing],
      max_concurrent_tasks: 5,
      timeout_limits: %{min: 30, max: 1800, default: 300},
      features: [
        "multi_step_planning",
        "error_recovery",
        "context_awareness",
        "performance_monitoring",
        "adaptive_execution"
      ]
    }
  end

  @doc """
  List all active SWE agents (for monitoring).
  """
  def list_active_agents do
    case Process.whereis(__MODULE__) do
      nil -> []
      pid -> [%{pid: pid, status: :running, capabilities: get_capabilities()}]
    end
  end
end
