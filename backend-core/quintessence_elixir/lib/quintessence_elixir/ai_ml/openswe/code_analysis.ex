defmodule QuintessenceElixir.AI.ML.OpenSWE.CodeAnalysis do
  @moduledoc """
  Code Analysis Engine for OpenSWE framework.

  Provides comprehensive static code analysis capabilities including:
  - Static analysis for multiple languages
  - Complexity analysis
  - Security vulnerability detection
  - Performance bottleneck identification
  - Code quality assessment
  - Maintainability metrics
  """

  use GenServer
  require Logger

  defmodule AnalysisResult do
    @moduledoc "Structure for code analysis results"
    defstruct [
      :language,
      :complexity_score,
      :security_issues,
      :performance_issues,
      :maintainability_score,
      :code_quality_metrics,
      :suggestions,
      :warnings,
      :errors,
      :analyzed_at
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyze code with comprehensive static analysis.
  """
  def analyze(code, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze, code, language, opts}, :infinity)
  end

  @doc """
  Analyze code complexity.
  """
  def analyze_complexity(code, language \\ :auto) do
    GenServer.call(__MODULE__, {:analyze_complexity, code, language})
  end

  @doc """
  Scan for security vulnerabilities.
  """
  def scan_security(code, language \\ :auto) do
    GenServer.call(__MODULE__, {:scan_security, code, language})
  end

  @doc """
  Identify performance bottlenecks.
  """
  def analyze_performance(code, language \\ :auto) do
    GenServer.call(__MODULE__, {:analyze_performance, code, language})
  end

  @doc """
  Assess code maintainability.
  """
  def assess_maintainability(code, language \\ :auto) do
    GenServer.call(__MODULE__, {:assess_maintainability, code, language})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting Code Analysis Engine")

    # Initialize analysis cache
    :ets.new(:analysis_cache, [:named_table, :set, :protected])

    # Load analysis rules and patterns
    rules = load_analysis_rules()

    {:ok, %{rules: rules, cache_enabled: Keyword.get(opts, :cache_enabled, true)}}
  end

  @impl true
  def handle_call({:analyze, code, language, opts}, _from, state) do
    cache_key = generate_cache_key(code, language, :full_analysis)

    # Check cache first
    if state.cache_enabled do
      case :ets.lookup(:analysis_cache, cache_key) do
        [{^cache_key, cached_result}] ->
          Logger.info("Returning cached analysis result")
          {:reply, {:ok, cached_result}, state}
        [] ->
          perform_full_analysis(code, language, opts, state)
      end
    else
      perform_full_analysis(code, language, opts, state)
    end
  end

  @impl true
  def handle_call({:analyze_complexity, code, language}, _from, state) do
    result = calculate_complexity(code, detect_language(code, language), state.rules)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:scan_security, code, language}, _from, state) do
    result = scan_for_security_issues(code, detect_language(code, language), state.rules)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:analyze_performance, code, language}, _from, state) do
    result = identify_performance_issues(code, detect_language(code, language), state.rules)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:assess_maintainability, code, language}, _from, state) do
    result = calculate_maintainability(code, detect_language(code, language), state.rules)
    {:reply, {:ok, result}, state}
  end

  # Analysis Functions

  defp perform_full_analysis(code, language, opts, state) do
    detected_language = detect_language(code, language)

    result = %AnalysisResult{
      language: detected_language,
      complexity_score: calculate_complexity_score(code, detected_language, state.rules),
      security_issues: scan_for_security_issues(code, detected_language, state.rules),
      performance_issues: identify_performance_issues(code, detected_language, state.rules),
      maintainability_score: calculate_maintainability_score(code, detected_language, state.rules),
      code_quality_metrics: calculate_quality_metrics(code, detected_language, state.rules),
      suggestions: generate_suggestions(code, detected_language, state.rules),
      warnings: collect_warnings(code, detected_language, state.rules),
      errors: detect_errors(code, detected_language, state.rules),
      analyzed_at: DateTime.utc_now()
    }

    # Cache the result
    if state.cache_enabled do
      cache_key = generate_cache_key(code, language, :full_analysis)
      :ets.insert(:analysis_cache, {cache_key, result})
    end

    {:reply, {:ok, result}, state}
  end

  defp detect_language(code, :auto) do
    cond do
      String.contains?(code, "defmodule") and String.contains?(code, "def ") -> :elixir
      String.contains?(code, "fn ") and String.contains?(code, "end") -> :elixir
      String.contains?(code, "use GenServer") -> :elixir
      String.contains?(code, "defmodule ") -> :elixir
      String.contains?(code, "#include") or String.contains?(code, "int main") -> :c
      String.contains?(code, "public class") or String.contains?(code, "import java") -> :java
      String.contains?(code, "def ") and String.contains?(code, ":") -> :python
      String.contains?(code, "function") and String.contains?(code, "var ") -> :javascript
      String.contains?(code, "func ") and String.contains?(code, "package ") -> :go
      String.contains?(code, "fn ") and String.contains?(code, "let ") -> :rust
      String.contains?(code, "class ") and String.contains?(code, "def ") -> :python
      true -> :unknown
    end
  end

  defp detect_language(_code, language), do: language

  defp calculate_complexity_score(code, language, rules) do
    base_score = String.length(code) / 100  # Basic length-based score

    # Language-specific complexity calculations
    language_multiplier = case language do
      :elixir -> 1.0
      :rust -> 1.2
      :python -> 0.8
      :javascript -> 1.1
      :java -> 1.3
      :go -> 1.0
      _ -> 1.0
    end

    # Count control structures
    control_structures = count_patterns(code, rules["control_structures"] || [])
    nesting_score = calculate_nesting_depth(code, language)

    complexity = (base_score * language_multiplier) + (control_structures * 2) + (nesting_score * 3)

    # Normalize to 0-100 scale
    min(100, max(0, complexity))
  end

  defp scan_for_security_issues(code, language, rules) do
    security_patterns = rules["security_patterns"] || %{}

    issues = []

    # Check for common security vulnerabilities
    issues = issues ++ check_sql_injection(code, language)
    issues = issues ++ check_xss_vulnerabilities(code, language)
    issues = issues ++ check_hardcoded_secrets(code)
    issues = issues ++ check_insecure_functions(code, language, security_patterns)

    issues
  end

  defp identify_performance_issues(code, language, rules) do
    issues = []

    # Check for performance anti-patterns
    issues = issues ++ check_inefficient_loops(code, language)
    issues = issues ++ check_memory_leaks(code, language)
    issues = issues ++ check_nplusone_queries(code, language)
    issues = issues ++ check_unnecessary_computations(code, language)

    issues
  end

  defp calculate_maintainability_score(code, language, rules) do
    # Calculate based on various metrics
    lines_of_code = length(String.split(code, "\n"))
    comment_ratio = calculate_comment_ratio(code)
    function_length_avg = calculate_average_function_length(code, language)
    duplicate_code_score = detect_code_duplication(code)

    # Weighted scoring
    score = 100 -
            (lines_of_code * 0.1) -
            ((1 - comment_ratio) * 20) -
            (function_length_avg * 0.5) -
            (duplicate_code_score * 10)

    max(0, min(100, score))
  end

  defp calculate_quality_metrics(code, language, rules) do
    %{
      lines_of_code: length(String.split(code, "\n")),
      comment_ratio: calculate_comment_ratio(code),
      function_count: count_functions(code, language),
      average_function_length: calculate_average_function_length(code, language),
      cyclomatic_complexity: calculate_cyclomatic_complexity(code, language),
      test_coverage_estimate: estimate_test_coverage(code, language)
    }
  end

  # Helper Functions

  defp count_patterns(code, patterns) do
    Enum.reduce(patterns, 0, fn pattern, count ->
      count + (String.split(code, pattern) |> length()) - 1
    end)
  end

  defp calculate_nesting_depth(code, language) do
    # Simple nesting calculation based on indentation
    lines = String.split(code, "\n")
    max_depth = Enum.reduce(lines, 0, fn line, max_depth ->
      depth = count_indentation(line, language)
      max(depth, max_depth)
    end)
    max_depth
  end

  defp count_indentation(line, language) do
    indent_char = case language do
      :python -> " "
      :elixir -> " "
      :rust -> " "
      _ -> " "
    end

    indent_size = case language do
      :python -> 4
      _ -> 2
    end

    leading_whitespace = String.length(String.trim_leading(line, indent_char))
    (String.length(line) - leading_whitespace) / indent_size
  end

  defp check_sql_injection(code, language) do
    sql_patterns = ["SELECT", "INSERT", "UPDATE", "DELETE"]
    string_concat_patterns = case language do
      :elixir -> ["<> ", "#{}"]
      :python -> ["+", "%", ".format"]
      :javascript -> ["+", "${}"]
      _ -> ["+", "concat"]
    end

    has_sql = Enum.any?(sql_patterns, &String.contains?(code, &1))
    has_string_concat = Enum.any?(string_concat_patterns, &String.contains?(code, &1))

    if has_sql and has_string_concat do
      [%{type: :sql_injection, severity: :high, description: "Potential SQL injection vulnerability detected"}]
    else
      []
    end
  end

  defp check_xss_vulnerabilities(code, language) do
    if language in [:javascript, :typescript] do
      xss_patterns = ["innerHTML", "outerHTML", "document.write", "eval("]
      if Enum.any?(xss_patterns, &String.contains?(code, &1)) do
        [%{type: :xss, severity: :medium, description: "Potential XSS vulnerability detected"}]
      else
        []
      end
    else
      []
    end
  end

  defp check_hardcoded_secrets(code) do
    secret_patterns = ["password", "secret", "key", "token"]
    suspicious_strings = Regex.scan(~r/"[^"]*"/, code) ++ Regex.scan(~r/'[^']*'/, code)

    Enum.filter(suspicious_strings, fn [string] ->
      string_length = String.length(string) - 2  # Remove quotes
      string_length > 10 and Enum.any?(secret_patterns, &String.contains?(String.downcase(string), &1))
    end)
    |> Enum.map(fn [string] ->
      %{type: :hardcoded_secret, severity: :high, description: "Potential hardcoded secret detected: #{string}"}
    end)
  end

  defp check_insecure_functions(code, language, security_patterns) do
    insecure_functions = security_patterns[Atom.to_string(language)] || []
    Enum.filter(insecure_functions, &String.contains?(code, &1))
    |> Enum.map(&%{type: :insecure_function, severity: :medium, description: "Insecure function usage: #{&1}"})
  end

  defp check_inefficient_loops(code, language) do
    # Check for nested loops, large loops, etc.
    loop_patterns = case language do
      :elixir -> ["for ", "Enum.each", "Enum.map"]
      :python -> ["for ", "while "]
      :javascript -> ["for(", "while("]
      _ -> ["for ", "while "]
    end

    loop_count = Enum.reduce(loop_patterns, 0, fn pattern, count ->
      count + (String.split(code, pattern) |> length()) - 1
    end)

    if loop_count > 3 do
      [%{type: :inefficient_loops, severity: :low, description: "Multiple loops detected, consider optimization"}]
    else
      []
    end
  end

  defp check_memory_leaks(code, language) do
    # Language-specific memory leak detection
    case language do
      :elixir -> check_elixir_memory_leaks(code)
      :python -> check_python_memory_leaks(code)
      :javascript -> check_javascript_memory_leaks(code)
      _ -> []
    end
  end

  defp check_elixir_memory_leaks(code) do
    if String.contains?(code, "spawn_link") and not String.contains?(code, "Process.monitor") do
      [%{type: :memory_leak, severity: :medium, description: "Potential memory leak: unmonitored process"}]
    else
      []
    end
  end

  defp check_python_memory_leaks(code) do
    if String.contains?(code, "global ") do
      [%{type: :memory_leak, severity: :low, description: "Global variables may cause memory issues"}]
    else
      []
    end
  end

  defp check_javascript_memory_leaks(code) do
    if String.contains?(code, "setInterval") and not String.contains?(code, "clearInterval") do
      [%{type: :memory_leak, severity: :medium, description: "Potential memory leak: uncleared interval"}]
    else
      []
    end
  end

  defp check_nplusone_queries(code, language) do
    if language in [:elixir, :python, :javascript] do
      query_patterns = ["SELECT", "find", "query", "get"]
      loop_patterns = case language do
        :elixir -> ["Enum.each", "Enum.map"]
        :python -> ["for "]
        :javascript -> ["forEach", "map("]
      end

      has_queries = Enum.any?(query_patterns, &String.contains?(code, &1))
      has_loops = Enum.any?(loop_patterns, &String.contains?(code, &1))

      if has_queries and has_loops do
        [%{type: :nplusone_query, severity: :medium, description: "Potential N+1 query pattern detected"}]
      else
        []
      end
    else
      []
    end
  end

  defp check_unnecessary_computations(code, language) do
    # Check for repeated computations
    if String.contains?(code, "length(") and String.contains?(code, "length(") do
      [%{type: :unnecessary_computation, severity: :low, description: "Repeated length calculations detected"}]
    else
      []
    end
  end

  defp calculate_comment_ratio(code) do
    lines = String.split(code, "\n")
    total_lines = length(lines)

    comment_lines = Enum.count(lines, fn line ->
      String.starts_with?(String.trim(line), "#") or
      String.starts_with?(String.trim(line), "//") or
      String.starts_with?(String.trim(line), "%") or
      String.contains?(line, "# ") or
      String.contains?(line, "// ") or
      String.contains?(line, "/*")
    end)

    if total_lines > 0, do: comment_lines / total_lines, else: 0
  end

  defp count_functions(code, language) do
    function_patterns = case language do
      :elixir -> ["def ", "defp "]
      :python -> ["def "]
      :javascript -> ["function ", "=> "]
      :rust -> ["fn "]
      :java -> ["public ", "private ", "protected "]
      _ -> ["def ", "function "]
    end

    Enum.reduce(function_patterns, 0, fn pattern, count ->
      count + (String.split(code, pattern) |> length()) - 1
    end)
  end

  defp calculate_average_function_length(code, language) do
    function_count = count_functions(code, language)
    total_lines = length(String.split(code, "\n"))

    if function_count > 0, do: total_lines / function_count, else: 0
  end

  defp calculate_cyclomatic_complexity(code, language) do
    # Simplified cyclomatic complexity calculation
    decision_points = count_patterns(code, ["if ", "else", "case ", "cond ", "while ", "for "])
    function_count = count_functions(code, language)

    # Basic formula: E - N + 2P where P is the number of functions
    # Simplified version: decision points + function count
    decision_points + function_count
  end

  defp estimate_test_coverage(code, language) do
    # Very rough estimation based on code patterns
    has_tests = case language do
      :elixir -> String.contains?(code, "describe ") or String.contains?(code, "test ")
      :python -> String.contains?(code, "def test_") or String.contains?(code, "unittest")
      :javascript -> String.contains?(code, "describe(") or String.contains?(code, "it(")
      _ -> false
    end

    if has_tests, do: 70, else: 30  # Rough estimate
  end

  defp detect_code_duplication(code) do
    # Simple duplication detection - count repeated lines
    lines = String.split(code, "\n")
    unique_lines = Enum.uniq(lines)
    duplication_ratio = 1 - (length(unique_lines) / length(lines))

    duplication_ratio * 100
  end

  defp generate_suggestions(code, language, rules) do
    suggestions = []

    # Generate suggestions based on analysis
    if calculate_complexity_score(code, language, rules) > 70 do
      suggestions = ["Consider breaking down complex functions" | suggestions]
    end

    if calculate_comment_ratio(code) < 0.1 do
      suggestions = ["Add more comments for better maintainability" | suggestions]
    end

    if count_functions(code, language) > 10 do
      suggestions = ["Consider splitting into multiple modules" | suggestions]
    end

    suggestions
  end

  defp collect_warnings(code, language, rules) do
    warnings = []

    # Collect various warnings
    if String.length(code) > 1000 do
      warnings = ["File is quite large, consider splitting" | warnings]
    end

    if count_functions(code, language) == 0 do
      warnings = ["No functions detected, is this a valid code file?" | warnings]
    end

    warnings
  end

  defp detect_errors(code, language, rules) do
    errors = []

    # Basic syntax error detection
    case language do
      :elixir ->
        if String.contains?(code, "def ") and not String.contains?(code, "end") do
          errors = ["Missing 'end' keyword" | errors]
        end
      :python ->
        # Check for indentation issues (very basic)
        if String.contains?(code, "def ") and not String.contains?(code, "    ") do
          errors = ["Possible indentation issue" | errors]
        end
      _ -> :ok
    end

    errors
  end

  defp generate_cache_key(code, language, analysis_type) do
    # Generate a cache key based on code hash and parameters
    code_hash = :crypto.hash(:md5, code) |> Base.encode16()
    "#{code_hash}_#{language}_#{analysis_type}"
  end

  defp load_analysis_rules do
    %{
      "control_structures" => ["if ", "else", "case ", "cond ", "while ", "for ", "unless "],
      "security_patterns" => %{
        "elixir" => ["System.cmd", "File.rm", "eval"],
        "python" => ["eval(", "exec(", "pickle.load"],
        "javascript" => ["eval(", "innerHTML", "document.write"]
      }
    }
  end
end
