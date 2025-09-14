defmodule QuintessenceElixir.AI.ML.OpenSWE do
  @moduledoc """
  OpenSWE (Open Software Engineering) Framework for advanced coding agent features.

  This module provides the core framework for software engineering automation,
  inspired by JetBrains Junie and SWE-agent. It integrates with the existing
  AI/ML system to provide sophisticated code analysis, refactoring, and
  intelligent development capabilities.
  """

  alias QuintessenceElixir.AI.ML.{
    OpenSWE.Agent,
    OpenSWE.CodeAnalysis,
    OpenSWE.Refactoring,
    OpenSWE.ProjectUnderstanding,
    OpenSWE.CodeGeneration,
    OpenSWE.Editing,
    OpenSWE.SWECapabilities
  }

  require Logger

  @doc """
  Initialize the OpenSWE framework.
  """
  def init(opts \\ []) do
    Logger.info("Initializing OpenSWE framework")

    # Initialize AI/ML system first
    case QuintessenceElixir.AI.ML.init(opts) do
      :ok ->
        # Start OpenSWE supervisor
        case Process.whereis(QuintessenceElixir.AI.ML.OpenSWE.Supervisor) do
          nil ->
            {:ok, _pid} = QuintessenceElixir.AI.ML.OpenSWE.Supervisor.start_link(opts)
            Logger.info("OpenSWE framework initialized successfully")
            :ok
          _pid ->
            Logger.info("OpenSWE framework already initialized")
            :already_started
        end

      error ->
        Logger.error("Failed to initialize AI/ML system for OpenSWE: #{inspect(error)}")
        error
    end
  end

  @doc """
  Analyze code using OpenSWE capabilities.
  """
  def analyze_code(code, language \\ :auto, opts \\ []) do
    CodeAnalysis.analyze(code, language, opts)
  end

  @doc """
  Perform intelligent code refactoring.
  """
  def refactor_code(code, refactoring_type, opts \\ []) do
    Refactoring.refactor(code, refactoring_type, opts)
  end

  @doc """
  Understand project structure and dependencies.
  """
  def understand_project(project_path, opts \\ []) do
    ProjectUnderstanding.analyze_project(project_path, opts)
  end

  @doc """
  Generate code intelligently based on context.
  """
  def generate_code(prompt, context, opts \\ []) do
    CodeGeneration.generate(prompt, context, opts)
  end

  @doc """
  Perform advanced code editing operations.
  """
  def edit_code(code, operations, opts \\ []) do
    Editing.apply_operations(code, operations, opts)
  end

  @doc """
  Execute SWE-agent capabilities for complex tasks.
  """
  def execute_swe_task(task_description, context, opts \\ []) do
    SWECapabilities.execute_task(task_description, context, opts)
  end

  @doc """
  Detect bugs and issues in code.
  """
  def detect_bugs(code, language \\ :auto, opts \\ []) do
    SWECapabilities.detect_bugs(code, language, opts)
  end

  @doc """
  Perform automated code review.
  """
  def review_code(code, standards \\ [], opts \\ []) do
    SWECapabilities.review_code(code, standards, opts)
  end

  @doc """
  Get framework health and capabilities status.
  """
  def health_check do
    %{
      ai_ml_status: QuintessenceElixir.AI.ML.health_check(),
      swe_capabilities: SWECapabilities.get_capabilities(),
      active_agents: Agent.list_active_agents(),
      memory_usage: :erlang.memory(),
      system_info: %{
        otp_version: :erlang.system_info(:otp_release),
        elixir_version: System.version(),
        node: Node.self()
      }
    }
  end

  @doc """
  Shutdown OpenSWE framework gracefully.
  """
  def shutdown do
    Logger.info("Shutting down OpenSWE framework")

    # Stop supervisor
    case Process.whereis(QuintessenceElixir.AI.ML.OpenSWE.Supervisor) do
      nil -> :ok
      pid ->
        Supervisor.stop(pid)
        :ok
    end
  end

  @doc """
  Get supported languages and capabilities.
  """
  def get_supported_languages do
    [
      elixir: ["refactoring", "analysis", "generation", "testing"],
      rust: ["refactoring", "analysis", "generation", "testing"],
      python: ["refactoring", "analysis", "generation", "testing"],
      javascript: ["refactoring", "analysis", "generation", "testing"],
      typescript: ["refactoring", "analysis", "generation", "testing"],
      go: ["refactoring", "analysis", "generation"],
      java: ["refactoring", "analysis", "generation"],
      csharp: ["refactoring", "analysis", "generation"]
    ]
  end

  @doc """
  Get available SWE capabilities.
  """
  def get_capabilities do
    %{
      code_analysis: [
        "static_analysis",
        "complexity_analysis",
        "security_scanning",
        "performance_analysis",
        "maintainability_assessment"
      ],
      refactoring: [
        "extract_method",
        "rename_variables",
        "optimize_imports",
        "remove_dead_code",
        "pattern_application"
      ],
      project_understanding: [
        "dependency_mapping",
        "structure_analysis",
        "documentation_generation",
        "context_aware_suggestions"
      ],
      code_generation: [
        "function_generation",
        "class_generation",
        "test_generation",
        "documentation_generation"
      ],
      advanced_editing: [
        "multi_file_editing",
        "refactoring_across_modules",
        "ai_powered_search_replace",
        "automated_formatting"
      ],
      swe_agent: [
        "bug_detection",
        "code_review",
        "technical_debt_analysis",
        "code_maintainability"
      ]
    }
  end
end
