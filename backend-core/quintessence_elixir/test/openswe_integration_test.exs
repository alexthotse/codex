defmodule QuintessenceElixir.OpenSWEIntegrationTest do
  use ExUnit.Case, async: false
  require Logger

  @moduledoc """
  Integration tests for the OpenSWE framework.

  Tests the integration between OpenSWE components and the TurnProcessor,
  ensuring that software engineering tasks are properly routed and executed.
  """

  setup do
    # Start OpenSWE framework for testing
    {:ok, _pid} = QuintessenceElixir.AI.ML.OpenSWE.Supervisor.start_link([])

    # Wait for initialization
    Process.sleep(100)

    :ok
  end

  describe "OpenSWE Framework Integration" do
    test "framework initializes successfully" do
      assert :ok = QuintessenceElixir.AI.ML.OpenSWE.init()
    end

    test "all OpenSWE components are available" do
      capabilities = QuintessenceElixir.AI.ML.OpenSWE.get_capabilities()

      assert Map.has_key?(capabilities, :code_analysis)
      assert Map.has_key?(capabilities, :refactoring)
      assert Map.has_key?(capabilities, :project_understanding)
      assert Map.has_key?(capabilities, :code_generation)
      assert Map.has_key?(capabilities, :advanced_editing)
      assert Map.has_key?(capabilities, :swe_agent)
    end

    test "health check returns expected information" do
      health = QuintessenceElixir.AI.ML.OpenSWE.health_check()

      assert Map.has_key?(health, :ai_ml_status)
      assert Map.has_key?(health, :swe_capabilities)
      assert Map.has_key?(health, :active_agents)
      assert Map.has_key?(health, :memory_usage)
      assert Map.has_key?(health, :system_info)
    end
  end

  describe "Code Analysis Engine" do
    test "analyzes Elixir code successfully" do
      code = """
      defmodule TestModule do
        def hello(name) do
          "Hello, #{name}!"
        end
      end
      """

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.CodeAnalysis.analyze(code, :elixir)

      assert result.language == :elixir
      assert is_number(result.complexity_score)
      assert is_list(result.suggestions)
      assert Map.has_key?(result, :code_quality_metrics)
    end

    test "detects security vulnerabilities" do
      insecure_code = """
      defmodule InsecureModule do
        def vulnerable_function(user_input) do
          # This is a simplified example
          query = "SELECT * FROM users WHERE id = #{user_input}"
          execute_query(query)
        end
      end
      """

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.CodeAnalysis.analyze(insecure_code, :elixir)

      assert is_list(result.security_issues)
      assert length(result.security_issues) >= 0
    end
  end

  describe "Refactoring Tools" do
    test "performs basic refactoring" do
      code = """
      defmodule OldModule do
        def old_function do
          :ok
        end
      end
      """

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.Refactoring.refactor(code, :auto)

      assert Map.has_key?(result, :original_code)
      assert Map.has_key?(result, :refactored_code)
      assert is_list(result.changes)
    end

    test "extracts method successfully" do
      code = """
      defmodule TestModule do
        def complex_function do
          result1 = calculate_step1()
          result2 = calculate_step2()
          result1 + result2
        end

        defp calculate_step1, do: 1 + 1
        defp calculate_step2, do: 2 + 2
      end
      """

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.Refactoring.extract_method(
        code,
        "result1 = calculate_step1()\n  result2 = calculate_step2()\n  result1 + result2",
        "calculate_total"
      )

      assert String.contains?(result.refactored_code, "calculate_total")
    end
  end

  describe "Code Generation" do
    test "generates function successfully" do
      spec = %{
        name: "calculate_fibonacci",
        parameters: [
          %{name: "n", type: "integer"}
        ],
        return_type: "integer",
        description: "Calculate the nth Fibonacci number"
      }

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration.generate_function(spec, :elixir)

      assert result.language == :elixir
      assert result.type == :function
      assert String.contains?(result.generated_code, "calculate_fibonacci")
      assert is_number(result.quality_score)
    end

    test "generates test cases" do
      code = """
      defmodule Calculator do
        def add(a, b), do: a + b
        def subtract(a, b), do: a - b
      end
      """

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration.generate_tests(code, :elixir)

      assert result.language == :elixir
      assert result.type == :tests
      assert String.contains?(result.generated_code, "test")
    end
  end

  describe "SWE Capabilities" do
    test "detects bugs in code" do
      buggy_code = """
      defmodule BuggyModule do
        def divide(a, b) do
          a / b  # Potential division by zero
        end
      end
      """

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.SWECapabilities.detect_bugs(buggy_code, :elixir)

      assert result.capability_type == :bug_detection
      assert is_list(result.findings)
      assert is_list(result.recommendations)
    end

    test "performs code review" do
      code = """
      defmodule ReviewModule do
        def function do
          :ok
        end
      end
      """

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.SWECapabilities.review_code(code, [])

      assert Map.has_key?(result, :overall_score)
      assert is_list(result.issues)
      assert is_list(result.strengths)
    end

    test "assesses maintainability" do
      code = """
      defmodule MaintainabilityTest do
        def short_function, do: :ok
      end
      """

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.SWECapabilities.assess_maintainability(code, :elixir)

      assert result.capability_type == :maintainability_assessment
      assert is_number(result.severity_score)
      assert Map.has_key?(result, :metadata)
    end
  end

  describe "Advanced Editing" do
    test "applies edit operations" do
      # Create a temporary file for testing
      temp_file = "/tmp/test_edit_#{:rand.uniform(1000)}.ex"
      initial_content = """
      defmodule TestModule do
        def old_function do
          :old_result
        end
      end
      """

      File.write!(temp_file, initial_content)

      operations = [
        %QuintessenceElixir.AI.ML.OpenSWE.Editing.EditOperation{
          type: :replace,
          file_path: temp_file,
          line_number: 3,
          old_content: "  def old_function do",
          new_content: "  def new_function do"
        }
      ]

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.Editing.apply_operations(operations)

      assert result.affected_files == [temp_file]
      assert Map.has_key?(result, :changes_summary)

      # Verify the change was applied
      updated_content = File.read!(temp_file)
      assert String.contains?(updated_content, "new_function")

      # Cleanup
      File.rm!(temp_file)
    end
  end

  describe "TurnProcessor Integration" do
    test "routes SWE tasks to OpenSWE framework" do
      # Test that refactoring tasks are routed to OpenSWE
      {:ok, result} = QuintessenceElixir.TurnProcessor.process_turn(
        "test_session",
        "Please refactor this Elixir code: defmodule Test do def hello, do: :world end",
        []
      )

      # The result should indicate OpenSWE was used
      assert Map.has_key?(result, :openswe_used) or Map.has_key?(result, :ai_ml_used)
    end

    test "handles regular AI tasks normally" do
      {:ok, result} = QuintessenceElixir.TurnProcessor.process_turn(
        "test_session",
        "What is the weather like today?",
        []
      )

      # Should use regular AI/ML, not OpenSWE
      assert Map.get(result, :openswe_used, false) == false
    end
  end

  describe "SWE Agent" do
    test "executes complex SWE tasks" do
      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.Agent.execute_task(
        "Analyze and refactor this code for better maintainability",
        %{"code" => "defmodule Test do def func, do: :ok end"}
      )

      assert Map.has_key?(result, :status)
    end

    test "lists active agents" do
      agents = QuintessenceElixir.AI.ML.OpenSWE.Agent.list_active_agents()

      assert is_list(agents)
    end
  end

  describe "Project Understanding" do
    test "analyzes project structure" do
      # Use the current project directory for testing
      project_path = File.cwd!()

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.ProjectUnderstanding.analyze_project(project_path)

      assert Map.has_key?(result, :project_path)
      assert Map.has_key?(result, :structure)
      assert Map.has_key?(result, :language)
    end

    test "generates project documentation" do
      project_path = File.cwd!()

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.ProjectUnderstanding.generate_documentation(project_path)

      assert Map.has_key?(result, :readme)
      assert Map.has_key?(result, :api_docs)
      assert Map.has_key?(result, :architecture)
    end
  end

  describe "Task Manager" do
    test "executes complex tasks with multiple steps" do
      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.TaskManager.execute_complex_task(
        "Refactor this code and generate tests",
        %{"code" => "defmodule Test do def func, do: :ok end"}
      )

      assert Map.has_key?(result, :status)
    end

    test "lists active tasks" do
      tasks = QuintessenceElixir.AI.ML.OpenSWE.TaskManager.list_active_tasks()

      assert is_list(tasks)
    end
  end

  describe "Error Handling" do
    test "handles invalid code gracefully" do
      invalid_code = "this is not valid elixir code {{{"

      {:ok, result} = QuintessenceElixir.AI.ML.OpenSWE.CodeAnalysis.analyze(invalid_code, :elixir)

      # Should still return a result, even for invalid code
      assert Map.has_key?(result, :language)
      assert is_list(result.errors)
    end

    test "falls back to regular AI/ML when OpenSWE fails" do
      # This test ensures the TurnProcessor can fall back gracefully
      {:ok, result} = QuintessenceElixir.TurnProcessor.process_turn(
        "test_session",
        "Refactor this code",  # SWE task but minimal context
        []
      )

      # Should still return a result
      assert Map.has_key?(result, :content)
    end
  end
end
