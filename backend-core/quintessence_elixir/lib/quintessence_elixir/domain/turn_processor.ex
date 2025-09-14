defmodule QuintessenceElixir.TurnProcessor do
  @moduledoc """
  Turn Processor GenServer for handling turn-based AI interactions.
  Manages turn state, model communication, and tool execution coordination.
  """

  use GenServer
  require Logger

  defmodule Turn do
    @moduledoc """
    Turn data structure representing a single interaction turn.
    """
    defstruct [
      :id,
      :session_id,
      :status,
      :input,
      :output,
      :model_response,
      :tools_used,
      :error,
      :created_at,
      :started_at,
      :completed_at,
      :timeout
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Process a new turn for a session.
  """
  def process_turn(session_id, input, opts \\ []) do
    GenServer.call(__MODULE__, {:process_turn, session_id, input, opts}, :infinity)
  end

  @doc """
  Get turn by ID.
  """
  def get_turn(turn_id) do
    GenServer.call(__MODULE__, {:get_turn, turn_id})
  end

  @doc """
  Cancel a turn.
  """
  def cancel_turn(turn_id) do
    GenServer.call(__MODULE__, {:cancel_turn, turn_id})
  end

  @doc """
  Get turn status.
  """
  def get_turn_status(turn_id) do
    GenServer.call(__MODULE__, {:get_turn_status, turn_id})
  end

  @doc """
  List turns for a session.
  """
  def list_session_turns(session_id) do
    GenServer.call(__MODULE__, {:list_session_turns, session_id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Turn Processor")

    # Initialize ETS table for turn storage
    :ets.new(:turns, [:named_table, :set, :protected, read_concurrency: true])

    {:ok, %{next_id: 1, active_turns: %{}}}
  end

  @impl true
  def handle_call({:process_turn, session_id, input, opts}, from, state) do
    turn_id = generate_turn_id(state.next_id)
    timeout = Keyword.get(opts, :timeout, 300)  # 5 minutes default

    turn = %Turn{
      id: turn_id,
      session_id: session_id,
      status: :processing,
      input: input,
      tools_used: [],
      created_at: DateTime.utc_now(),
      started_at: DateTime.utc_now(),
      timeout: timeout
    }

    # Store turn
    :ets.insert(:turns, {turn_id, turn})

    # Start turn processing asynchronously
    pid = spawn_link(fn -> process_turn_async(turn, from) end)

    new_active_turns = Map.put(state.active_turns, turn_id, pid)
    new_state = %{state | next_id: state.next_id + 1, active_turns: new_active_turns}

    # Don't reply here - the async process will reply
    {:noreply, new_state}
  end

  @impl true
  def handle_call({:get_turn, turn_id}, _from, state) do
    case :ets.lookup(:turns, turn_id) do
      [{^turn_id, turn}] -> {:reply, {:ok, turn}, state}
      [] -> {:reply, {:error, :turn_not_found}, state}
    end
  end

  @impl true
  def handle_call({:cancel_turn, turn_id}, _from, state) do
    case Map.get(state.active_turns, turn_id) do
      nil ->
        {:reply, {:error, :turn_not_active}, state}
      pid ->
        Process.exit(pid, :kill)

        case :ets.lookup(:turns, turn_id) do
          [{^turn_id, turn}] ->
            updated_turn = %{turn | status: :cancelled, completed_at: DateTime.utc_now()}
            :ets.insert(:turns, {turn_id, updated_turn})
          [] -> :ok
        end

        new_active_turns = Map.delete(state.active_turns, turn_id)
        new_state = %{state | active_turns: new_active_turns}

        Logger.info("Cancelled turn #{turn_id}")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:get_turn_status, turn_id}, _from, state) do
    case :ets.lookup(:turns, turn_id) do
      [{^turn_id, turn}] -> {:reply, {:ok, turn.status}, state}
      [] -> {:reply, {:error, :turn_not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_session_turns, session_id}, _from, state) do
    turns = :ets.select(:turns, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :session_id, :"$2"}, {:const, session_id}}
      ], [:"$2"]}
    ])
    {:reply, turns, state}
  end

  @impl true
  def handle_info({:turn_completed, turn_id, result}, state) do
    # Update turn with result
    case :ets.lookup(:turns, turn_id) do
      [{^turn_id, turn}] ->
        updated_turn = %{
          turn |
          status: :completed,
          output: result,
          completed_at: DateTime.utc_now()
        }
        :ets.insert(:turns, {turn_id, updated_turn})

        Logger.info("Turn #{turn_id} completed successfully")
      [] ->
        Logger.warning("Received completion for unknown turn #{turn_id}")
    end

    new_active_turns = Map.delete(state.active_turns, turn_id)
    {:noreply, %{state | active_turns: new_active_turns}}
  end

  @impl true
  def handle_info({:turn_failed, turn_id, error}, state) do
    # Update turn with error
    case :ets.lookup(:turns, turn_id) do
      [{^turn_id, turn}] ->
        updated_turn = %{
          turn |
          status: :failed,
          error: error,
          completed_at: DateTime.utc_now()
        }
        :ets.insert(:turns, {turn_id, updated_turn})

        Logger.error("Turn #{turn_id} failed: #{inspect(error)}")
      [] ->
        Logger.warning("Received failure for unknown turn #{turn_id}")
    end

    new_active_turns = Map.delete(state.active_turns, turn_id)
    {:noreply, %{state | active_turns: new_active_turns}}
  end

  # Helper Functions

  defp generate_turn_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "turn_#{timestamp}_#{next_id}"
  end

  defp process_turn_async(turn, from) do
    try do
      # Get session configuration
      {:ok, session} = QuintessenceElixir.SessionManager.get_session(turn.session_id)

      # Process the turn
      result = execute_turn(turn, session)

      # Update turn status
      QuintessenceElixir.TurnProcessor.update_turn_status(turn.id, :completed, result)

      # Reply to caller
      GenServer.reply(from, {:ok, result})
    catch
      kind, reason ->
        error = {kind, reason, __STACKTRACE__}

        # Update turn status
        QuintessenceElixir.TurnProcessor.update_turn_status(turn.id, :failed, nil, error)

        # Reply to caller
        GenServer.reply(from, {:error, error})
    end
  end

  defp execute_turn(turn, session) do
    Logger.info("Processing turn #{turn.id} for session #{turn.session_id}")

    # Call AI model (placeholder for actual AI integration)
    ai_response = call_ai_model(turn.input, session.config)

    # Process any tool calls in the response
    processed_response = process_tool_calls(ai_response, turn.id, session)

    processed_response
  end

  defp call_ai_model(input, config) do
    Logger.info("Calling AI model: #{config.model}")

    # Try to use the new AI/ML system first
    case use_ai_ml_system(input, config) do
      {:ok, result} ->
        result

      {:error, reason} ->
        Logger.warning("AI/ML system failed: #{inspect(reason)}, falling back to legacy implementation")
        call_legacy_ai_model(input, config)
    end
  end

  defp use_ai_ml_system(input, config) do
    try do
      # Try to use OpenSWE framework first for software engineering tasks
      case detect_swe_task(input) do
        {:swe_task, task_type} ->
          use_openswe_system(input, config, task_type)
        :regular_task ->
          use_regular_ai_ml_system(input, config)
      end
    catch
      kind, reason ->
        Logger.error("AI/ML system error: #{inspect({kind, reason})}")
        {:error, {:ai_ml_system_error, {kind, reason}}}
    end
  end

  defp detect_swe_task(input) do
    # Detect if this is a software engineering task that should use OpenSWE
    swe_keywords = [
      "refactor", "analyze", "review", "generate", "fix", "bug", "test",
      "optimize", "document", "architecture", "design", "code", "function",
      "class", "module", "dependency", "performance", "security"
    ]

    if Enum.any?(swe_keywords, &String.contains?(String.downcase(input), &1)) do
      task_type = cond do
        String.contains?(String.downcase(input), "refactor") -> :refactoring
        String.contains?(String.downcase(input), "analyze") -> :analysis
        String.contains?(String.downcase(input), "review") -> :review
        String.contains?(String.downcase(input), "generate") -> :generation
        String.contains?(String.downcase(input), "fix") or String.contains?(String.downcase(input), "bug") -> :bug_fix
        String.contains?(String.downcase(input), "test") -> :testing
        String.contains?(String.downcase(input), "document") -> :documentation
        true -> :general
      end

      {:swe_task, task_type}
    else
      :regular_task
    end
  end

  defp use_openswe_system(input, config, task_type) do
    Logger.info("Using OpenSWE framework for task type: #{task_type}")

    # Initialize OpenSWE framework
    case QuintessenceElixir.AI.ML.OpenSWE.init() do
      :ok ->
        # Route to appropriate OpenSWE component based on task type
        case task_type do
          :refactoring ->
            handle_openswe_refactoring(input, config)
          :analysis ->
            handle_openswe_analysis(input, config)
          :review ->
            handle_openswe_review(input, config)
          :generation ->
            handle_openswe_generation(input, config)
          :bug_fix ->
            handle_openswe_bug_fix(input, config)
          :testing ->
            handle_openswe_testing(input, config)
          :documentation ->
            handle_openswe_documentation(input, config)
          _ ->
            handle_openswe_general(input, config)
        end

      :already_started ->
        # OpenSWE already initialized, proceed
        handle_openswe_general(input, config)

      error ->
        Logger.warning("Failed to initialize OpenSWE: #{inspect(error)}, falling back to regular AI/ML")
        use_regular_ai_ml_system(input, config)
    end
  end

  # OpenSWE Task Handlers

  defp handle_openswe_refactoring(input, config) do
    Logger.info("Handling refactoring task with OpenSWE")

    # Extract code from input or use context
    code = extract_code_from_input(input)

    case QuintessenceElixir.AI.ML.OpenSWE.Refactoring.refactor(code, :auto) do
      {:ok, result} ->
        {:ok, %{
          content: format_refactoring_result(result),
          model: "openswe-refactoring",
          usage: %{tokens: 1000},
          tool_calls: [],
          ai_ml_used: true,
          openswe_used: true,
          task_type: :refactoring
        }}
      {:error, reason} ->
        Logger.error("OpenSWE refactoring failed: #{inspect(reason)}")
        use_regular_ai_ml_system(input, config)
    end
  end

  defp handle_openswe_analysis(input, config) do
    Logger.info("Handling analysis task with OpenSWE")

    code = extract_code_from_input(input)

    case QuintessenceElixir.AI.ML.OpenSWE.CodeAnalysis.analyze(code, :auto) do
      {:ok, result} ->
        {:ok, %{
          content: format_analysis_result(result),
          model: "openswe-analysis",
          usage: %{tokens: 800},
          tool_calls: [],
          ai_ml_used: true,
          openswe_used: true,
          task_type: :analysis
        }}
      {:error, reason} ->
        Logger.error("OpenSWE analysis failed: #{inspect(reason)}")
        use_regular_ai_ml_system(input, config)
    end
  end

  defp handle_openswe_review(input, config) do
    Logger.info("Handling code review task with OpenSWE")

    code = extract_code_from_input(input)

    case QuintessenceElixir.AI.ML.OpenSWE.SWECapabilities.review_code(code, []) do
      {:ok, result} ->
        {:ok, %{
          content: format_review_result(result),
          model: "openswe-review",
          usage: %{tokens: 600},
          tool_calls: [],
          ai_ml_used: true,
          openswe_used: true,
          task_type: :review
        }}
      {:error, reason} ->
        Logger.error("OpenSWE review failed: #{inspect(reason)}")
        use_regular_ai_ml_system(input, config)
    end
  end

  defp handle_openswe_generation(input, config) do
    Logger.info("Handling code generation task with OpenSWE")

    case QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration.generate(input, %{}) do
      {:ok, result} ->
        {:ok, %{
          content: result.generated_code,
          model: "openswe-generation",
          usage: %{tokens: 1200},
          tool_calls: [],
          ai_ml_used: true,
          openswe_used: true,
          task_type: :generation
        }}
      {:error, reason} ->
        Logger.error("OpenSWE generation failed: #{inspect(reason)}")
        use_regular_ai_ml_system(input, config)
    end
  end

  defp handle_openswe_bug_fix(input, config) do
    Logger.info("Handling bug fix task with OpenSWE")

    code = extract_code_from_input(input)

    case QuintessenceElixir.AI.ML.OpenSWE.SWECapabilities.detect_bugs(code, :auto) do
      {:ok, result} ->
        {:ok, %{
          content: format_bug_fix_result(result),
          model: "openswe-bug-fix",
          usage: %{tokens: 900},
          tool_calls: [],
          ai_ml_used: true,
          openswe_used: true,
          task_type: :bug_fix
        }}
      {:error, reason} ->
        Logger.error("OpenSWE bug detection failed: #{inspect(reason)}")
        use_regular_ai_ml_system(input, config)
    end
  end

  defp handle_openswe_testing(input, config) do
    Logger.info("Handling testing task with OpenSWE")

    code = extract_code_from_input(input)

    case QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration.generate_tests(code, :auto) do
      {:ok, result} ->
        {:ok, %{
          content: result.generated_code,
          model: "openswe-testing",
          usage: %{tokens: 1000},
          tool_calls: [],
          ai_ml_used: true,
          openswe_used: true,
          task_type: :testing
        }}
      {:error, reason} ->
        Logger.error("OpenSWE test generation failed: #{inspect(reason)}")
        use_regular_ai_ml_system(input, config)
    end
  end

  defp handle_openswe_documentation(input, config) do
    Logger.info("Handling documentation task with OpenSWE")

    code = extract_code_from_input(input)

    case QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration.generate_documentation(code, :auto) do
      {:ok, result} ->
        {:ok, %{
          content: result.generated_code,
          model: "openswe-documentation",
          usage: %{tokens: 700},
          tool_calls: [],
          ai_ml_used: true,
          openswe_used: true,
          task_type: :documentation
        }}
      {:error, reason} ->
        Logger.error("OpenSWE documentation failed: #{inspect(reason)}")
        use_regular_ai_ml_system(input, config)
    end
  end

  defp handle_openswe_general(input, config) do
    Logger.info("Handling general task with OpenSWE")

    # Use the SWE Agent for complex tasks
    case QuintessenceElixir.AI.ML.OpenSWE.Agent.execute_task(input, %{}) do
      {:ok, result} ->
        {:ok, %{
          content: format_swe_agent_result(result),
          model: "openswe-agent",
          usage: %{tokens: 1500},
          tool_calls: [],
          ai_ml_used: true,
          openswe_used: true,
          task_type: :general
        }}
      {:error, reason} ->
        Logger.error("OpenSWE agent failed: #{inspect(reason)}")
        use_regular_ai_ml_system(input, config)
    end
  end

  # Regular AI/ML System (existing functionality)

  defp use_regular_ai_ml_system(input, config) do
    Logger.info("Using regular AI/ML system")

    # Initialize AI/ML system if not already initialized
    case QuintessenceElixir.AI.ML.init() do
      :ok ->
        # Use the inference coordinator for text generation
        case QuintessenceElixir.AI.ML.Inference.InferenceCoordinator.generate_text(input, config.model || "gpt-3.5-turbo") do
          {:ok, result} ->
            # Convert result to expected format
            {:ok, %{
              content: result.output,
              model: result.model_name,
              usage: result.usage,
              tool_calls: detect_tool_calls(input),
              ai_ml_used: true,
              openswe_used: false
            }}

          {:error, reason} ->
            {:error, reason}
        end

      :already_started ->
        # System already initialized, proceed with inference
        case QuintessenceElixir.AI.ML.Inference.InferenceCoordinator.generate_text(input, config.model || "gpt-3.5-turbo") do
          {:ok, result} ->
            {:ok, %{
              content: result.output,
              model: result.model_name,
              usage: result.usage,
              tool_calls: detect_tool_calls(input),
              ai_ml_used: true,
              openswe_used: false
            }}

          {:error, reason} ->
            {:error, reason}
        end

      error ->
        {:error, {:ai_ml_init_failed, error}}
    end
  end

  # Utility Functions

  defp extract_code_from_input(input) do
    # Extract code blocks from input (simplified)
    case Regex.run(~r/```[\w]*\n(.*?)```/s, input) do
      [_, code] -> String.trim(code)
      _ -> input  # If no code blocks, use the entire input
    end
  end

  # Result Formatting Functions

  defp format_refactoring_result(result) do
    """
    ## Refactoring Results

    **Original Code:**
    ```
    #{result.original_code}
    ```

    **Refactored Code:**
    ```
    #{result.refactored_code}
    ```

    **Changes Applied:**
    #{Enum.map_join(result.changes, "\n", &"- #{&1.type}: #{inspect(&1)}")}

    **Complexity Reduction:** #{result.complexity_reduction}
    **Maintainability Improvement:** #{result.maintainability_improvement}%

    **Suggestions:**
    #{Enum.map_join(result.suggestions, "\n", &"- #{&1}")}
    """
  end

  defp format_analysis_result(result) do
    """
    ## Code Analysis Results

    **Language:** #{result.language}
    **Complexity Score:** #{result.complexity_score}/100
    **Maintainability Score:** #{result.maintainability_score}/100
    **Code Quality Score:** #{calculate_quality_score(result)}/100

    **Security Issues:** #{length(result.security_issues)}
    **Performance Issues:** #{length(result.performance_issues)}

    **Suggestions:**
    #{Enum.map_join(result.suggestions, "\n", &"- #{&1}")}
    """
  end

  defp format_review_result(result) do
    """
    ## Code Review Results

    **Overall Score:** #{result.overall_score}/100
    **Issues Found:** #{length(result.issues)}

    **Issues:**
    #{Enum.map_join(result.issues, "\n", &"- **#{&1.severity}**: #{&1.description}")}

    **Strengths:**
    #{Enum.map_join(result.strengths, "\n", &"- #{&1}")}

    **Recommendations:**
    #{Enum.map_join(result.recommendations, "\n", &"- #{&1}")}
    """
  end

  defp format_bug_fix_result(result) do
    """
    ## Bug Detection Results

    **Bugs Found:** #{length(result.findings)}

    **Detected Issues:**
    #{Enum.map_join(result.findings, "\n", fn bug ->
      "- **#{bug.type}** (#{bug.severity}): #{bug.description}"
    end)}

    **Recommendations:**
    #{Enum.map_join(result.recommendations, "\n", &"- #{&1}")}
    """
  end

  defp format_swe_agent_result(result) do
    """
    ## SWE Agent Results

    **Task Completed Successfully**

    The software engineering task has been processed using advanced AI capabilities.

    **Results:**
    #{inspect(result, pretty: true)}
    """
  end

  defp calculate_quality_score(result) do
    # Calculate overall quality score from analysis result
    base_score = 50
    security_penalty = length(result.security_issues) * 5
    performance_penalty = length(result.performance_issues) * 3
    complexity_bonus = max(0, 100 - result.complexity_score) / 2

    max(0, min(100, base_score - security_penalty - performance_penalty + complexity_bonus))
  end

  defp call_legacy_ai_model(input, config) do
    # Fallback to original implementation
    Logger.info("Using legacy AI model call")

    %{
      content: "I'll help you with: #{input}",
      model: config.model,
      usage: %{prompt_tokens: 100, completion_tokens: 50, total_tokens: 150},
      tool_calls: detect_tool_calls(input),
      ai_ml_used: false
    }
  end

  defp detect_tool_calls(input) do
    # Simple pattern matching to detect tool calls in input
    # In a real implementation, this would be done by the AI model
    cond do
      String.contains?(input, "run") or String.contains?(input, "execute") ->
        [%{type: "command", command: "ls", args: ["-la"]}]

      String.contains?(input, "file") or String.contains?(input, "read") ->
        [%{type: "file_operation", operation: "read", path: "/tmp/example.txt"}]

      String.contains?(input, "search") ->
        [%{type: "mcp_tool", server: "file_search", tool: "grep", arguments: %{pattern: "TODO"}}]

      true ->
        []
    end
  end

  defp process_tool_calls(ai_response, turn_id, session) do
    tool_results = Enum.map(ai_response.tool_calls || [], fn tool_call ->
      execute_tool_call(tool_call, turn_id, session)
    end)

    # Update response with tool results
    %{ai_response |
      tools_used: tool_results,
      tool_calls: nil  # Remove tool calls from final response
    }
  end

  defp execute_tool_call(%{type: "command"} = tool_call, turn_id, session) do
    Logger.info("Executing command tool call: #{tool_call.command}")

    case QuintessenceElixir.ToolExecutor.execute_command(
           tool_call.command,
           tool_call.args || [],
           timeout: 30,
           approval_required: true
         ) do
      {:ok, execution_id} ->
        # Wait for completion (in real implementation, this would be async)
        Process.sleep(1000)
        %{type: "command", execution_id: execution_id, status: "completed"}

      {:error, reason} ->
        %{type: "command", error: reason, status: "failed"}
    end
  end

  defp execute_tool_call(%{type: "file_operation"} = tool_call, turn_id, session) do
    Logger.info("Executing file operation: #{tool_call.operation}")

    case QuintessenceElixir.ToolExecutor.execute_file_operation(
           tool_call.operation,
           tool_call.path,
           tool_call.content,
           approval_required: true
         ) do
      {:ok, execution_id} ->
        # Wait for completion (in real implementation, this would be async)
        Process.sleep(500)
        %{type: "file_operation", execution_id: execution_id, status: "completed"}

      {:error, reason} ->
        %{type: "file_operation", error: reason, status: "failed"}
    end
  end

  defp execute_tool_call(%{type: "mcp_tool"} = tool_call, turn_id, session) do
    Logger.info("Executing MCP tool: #{tool_call.server}.#{tool_call.tool}")

    tool_call_struct = %{
      server: tool_call.server,
      tool_name: tool_call.tool,
      arguments: tool_call.arguments
    }

    case QuintessenceElixir.ToolExecutor.execute_tool(tool_call_struct, approval_required: true) do
      {:ok, execution_id} ->
        # Wait for completion (in real implementation, this would be async)
        Process.sleep(1000)
        %{type: "mcp_tool", execution_id: execution_id, status: "completed"}

      {:error, reason} ->
        %{type: "mcp_tool", error: reason, status: "failed"}
    end
  end

  # Internal function to update turn status
  def update_turn_status(turn_id, status, result \\ nil, error \\ nil) do
    GenServer.cast(__MODULE__, {:update_turn_status, turn_id, status, result, error})
  end

  @impl true
  def handle_cast({:update_turn_status, turn_id, status, result, error}, state) do
    case :ets.lookup(:turns, turn_id) do
      [{^turn_id, turn}] ->
        updated_turn = %{
          turn |
          status: status,
          output: result,
          error: error,
          completed_at: if(status in [:completed, :failed, :cancelled], do: DateTime.utc_now(), else: turn.completed_at)
        }
        :ets.insert(:turns, {turn_id, updated_turn})
      [] ->
        Logger.warning("Attempted to update non-existent turn #{turn_id}")
    end
    {:noreply, state}
  end
end
