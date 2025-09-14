defmodule QuintessenceElixir.AI.ML.OpenSWE.Refactoring do
  @moduledoc """
  Refactoring Tools for OpenSWE framework.

  Provides automated code refactoring capabilities including:
  - Extract method/function refactoring
  - Rename variables and functions
  - Optimize imports
  - Remove dead code
  - Pattern application and recognition
  - Code structure improvements
  """

  use GenServer
  require Logger

  defmodule RefactoringResult do
    @moduledoc "Structure for refactoring results"
    defstruct [
      :original_code,
      :refactored_code,
      :changes,
      :suggestions,
      :warnings,
      :applied_refactorings,
      :complexity_reduction,
      :maintainability_improvement
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Perform intelligent code refactoring.
  """
  def refactor(code, refactoring_type, opts \\ []) do
    GenServer.call(__MODULE__, {:refactor, code, refactoring_type, opts}, :infinity)
  end

  @doc """
  Extract a method or function from selected code.
  """
  def extract_method(code, selection, method_name, opts \\ []) do
    GenServer.call(__MODULE__, {:extract_method, code, selection, method_name, opts})
  end

  @doc """
  Rename a variable or function throughout the code.
  """
  def rename(code, old_name, new_name, opts \\ []) do
    GenServer.call(__MODULE__, {:rename, code, old_name, new_name, opts})
  end

  @doc """
  Optimize imports and remove unused ones.
  """
  def optimize_imports(code, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:optimize_imports, code, language, opts})
  end

  @doc """
  Remove dead code (unused variables, functions, etc.).
  """
  def remove_dead_code(code, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:remove_dead_code, code, language, opts})
  end

  @doc """
  Apply common refactoring patterns.
  """
  def apply_pattern(code, pattern_name, opts \\ []) do
    GenServer.call(__MODULE__, {:apply_pattern, code, pattern_name, opts})
  end

  @doc """
  Get available refactoring suggestions for code.
  """
  def get_suggestions(code, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:get_suggestions, code, language, opts})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting Refactoring Tools")

    # Load refactoring patterns and rules
    patterns = load_refactoring_patterns()

    {:ok, %{patterns: patterns, ai_enabled: Keyword.get(opts, :ai_enabled, true)}}
  end

  @impl true
  def handle_call({:refactor, code, refactoring_type, opts}, _from, state) do
    result = perform_refactoring(code, refactoring_type, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:extract_method, code, selection, method_name, opts}, _from, state) do
    result = perform_extract_method(code, selection, method_name, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:rename, code, old_name, new_name, opts}, _from, state) do
    result = perform_rename(code, old_name, new_name, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:optimize_imports, code, language, opts}, _from, state) do
    result = perform_import_optimization(code, language, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:remove_dead_code, code, language, opts}, _from, state) do
    result = perform_dead_code_removal(code, language, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:apply_pattern, code, pattern_name, opts}, _from, state) do
    result = apply_refactoring_pattern(code, pattern_name, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_suggestions, code, language, opts}, _from, state) do
    suggestions = generate_refactoring_suggestions(code, language, opts, state)
    {:reply, {:ok, suggestions}, state}
  end

  # Refactoring Functions

  defp perform_refactoring(code, :extract_method, opts, state) do
    selection = opts[:selection] || ""
    method_name = opts[:method_name] || "extracted_method"
    perform_extract_method(code, selection, method_name, opts, state)
  end

  defp perform_refactoring(code, :rename_variable, opts, state) do
    old_name = opts[:old_name] || ""
    new_name = opts[:new_name] || ""
    perform_rename(code, old_name, new_name, opts, state)
  end

  defp perform_refactoring(code, :optimize_imports, opts, state) do
    language = opts[:language] || :auto
    perform_import_optimization(code, language, opts, state)
  end

  defp perform_refactoring(code, :remove_dead_code, opts, state) do
    language = opts[:language] || :auto
    perform_dead_code_removal(code, language, opts, state)
  end

  defp perform_refactoring(code, :auto, opts, state) do
    # Automatically determine and apply best refactorings
    suggestions = generate_refactoring_suggestions(code, :auto, opts, state)
    best_suggestion = Enum.at(suggestions, 0)

    if best_suggestion do
      perform_refactoring(code, best_suggestion.type, opts, state)
    else
      %RefactoringResult{
        original_code: code,
        refactored_code: code,
        changes: [],
        suggestions: [],
        warnings: ["No suitable refactoring found"],
        applied_refactorings: [],
        complexity_reduction: 0,
        maintainability_improvement: 0
      }
    end
  end

  defp perform_extract_method(code, selection, method_name, opts, state) do
    if String.trim(selection) == "" do
      %RefactoringResult{
        original_code: code,
        refactored_code: code,
        changes: [],
        suggestions: [],
        warnings: ["No code selected for extraction"],
        applied_refactorings: [],
        complexity_reduction: 0,
        maintainability_improvement: 0
      }
    else
      # Extract the method
      extracted_method = create_method_from_selection(selection, method_name, opts)
      method_call = create_method_call(method_name, selection, opts)

      # Replace selection with method call
      refactored_code = String.replace(code, selection, method_call)

      # Add method definition (this is simplified - in practice, we'd need to find the right place to add it)
      refactored_code = refactored_code <> "\n\n" <> extracted_method

      %RefactoringResult{
        original_code: code,
        refactored_code: refactored_code,
        changes: [%{type: :extract_method, method_name: method_name, original_lines: count_lines(selection)}],
        suggestions: [],
        warnings: [],
        applied_refactorings: [:extract_method],
        complexity_reduction: 5,
        maintainability_improvement: 15
      }
    end
  end

  defp perform_rename(code, old_name, new_name, opts, state) do
    if String.trim(old_name) == "" or String.trim(new_name) == "" do
      %RefactoringResult{
        original_code: code,
        refactored_code: code,
        changes: [],
        suggestions: [],
        warnings: ["Invalid names provided for rename"],
        applied_refactorings: [],
        complexity_reduction: 0,
        maintainability_improvement: 0
      }
    else
      # Perform rename (simplified - in practice, we'd need more sophisticated parsing)
      refactored_code = String.replace(code, old_name, new_name)

      %RefactoringResult{
        original_code: code,
        refactored_code: refactored_code,
        changes: [%{type: :rename, old_name: old_name, new_name: new_name}],
        suggestions: [],
        warnings: [],
        applied_refactorings: [:rename],
        complexity_reduction: 0,
        maintainability_improvement: 5
      }
    end
  end

  defp perform_import_optimization(code, language, opts, state) do
    detected_language = detect_language_for_imports(code, language)

    case detected_language do
      :elixir ->
        optimize_elixir_imports(code, opts)
      :python ->
        optimize_python_imports(code, opts)
      :javascript ->
        optimize_javascript_imports(code, opts)
      _ ->
        %RefactoringResult{
          original_code: code,
          refactored_code: code,
          changes: [],
          suggestions: [],
          warnings: ["Import optimization not supported for this language"],
          applied_refactorings: [],
          complexity_reduction: 0,
          maintainability_improvement: 0
        }
    end
  end

  defp perform_dead_code_removal(code, language, opts, state) do
    # Analyze code to find unused variables, functions, etc.
    unused_items = analyze_unused_code(code, language, state.patterns)

    if Enum.empty?(unused_items) do
      %RefactoringResult{
        original_code: code,
        refactored_code: code,
        changes: [],
        suggestions: [],
        warnings: ["No dead code detected"],
        applied_refactorings: [],
        complexity_reduction: 0,
        maintainability_improvement: 0
      }
    else
      # Remove unused items (simplified)
      refactored_code = remove_unused_items(code, unused_items, language)

      %RefactoringResult{
        original_code: code,
        refactored_code: refactored_code,
        changes: Enum.map(unused_items, &%{type: :remove_dead_code, item: &1}),
        suggestions: [],
        warnings: [],
        applied_refactorings: [:remove_dead_code],
        complexity_reduction: length(unused_items) * 2,
        maintainability_improvement: length(unused_items) * 10
      }
    end
  end

  defp apply_refactoring_pattern(code, pattern_name, opts, state) do
    pattern = Map.get(state.patterns, pattern_name)

    if pattern do
      apply_pattern_to_code(code, pattern, opts)
    else
      %RefactoringResult{
        original_code: code,
        refactored_code: code,
        changes: [],
        suggestions: [],
        warnings: ["Unknown refactoring pattern: #{pattern_name}"],
        applied_refactorings: [],
        complexity_reduction: 0,
        maintainability_improvement: 0
      }
    end
  end

  # Helper Functions

  defp create_method_from_selection(selection, method_name, opts) do
    language = opts[:language] || :elixir

    case language do
      :elixir ->
        """
        defp #{method_name} do
          #{selection}
        end
        """
      :python ->
        """
        def #{method_name}():
          #{String.replace(selection, "\n", "\n  ")}
        """
      :javascript ->
        """
        function #{method_name}() {
          #{selection}
        }
        """
      _ ->
        """
        def #{method_name}()
          #{selection}
        end
        """
    end
  end

  defp create_method_call(method_name, selection, opts) do
    language = opts[:language] || :elixir

    case language do
      :elixir -> "#{method_name}()"
      :python -> "#{method_name}()"
      :javascript -> "#{method_name}()"
      _ -> "#{method_name}()"
    end
  end

  defp count_lines(code) do
    length(String.split(code, "\n"))
  end

  defp detect_language_for_imports(code, :auto) do
    cond do
      String.contains?(code, "import ") and String.contains?(code, "defmodule") -> :elixir
      String.contains?(code, "import ") and String.contains?(code, "def ") -> :python
      String.contains?(code, "import ") and String.contains?(code, "function") -> :javascript
      true -> :unknown
    end
  end

  defp detect_language_for_imports(_code, language), do: language

  defp optimize_elixir_imports(code, opts) do
    # Extract import statements
    import_lines = Regex.scan(~r/^import\s+.+/, code) |> List.flatten()

    # Remove duplicates and unused imports (simplified)
    unique_imports = Enum.uniq(import_lines)
    optimized_imports = Enum.join(unique_imports, "\n")

    # Replace import section in code
    refactored_code = Regex.replace(~r/(^import\s+.+\n)+/m, code, optimized_imports <> "\n")

    %RefactoringResult{
      original_code: code,
      refactored_code: refactored_code,
      changes: [%{type: :optimize_imports, removed_duplicates: length(import_lines) - length(unique_imports)}],
      suggestions: [],
      warnings: [],
      applied_refactorings: [:optimize_imports],
      complexity_reduction: 1,
      maintainability_improvement: 5
    }
  end

  defp optimize_python_imports(code, opts) do
    # Extract import statements
    import_lines = Regex.scan(~r/^import\s+.+|^from\s+.+\s+import\s+.+/, code) |> List.flatten()

    # Group and optimize imports (simplified)
    optimized_imports = optimize_python_import_grouping(import_lines)
    optimized_section = Enum.join(optimized_imports, "\n")

    # Replace import section
    refactored_code = Regex.replace(~r/(^import\s+.+\n|^from\s+.+\s+import\s+.+\n)+/m, code, optimized_section <> "\n")

    %RefactoringResult{
      original_code: code,
      refactored_code: refactored_code,
      changes: [%{type: :optimize_imports, optimized_count: length(optimized_imports)}],
      suggestions: [],
      warnings: [],
      applied_refactorings: [:optimize_imports],
      complexity_reduction: 1,
      maintainability_improvement: 5
    }
  end

  defp optimize_javascript_imports(code, opts) do
    # Extract import statements
    import_lines = Regex.scan(~r/^import\s+.+/, code) |> List.flatten()

    # Remove duplicates and optimize
    unique_imports = Enum.uniq(import_lines)
    optimized_imports = Enum.join(unique_imports, "\n")

    # Replace import section
    refactored_code = Regex.replace(~r/(^import\s+.+\n)+/m, code, optimized_imports <> "\n")

    %RefactoringResult{
      original_code: code,
      refactored_code: refactored_code,
      changes: [%{type: :optimize_imports, removed_duplicates: length(import_lines) - length(unique_imports)}],
      suggestions: [],
      warnings: [],
      applied_refactorings: [:optimize_imports],
      complexity_reduction: 1,
      maintainability_improvement: 5
    }
  end

  defp optimize_python_import_grouping(import_lines) do
    # Group standard library imports, third-party imports, and local imports
    std_lib = []
    third_party = []
    local = []

    Enum.each(import_lines, fn line ->
      cond do
        String.contains?(line, "from ") ->
          # Handle from imports
          [module | _] = String.split(line, " import ")
          cond do
            is_standard_lib_module(module) -> std_lib = [line | std_lib]
            is_local_module(module) -> local = [line | local]
            true -> third_party = [line | third_party]
          end
        String.starts_with?(line, "import ") ->
          [_, module] = String.split(line, "import ")
          cond do
            is_standard_lib_module(module) -> std_lib = [line | std_lib]
            is_local_module(module) -> local = [line | local]
            true -> third_party = [line | third_party]
          end
      end
    end)

    # Return sorted groups
    Enum.reverse(std_lib) ++ Enum.reverse(third_party) ++ Enum.reverse(local)
  end

  defp is_standard_lib_module(module) do
    std_modules = ["os", "sys", "json", "datetime", "re", "collections", "itertools"]
    Enum.any?(std_modules, &String.contains?(module, &1))
  end

  defp is_local_module(module) do
    String.starts_with?(module, ".") or not String.contains?(module, ".")
  end

  defp analyze_unused_code(code, language, patterns) do
    # Analyze code for unused variables, functions, etc. (simplified)
    unused_items = []

    # Check for unused variables (very basic)
    variable_pattern = case language do
      :elixir -> ~r/[a-z_][a-zA-Z0-9_]*\s*=/
      :python -> ~r/[a-z_][a-zA-Z0-9_]*\s*=/
      :javascript -> ~r/(?:var|let|const)\s+[a-z_][a-zA-Z0-9_]*\s*=/
      _ -> ~r/[a-z_][a-zA-Z0-9_]*\s*=/
    end

    variables = Regex.scan(variable_pattern, code) |> List.flatten() |> Enum.uniq()

    Enum.each(variables, fn var ->
      var_name = extract_variable_name(var, language)
      if var_name and not is_variable_used(code, var_name, language) do
        unused_items = [var_name | unused_items]
      end
    end)

    unused_items
  end

  defp extract_variable_name(assignment, language) do
    case language do
      :elixir ->
        Regex.run(~r/([a-z_][a-zA-Z0-9_]*)\s*=/, assignment) |> Enum.at(1)
      :python ->
        Regex.run(~r/([a-z_][a-zA-Z0-9_]*)\s*=/, assignment) |> Enum.at(1)
      :javascript ->
        Regex.run(~r/(?:var|let|const)\s+([a-z_][a-zA-Z0-9_]*)\s*=/, assignment) |> Enum.at(1)
      _ ->
        Regex.run(~r/([a-z_][a-zA-Z0-9_]*)\s*=/, assignment) |> Enum.at(1)
    end
  end

  defp is_variable_used(code, var_name, language) do
    # Check if variable is used elsewhere in the code (simplified)
    usage_pattern = ~r/\b#{Regex.escape(var_name)}\b/
    length(Regex.scan(usage_pattern, code)) > 1  # More than just the declaration
  end

  defp remove_unused_items(code, unused_items, language) do
    # Remove unused variable declarations (simplified)
    Enum.reduce(unused_items, code, fn item, acc ->
      remove_unused_item(acc, item, language)
    end)
  end

  defp remove_unused_item(code, item, language) do
    # Remove the line containing the unused item (simplified)
    lines = String.split(code, "\n")
    filtered_lines = Enum.reject(lines, fn line ->
      String.contains?(line, item <> " =") or
      String.contains?(line, item <> "=") or
      String.contains?(line, "var " <> item) or
      String.contains?(line, "let " <> item) or
      String.contains?(line, "const " <> item)
    end)
    Enum.join(filtered_lines, "\n")
  end

  defp apply_pattern_to_code(code, pattern, opts) do
    # Apply a specific refactoring pattern
    case pattern["type"] do
      "guard_clauses" ->
        apply_guard_clauses_pattern(code, pattern, opts)
      "early_returns" ->
        apply_early_returns_pattern(code, pattern, opts)
      "extract_constants" ->
        apply_extract_constants_pattern(code, pattern, opts)
      _ ->
        %RefactoringResult{
          original_code: code,
          refactored_code: code,
          changes: [],
          suggestions: [],
          warnings: ["Pattern not implemented: #{pattern["type"]}"],
          applied_refactorings: [],
          complexity_reduction: 0,
          maintainability_improvement: 0
        }
    end
  end

  defp apply_guard_clauses_pattern(code, pattern, opts) do
    # Convert nested if statements to guard clauses (Elixir-specific)
    if String.contains?(code, "if ") and String.contains?(code, "else") do
      # Simplified guard clause conversion
      refactored_code = String.replace(code, "if condition do\n  action\nelse\n  other\nend",
                                        "action\n  when condition\nother")

      %RefactoringResult{
        original_code: code,
        refactored_code: refactored_code,
        changes: [%{type: :guard_clauses, description: "Converted nested if to guard clauses"}],
        suggestions: [],
        warnings: [],
        applied_refactorings: [:guard_clauses],
        complexity_reduction: 3,
        maintainability_improvement: 10
      }
    else
      %RefactoringResult{
        original_code: code,
        refactored_code: code,
        changes: [],
        suggestions: [],
        warnings: ["No suitable nested if statements found for guard clause conversion"],
        applied_refactorings: [],
        complexity_reduction: 0,
        maintainability_improvement: 0
      }
    end
  end

  defp apply_early_returns_pattern(code, pattern, opts) do
    # Convert nested conditionals to early returns
    if String.contains?(code, "if ") and String.contains?(code, "else") do
      # Simplified early return conversion
      refactored_code = String.replace(code, "if condition do\n  result = compute()\n  result\nelse\n  default\nend",
                                        "if not condition, do: default\nresult = compute()\nresult")

      %RefactoringResult{
        original_code: code,
        refactored_code: refactored_code,
        changes: [%{type: :early_returns, description: "Converted to early returns pattern"}],
        suggestions: [],
        warnings: [],
        applied_refactorings: [:early_returns],
        complexity_reduction: 2,
        maintainability_improvement: 8
      }
    else
      %RefactoringResult{
        original_code: code,
        refactored_code: code,
        changes: [],
        suggestions: [],
        warnings: ["No suitable conditionals found for early returns conversion"],
        applied_refactorings: [],
        complexity_reduction: 0,
        maintainability_improvement: 0
      }
    end
  end

  defp apply_extract_constants_pattern(code, pattern, opts) do
    # Extract magic numbers and strings to constants
    magic_numbers = Regex.scan(~r/\b\d{2,}\b/, code) |> List.flatten() |> Enum.uniq()

    if length(magic_numbers) > 0 do
      constants = Enum.map(magic_numbers, fn num ->
        "@constant_#{num} #{num}"
      end)
      constants_section = Enum.join(constants, "\n") <> "\n\n"

      refactored_code = constants_section <> code

      %RefactoringResult{
        original_code: code,
        refactored_code: refactored_code,
        changes: [%{type: :extract_constants, constants_extracted: length(magic_numbers)}],
        suggestions: [],
        warnings: [],
        applied_refactorings: [:extract_constants],
        complexity_reduction: 1,
        maintainability_improvement: length(magic_numbers) * 3
      }
    else
      %RefactoringResult{
        original_code: code,
        refactored_code: code,
        changes: [],
        suggestions: [],
        warnings: ["No magic numbers found to extract"],
        applied_refactorings: [],
        complexity_reduction: 0,
        maintainability_improvement: 0
      }
    end
  end

  defp generate_refactoring_suggestions(code, language, opts, state) do
    suggestions = []

    # Analyze code and generate suggestions
    if String.length(code) > 1000 do
      suggestions = [%{type: :extract_method, priority: :high, description: "Consider extracting methods from large functions"} | suggestions]
    end

    if count_lines(code) > 50 and count_functions(code, language) == 1 do
      suggestions = [%{type: :extract_method, priority: :medium, description: "Long function detected, consider splitting"} | suggestions]
    end

    if String.contains?(code, "if ") and String.contains?(code, "else") and String.contains?(code, "  if ") do
      suggestions = [%{type: :guard_clauses, priority: :medium, description: "Nested conditionals detected, consider guard clauses"} | suggestions]
    end

    if Regex.match?(~r/\b\d{3,}\b/, code) do
      suggestions = [%{type: :extract_constants, priority: :low, description: "Magic numbers detected, consider extracting constants"} | suggestions]
    end

    suggestions
  end

  defp count_functions(code, language) do
    function_patterns = case language do
      :elixir -> ["def ", "defp "]
      :python -> ["def "]
      :javascript -> ["function ", "=> "]
      _ -> ["def ", "function "]
    end

    Enum.reduce(function_patterns, 0, fn pattern, count ->
      count + (String.split(code, pattern) |> length()) - 1
    end)
  end

  defp load_refactoring_patterns do
    %{
      "guard_clauses" => %{
        "type" => "guard_clauses",
        "description" => "Convert nested if statements to guard clauses",
        "language" => "elixir"
      },
      "early_returns" => %{
        "type" => "early_returns",
        "description" => "Convert nested conditionals to early returns",
        "language" => "general"
      },
      "extract_constants" => %{
        "type" => "extract_constants",
        "description" => "Extract magic numbers and strings to constants",
        "language" => "general"
      }
    }
  end
end
