defmodule QuintessenceElixir.AI.ML.OpenSWE.ProjectUnderstanding do
  @moduledoc """
  Project Understanding Engine for OpenSWE framework.

  Provides comprehensive project analysis capabilities including:
  - Repository structure analysis
  - Dependency mapping and management
  - Codebase documentation generation
  - Context-aware code suggestions
  - Project health assessment
  """

  use GenServer
  require Logger

  defmodule ProjectAnalysis do
    @moduledoc "Structure for project analysis results"
    defstruct [
      :project_path,
      :language,
      :structure,
      :dependencies,
      :entry_points,
      :test_coverage,
      :documentation_coverage,
      :code_quality_score,
      :maintainability_index,
      :complexity_analysis,
      :recommendations,
      :analyzed_at
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyze project structure and dependencies.
  """
  def analyze_project(project_path, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze_project, project_path, opts}, :infinity)
  end

  @doc """
  Generate project documentation.
  """
  def generate_documentation(project_path, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_documentation, project_path, opts}, :infinity)
  end

  @doc """
  Map project dependencies.
  """
  def map_dependencies(project_path, opts \\ []) do
    GenServer.call(__MODULE__, {:map_dependencies, project_path, opts})
  end

  @doc """
  Analyze project structure.
  """
  def analyze_structure(project_path, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze_structure, project_path, opts})
  end

  @doc """
  Get context-aware suggestions for the project.
  """
  def get_context_suggestions(project_path, current_file \\ nil, opts \\ []) do
    GenServer.call(__MODULE__, {:get_context_suggestions, project_path, current_file, opts})
  end

  @doc """
  Assess overall project health.
  """
  def assess_project_health(project_path, opts \\ []) do
    GenServer.call(__MODULE__, {:assess_project_health, project_path, opts})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting Project Understanding Engine")

    # Initialize analysis cache
    :ets.new(:project_analysis_cache, [:named_table, :set, :protected])

    {:ok, %{cache_enabled: Keyword.get(opts, :cache_enabled, true)}}
  end

  @impl true
  def handle_call({:analyze_project, project_path, opts}, _from, state) do
    cache_key = generate_cache_key(project_path, :full_analysis)

    # Check cache first
    if state.cache_enabled do
      case :ets.lookup(:project_analysis_cache, cache_key) do
        [{^cache_key, cached_result}] ->
          Logger.info("Returning cached project analysis")
          {:reply, {:ok, cached_result}, state}
        [] ->
          perform_full_project_analysis(project_path, opts, state)
      end
    else
      perform_full_project_analysis(project_path, opts, state)
    end
  end

  @impl true
  def handle_call({:generate_documentation, project_path, opts}, _from, state) do
    result = generate_project_documentation(project_path, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:map_dependencies, project_path, opts}, _from, state) do
    result = analyze_project_dependencies(project_path, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:analyze_structure, project_path, opts}, _from, state) do
    result = analyze_project_structure(project_path, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_context_suggestions, project_path, current_file, opts}, _from, state) do
    result = generate_context_suggestions(project_path, current_file, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:assess_project_health, project_path, opts}, _from, state) do
    result = perform_health_assessment(project_path, opts, state)
    {:reply, {:ok, result}, state}
  end

  # Analysis Functions

  defp perform_full_project_analysis(project_path, opts, state) do
    Logger.info("Performing full project analysis for: #{project_path}")

    # Analyze project structure
    structure = analyze_project_structure(project_path, opts, state)

    # Analyze dependencies
    dependencies = analyze_project_dependencies(project_path, opts, state)

    # Detect primary language
    language = detect_project_language(project_path, structure)

    # Find entry points
    entry_points = find_entry_points(project_path, language, structure)

    # Analyze test coverage
    test_coverage = analyze_test_coverage(project_path, language, structure)

    # Analyze documentation
    documentation_coverage = analyze_documentation_coverage(project_path, structure)

    # Calculate quality metrics
    code_quality_score = calculate_code_quality_score(structure, dependencies, test_coverage)

    # Calculate maintainability
    maintainability_index = calculate_maintainability_index(structure, documentation_coverage)

    # Perform complexity analysis
    complexity_analysis = analyze_project_complexity(project_path, structure)

    # Generate recommendations
    recommendations = generate_project_recommendations(structure, dependencies, test_coverage, documentation_coverage)

    result = %ProjectAnalysis{
      project_path: project_path,
      language: language,
      structure: structure,
      dependencies: dependencies,
      entry_points: entry_points,
      test_coverage: test_coverage,
      documentation_coverage: documentation_coverage,
      code_quality_score: code_quality_score,
      maintainability_index: maintainability_index,
      complexity_analysis: complexity_analysis,
      recommendations: recommendations,
      analyzed_at: DateTime.utc_now()
    }

    # Cache the result
    if state.cache_enabled do
      cache_key = generate_cache_key(project_path, :full_analysis)
      :ets.insert(:project_analysis_cache, {cache_key, result})
    end

    {:reply, {:ok, result}, state}
  end

  defp analyze_project_structure(project_path, opts, state) do
    # Analyze directory structure
    case File.ls(project_path) do
      {:ok, files} ->
        structure = %{
          directories: Enum.filter(files, &File.dir?(Path.join(project_path, &1))),
          files: Enum.filter(files, &File.regular?(Path.join(project_path, &1))),
          file_types: categorize_files_by_type(files),
          size: calculate_project_size(project_path),
          file_count: length(files)
        }

        # Analyze subdirectories recursively (simplified)
        deep_structure = analyze_deep_structure(project_path, structure.directories, opts[:max_depth] || 3)

        Map.put(structure, :deep_structure, deep_structure)
      {:error, reason} ->
        Logger.error("Failed to analyze project structure: #{inspect(reason)}")
        %{error: reason}
    end
  end

  defp analyze_project_dependencies(project_path, opts, state) do
    # Detect dependency files and analyze them
    dependency_files = find_dependency_files(project_path)

    dependencies = Enum.reduce(dependency_files, %{}, fn file, acc ->
      analyze_dependency_file(project_path, file, acc)
    end)

    # Analyze actual usage vs declared dependencies
    usage_analysis = analyze_dependency_usage(project_path, dependencies)

    %{
      declared: dependencies,
      used: usage_analysis.used,
      unused: usage_analysis.unused,
      missing: usage_analysis.missing,
      circular: detect_circular_dependencies(dependencies)
    }
  end

  defp detect_project_language(project_path, structure) do
    # Analyze file extensions to determine primary language
    file_types = structure[:file_types] || %{}

    language_scores = %{
      elixir: (file_types[".ex"] || 0) + (file_types[".exs"] || 0),
      python: (file_types[".py"] || 0),
      javascript: (file_types[".js"] || 0) + (file_types[".ts"] || 0),
      rust: (file_types[".rs"] || 0),
      go: (file_types[".go"] || 0),
      java: (file_types[".java"] || 0)
    }

    {language, _score} = Enum.max_by(language_scores, fn {_lang, score} -> score end, fn -> {:unknown, 0} end)
    language
  end

  defp find_entry_points(project_path, language, structure) do
    # Find main entry points based on language conventions
    case language do
      :elixir ->
        find_elixir_entry_points(project_path, structure)
      :python ->
        find_python_entry_points(project_path, structure)
      :javascript ->
        find_javascript_entry_points(project_path, structure)
      :rust ->
        find_rust_entry_points(project_path, structure)
      _ ->
        []
    end
  end

  defp find_elixir_entry_points(project_path, structure) do
    # Look for application.ex, mix.exs, lib/app.ex
    files = structure[:files] || []
    directories = structure[:directories] || []

    entry_points = []

    if "mix.exs" in files do
      entry_points = ["mix.exs" | entry_points]
    end

    if "lib" in directories do
      lib_path = Path.join(project_path, "lib")
      case File.ls(lib_path) do
        {:ok, lib_files} ->
          app_file = Enum.find(lib_files, &String.ends_with?(&1, ".ex"))
          if app_file do
            entry_points = [Path.join("lib", app_file) | entry_points]
          end
        _ -> :ok
      end
    end

    entry_points
  end

  defp find_python_entry_points(project_path, structure) do
    files = structure[:files] || []

    entry_points = []

    # Look for main.py, __main__.py, setup.py
    main_files = ["main.py", "__main__.py", "setup.py"]
    Enum.each(main_files, fn file ->
      if file in files do
        entry_points = [file | entry_points]
      end
    end)

    entry_points
  end

  defp find_javascript_entry_points(project_path, structure) do
    files = structure[:files] || []

    entry_points = []

    # Look for package.json, main files
    if "package.json" in files do
      entry_points = ["package.json" | entry_points]
    end

    main_files = ["index.js", "main.js", "app.js"]
    Enum.each(main_files, fn file ->
      if file in files do
        entry_points = [file | entry_points]
      end
    end)

    entry_points
  end

  defp find_rust_entry_points(project_path, structure) do
    files = structure[:files] || []
    directories = structure[:directories] || []

    entry_points = []

    if "Cargo.toml" in files do
      entry_points = ["Cargo.toml" | entry_points]
    end

    if "src" in directories do
      src_path = Path.join(project_path, "src")
      case File.ls(src_path) do
        {:ok, src_files} ->
          if "main.rs" in src_files do
            entry_points = [Path.join("src", "main.rs") | entry_points]
          end
          if "lib.rs" in src_files do
            entry_points = [Path.join("src", "lib.rs") | entry_points]
          end
        _ -> :ok
      end
    end

    entry_points
  end

  defp analyze_test_coverage(project_path, language, structure) do
    # Analyze test files and estimate coverage
    test_files = find_test_files(project_path, language, structure)
    source_files = find_source_files(project_path, language, structure)

    %{
      test_files_count: length(test_files),
      source_files_count: length(source_files),
      estimated_coverage: calculate_estimated_coverage(test_files, source_files),
      test_types: categorize_tests(test_files, language),
      test_frameworks: detect_test_frameworks(project_path, language)
    }
  end

  defp analyze_documentation_coverage(project_path, structure) do
    # Analyze documentation files and inline documentation
    doc_files = find_documentation_files(project_path, structure)

    %{
      readme_present: File.exists?(Path.join(project_path, "README.md")),
      documentation_files: doc_files,
      api_docs_present: has_api_documentation(project_path),
      inline_docs_coverage: estimate_inline_docs_coverage(project_path, structure)
    }
  end

  # Helper Functions

  defp categorize_files_by_type(files) do
    Enum.reduce(files, %{}, fn file, acc ->
      ext = Path.extname(file)
      Map.update(acc, ext, 1, &(&1 + 1))
    end)
  end

  defp calculate_project_size(project_path) do
    # Calculate total size of project files (simplified)
    case File.ls(project_path) do
      {:ok, files} ->
        Enum.reduce(files, 0, fn file, size ->
          file_path = Path.join(project_path, file)
          case File.stat(file_path) do
            {:ok, stat} -> size + stat.size
            _ -> size
          end
        end)
      _ -> 0
    end
  end

  defp analyze_deep_structure(project_path, directories, max_depth) do
    # Recursively analyze directory structure up to max_depth
    Enum.reduce(directories, %{}, fn dir, acc ->
      dir_path = Path.join(project_path, dir)
      case analyze_directory_structure(dir_path, 1, max_depth) do
        {:ok, structure} -> Map.put(acc, dir, structure)
        _ -> acc
      end
    end)
  end

  defp analyze_directory_structure(dir_path, current_depth, max_depth) do
    if current_depth > max_depth do
      {:ok, %{type: :truncated}}
    else
      case File.ls(dir_path) do
        {:ok, files} ->
          subdirs = Enum.filter(files, &File.dir?(Path.join(dir_path, &1)))
          files_only = Enum.filter(files, &File.regular?(Path.join(dir_path, &1)))

          sub_structure = Enum.reduce(subdirs, %{}, fn subdir, acc ->
            sub_path = Path.join(dir_path, subdir)
            case analyze_directory_structure(sub_path, current_depth + 1, max_depth) do
              {:ok, structure} -> Map.put(acc, subdir, structure)
              _ -> acc
            end
          end)

          {:ok, %{
            files: files_only,
            directories: subdirs,
            sub_structure: sub_structure,
            file_count: length(files_only),
            dir_count: length(subdirs)
          }}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  defp find_dependency_files(project_path) do
    # Find common dependency files
    possible_files = [
      "mix.exs", "mix.lock",
      "requirements.txt", "setup.py", "Pipfile", "pyproject.toml",
      "package.json", "yarn.lock", "package-lock.json",
      "Cargo.toml", "Cargo.lock",
      "go.mod", "go.sum",
      "pom.xml", "build.gradle"
    ]

    Enum.filter(possible_files, fn file ->
      File.exists?(Path.join(project_path, file))
    end)
  end

  defp analyze_dependency_file(project_path, file, acc) do
    file_path = Path.join(project_path, file)

    case File.read(file_path) do
      {:ok, content} ->
        case Path.extname(file) do
          ".exs" -> analyze_mix_file(content, acc)
          ".json" -> analyze_package_json(content, acc)
          ".toml" -> analyze_cargo_toml(content, acc)
          ".txt" -> analyze_requirements_txt(content, acc)
          _ -> acc
        end
      _ -> acc
    end
  end

  defp analyze_mix_file(content, acc) do
    # Parse Elixir mix.exs for dependencies
    deps_section = Regex.run(~r/deps\s+do\s*\[([^\]]*)\]/s, content)
    if deps_section do
      deps_string = Enum.at(deps_section, 1)
      deps = Regex.scan(~r/\{:([a-z_]+),\s*"[^"]*"/, deps_string)
      dep_names = Enum.map(deps, fn [_, name] -> name end)

      Map.put(acc, :elixir, dep_names)
    else
      acc
    end
  end

  defp analyze_package_json(content, acc) do
    # Parse JavaScript package.json for dependencies
    case Jason.decode(content) do
      {:ok, json} ->
        deps = Map.get(json, "dependencies", %{})
        dev_deps = Map.get(json, "devDependencies", %{})

        all_deps = Map.keys(deps) ++ Map.keys(dev_deps)
        Map.put(acc, :javascript, all_deps)
      _ -> acc
    end
  end

  defp analyze_cargo_toml(content, acc) do
    # Parse Rust Cargo.toml for dependencies
    deps_section = Regex.run(~r/\[dependencies\]([^\[]*)/s, content)
    if deps_section do
      deps_string = Enum.at(deps_section, 1)
      deps = Regex.scan(~r/^([a-z0-9_-]+)\s*=/m, deps_string)
      dep_names = Enum.map(deps, fn [_, name] -> name end)

      Map.put(acc, :rust, dep_names)
    else
      acc
    end
  end

  defp analyze_requirements_txt(content, acc) do
    # Parse Python requirements.txt
    deps = String.split(content, "\n")
           |> Enum.map(&String.trim/1)
           |> Enum.filter(&(&1 != "" and not String.starts_with?(&1, "#")))

    Map.put(acc, :python, deps)
  end

  defp analyze_dependency_usage(project_path, dependencies) do
    # Analyze which dependencies are actually used in the code
    # This is a simplified implementation
    source_files = find_all_source_files(project_path)

    used_deps = Enum.reduce(source_files, MapSet.new(), fn file, acc ->
      case File.read(file) do
        {:ok, content} ->
          # Check for import/require/use statements
          imports = Regex.scan(~r/(?:import|require|use)\s+["']?([^"'\s]+)/, content)
          import_names = Enum.map(imports, fn [_, name] -> name end)
          Enum.reduce(import_names, acc, &MapSet.put(&2, &1))
        _ -> acc
      end
    end)

    declared_deps = Enum.flat_map(dependencies, fn {_lang, deps} -> deps end) |> MapSet.new()

    %{
      used: MapSet.to_list(used_deps),
      unused: MapSet.difference(declared_deps, used_deps) |> MapSet.to_list(),
      missing: MapSet.difference(used_deps, declared_deps) |> MapSet.to_list()
    }
  end

  defp detect_circular_dependencies(dependencies) do
    # Simplified circular dependency detection
    # In a real implementation, this would build a dependency graph
    []
  end

  defp find_test_files(project_path, language, structure) do
    # Find test files based on language conventions
    all_files = find_all_files_recursive(project_path)

    test_patterns = case language do
      :elixir -> ~r/_test\.exs?$/
      :python -> ~r/test_.*\.py$|^.*_test\.py$/
      :javascript -> ~r/\.test\.|\.spec\.|\.test\.|__tests__/
      :rust -> ~r/_test\.rs$|tests\//
      _ -> ~r/test/
    end

    Enum.filter(all_files, &Regex.match?(test_patterns, &1))
  end

  defp find_source_files(project_path, language, structure) do
    # Find source files based on language
    all_files = find_all_files_recursive(project_path)

    source_patterns = case language do
      :elixir -> ~r/\.ex$/
      :python -> ~r/\.py$/
      :javascript -> ~r/\.js$|\.ts$/
      :rust -> ~r/\.rs$/
      :go -> ~r/\.go$/
      :java -> ~r/\.java$/
      _ -> ~r/\.(ex|py|js|ts|rs|go|java)$/
    end

    Enum.filter(all_files, &Regex.match?(source_patterns, &1))
  end

  defp find_all_files_recursive(project_path) do
    # Recursively find all files (simplified)
    case File.ls(project_path) do
      {:ok, files} ->
        Enum.flat_map(files, fn file ->
          file_path = Path.join(project_path, file)
          if File.dir?(file_path) and not String.starts_with?(file, ".") do
            find_all_files_recursive(file_path)
          else
            [file_path]
          end
        end)
      _ -> []
    end
  end

  defp find_all_source_files(project_path) do
    find_all_files_recursive(project_path)
    |> Enum.filter(&Regex.match?(~r/\.(ex|py|js|ts|rs|go|java)$/, &1))
  end

  defp calculate_estimated_coverage(test_files, source_files) do
    # Rough estimation of test coverage
    test_count = length(test_files)
    source_count = length(source_files)

    if source_count == 0 do
      0
    else
      min(100, (test_count * 20) + (if test_count > 0, do: 30, else: 0))
    end
  end

  defp categorize_tests(test_files, language) do
    # Categorize tests by type
    case language do
      :elixir -> %{unit: length(test_files), integration: 0, e2e: 0}
      :python -> %{unit: length(test_files), integration: 0, e2e: 0}
      :javascript -> %{unit: length(test_files), integration: 0, e2e: 0}
      _ -> %{unit: length(test_files), integration: 0, e2e: 0}
    end
  end

  defp detect_test_frameworks(project_path, language) do
    # Detect test frameworks used
    case language do
      :elixir -> ["ExUnit"]
      :python -> detect_python_test_frameworks(project_path)
      :javascript -> detect_js_test_frameworks(project_path)
      :rust -> ["built-in"]
      _ -> ["unknown"]
    end
  end

  defp detect_python_test_frameworks(project_path) do
    frameworks = []
    frameworks = if File.exists?(Path.join(project_path, "pytest.ini")), do: ["pytest" | frameworks], else: frameworks
    frameworks = if File.exists?(Path.join(project_path, "setup.cfg")) and File.read!(Path.join(project_path, "setup.cfg")) =~ "unittest", do: ["unittest" | frameworks], else: frameworks
    if frameworks == [], do: ["unknown"], else: frameworks
  end

  defp detect_js_test_frameworks(project_path) do
    package_path = Path.join(project_path, "package.json")
    case File.read(package_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, json} ->
            deps = Map.get(json, "devDependencies", %{})
            frameworks = []
            frameworks = if Map.has_key?(deps, "jest"), do: ["jest" | frameworks], else: frameworks
            frameworks = if Map.has_key?(deps, "mocha"), do: ["mocha" | frameworks], else: frameworks
            if frameworks == [], do: ["unknown"], else: frameworks
          _ -> ["unknown"]
        end
      _ -> ["unknown"]
    end
  end

  defp find_documentation_files(project_path, structure) do
    files = structure[:files] || []

    doc_files = Enum.filter(files, fn file ->
      String.downcase(file) =~ ~r/readme|docs?|guide|manual|changelog|license|contributing/
    end)

    # Also check for common doc directories
    directories = structure[:directories] || []
    doc_dirs = Enum.filter(directories, fn dir ->
      String.downcase(dir) =~ ~r/docs?|manual|guide/
    end)

    %{files: doc_files, directories: doc_dirs}
  end

  defp has_api_documentation(project_path) do
    # Check for API documentation files
    api_files = ["api.md", "API.md", "openapi.json", "swagger.json"]
    Enum.any?(api_files, &File.exists?(Path.join(project_path, &1)))
  end

  defp estimate_inline_docs_coverage(project_path, structure) do
    # Estimate inline documentation coverage
    source_files = find_all_source_files(project_path)

    total_files = length(source_files)
    documented_files = Enum.count(source_files, fn file ->
      case File.read(file) do
        {:ok, content} ->
          # Check for documentation comments
          Regex.match?(~r/"""|'''|///|###|@\w+/, content)
        _ -> false
      end
    end)

    if total_files == 0, do: 0, else: (documented_files / total_files) * 100
  end

  defp calculate_code_quality_score(structure, dependencies, test_coverage) do
    # Calculate overall code quality score
    base_score = 50

    # Factors
    test_factor = (test_coverage[:estimated_coverage] || 0) * 0.3
    dep_factor = if length(dependencies[:unused] || []) == 0, do: 20, else: 0
    structure_factor = if structure[:file_count] && structure[:file_count] < 100, do: 10, else: 0

    min(100, base_score + test_factor + dep_factor + structure_factor)
  end

  defp calculate_maintainability_index(structure, documentation_coverage) do
    # Calculate maintainability index
    base_index = 50

    # Factors
    doc_factor = if documentation_coverage[:readme_present], do: 20, else: 0
    doc_coverage_factor = (documentation_coverage[:inline_docs_coverage] || 0) * 0.2
    size_factor = if structure[:file_count] && structure[:file_count] < 50, do: 10, else: 0

    min(100, base_index + doc_factor + doc_coverage_factor + size_factor)
  end

  defp analyze_project_complexity(project_path, structure) do
    # Analyze overall project complexity
    %{
      file_count: structure[:file_count] || 0,
      directory_depth: calculate_max_directory_depth(project_path),
      dependency_count: calculate_total_dependencies(structure),
      language_mix: calculate_language_mix(structure)
    }
  end

  defp calculate_max_directory_depth(project_path) do
    # Calculate maximum directory depth
    calculate_directory_depth(project_path, 0)
  end

  defp calculate_directory_depth(dir_path, current_depth) do
    case File.ls(dir_path) do
      {:ok, files} ->
        subdirs = Enum.filter(files, &File.dir?(Path.join(dir_path, &1)))
        if subdirs == [] do
          current_depth
        else
          max_sub_depth = Enum.max(Enum.map(subdirs, fn subdir ->
            sub_path = Path.join(dir_path, subdir)
            calculate_directory_depth(sub_path, current_depth + 1)
          end))
          max_sub_depth
        end
      _ -> current_depth
    end
  end

  defp calculate_total_dependencies(structure) do
    # Count total dependencies across all languages
    dependencies = structure[:dependencies] || %{}
    Enum.reduce(dependencies, 0, fn {_lang, deps}, count ->
      count + length(deps)
    end)
  end

  defp calculate_language_mix(structure) do
    # Calculate language diversity
    file_types = structure[:file_types] || %{}
    language_extensions = %{
      elixir: [".ex", ".exs"],
      python: [".py"],
      javascript: [".js", ".ts"],
      rust: [".rs"],
      go: [".go"],
      java: [".java"]
    }

    languages_used = Enum.filter(language_extensions, fn {_lang, exts} ->
      Enum.any?(exts, &Map.has_key?(file_types, &1))
    end)

    length(languages_used)
  end

  defp generate_project_recommendations(structure, dependencies, test_coverage, documentation_coverage) do
    recommendations = []

    # Generate recommendations based on analysis
    if (test_coverage[:estimated_coverage] || 0) < 50 do
      recommendations = ["Increase test coverage - currently estimated at #{test_coverage[:estimated_coverage]}%" | recommendations]
    end

    if length(dependencies[:unused] || []) > 0 do
      recommendations = ["Remove #{length(dependencies[:unused])} unused dependencies" | recommendations]
    end

    if not documentation_coverage[:readme_present] do
      recommendations = ["Add a README.md file to document the project" | recommendations]
    end

    if (documentation_coverage[:inline_docs_coverage] || 0) < 30 do
      recommendations = ["Improve inline documentation coverage" | recommendations]
    end

    if structure[:file_count] && structure[:file_count] > 100 do
      recommendations = ["Consider splitting large project into smaller modules" | recommendations]
    end

    recommendations
  end

  # Documentation Generation

  defp generate_project_documentation(project_path, opts, state) do
    Logger.info("Generating project documentation for: #{project_path}")

    # Analyze project first
    {:ok, analysis} = perform_full_project_analysis(project_path, opts, state)

    # Generate different types of documentation
    %{
      readme: generate_readme(analysis),
      api_docs: generate_api_docs(analysis),
      architecture: generate_architecture_docs(analysis),
      setup_guide: generate_setup_guide(analysis),
      contribution_guide: generate_contribution_guide(analysis)
    }
  end

  defp generate_readme(analysis) do
    """
    # #{Path.basename(analysis.project_path)}

    ## Overview

    This project is written in #{analysis.language} with #{analysis.structure.file_count} files.

    ## Project Structure

    - **Language**: #{analysis.language}
    - **Files**: #{analysis.structure.file_count}
    - **Test Coverage**: #{analysis.test_coverage.estimated_coverage}%
    - **Maintainability**: #{analysis.maintainability_index}%

    ## Dependencies

    #{format_dependencies(analysis.dependencies)}

    ## Getting Started

    #{generate_setup_instructions(analysis)}

    ## Architecture

    #{summarize_architecture(analysis)}

    ## Development

    #{generate_development_info(analysis)}
    """
  end

  defp generate_api_docs(analysis) do
    # Generate API documentation based on entry points
    entry_points = analysis.entry_points

    """
    # API Documentation

    ## Entry Points

    #{Enum.map_join(entry_points, "\n", &"- `#{&1}`")}

    ## Main Components

    #{analyze_main_components(analysis)}
    """
  end

  defp generate_architecture_docs(analysis) do
    """
    # Architecture Documentation

    ## System Overview

    - **Primary Language**: #{analysis.language}
    - **Architecture Type**: #{determine_architecture_type(analysis)}
    - **Entry Points**: #{length(analysis.entry_points)}

    ## Component Structure

    #{format_structure(analysis.structure)}

    ## Dependencies

    #{format_dependency_graph(analysis.dependencies)}
    """
  end

  # Context Suggestions

  defp generate_context_suggestions(project_path, current_file, opts, state) do
    # Generate context-aware suggestions
    {:ok, analysis} = perform_full_project_analysis(project_path, opts, state)

    suggestions = []

    # File-specific suggestions
    if current_file do
      suggestions = suggestions ++ generate_file_specific_suggestions(current_file, analysis)
    end

    # Project-wide suggestions
    suggestions = suggestions ++ generate_project_wide_suggestions(analysis)

    # Language-specific suggestions
    suggestions = suggestions ++ generate_language_specific_suggestions(analysis.language, analysis)

    suggestions
  end

  # Health Assessment

  defp perform_health_assessment(project_path, opts, state) do
    {:ok, analysis} = perform_full_project_analysis(project_path, opts, state)

    %{
      overall_score: calculate_overall_health_score(analysis),
      breakdown: %{
        code_quality: analysis.code_quality_score,
        test_coverage: analysis.test_coverage.estimated_coverage,
        maintainability: analysis.maintainability_index,
        documentation: calculate_documentation_score(analysis.documentation_coverage)
      },
      issues: identify_health_issues(analysis),
      recommendations: analysis.recommendations
    }
  end

  # Utility Functions

  defp format_dependencies(dependencies) do
    declared = dependencies[:declared] || %{}

    Enum.map_join(declared, "\n", fn {lang, deps} ->
      """
      ### #{String.capitalize(to_string(lang))}
      #{Enum.map_join(deps, "\n", &"- #{&1}")}
      """
    end)
  end

  defp generate_setup_instructions(analysis) do
    case analysis.language do
      :elixir ->
        """
        1. Install Elixir and Erlang
        2. Run `mix deps.get` to install dependencies
        3. Run `mix compile` to compile the project
        4. Run `mix test` to run tests
        """
      :python ->
        """
        1. Install Python
        2. Run `pip install -r requirements.txt` to install dependencies
        3. Run `python main.py` to start the application
        """
      :javascript ->
        """
        1. Install Node.js
        2. Run `npm install` to install dependencies
        3. Run `npm start` to start the application
        """
      _ ->
        "Setup instructions depend on the project type."
    end
  end

  defp summarize_architecture(analysis) do
    "This is a #{analysis.language} project with #{analysis.structure.file_count} files organized in #{length(analysis.structure.directories)} directories."
  end

  defp generate_development_info(analysis) do
    """
    ## Testing

    Test coverage: #{analysis.test_coverage.estimated_coverage}%

    ## Code Quality

    - Quality Score: #{analysis.code_quality_score}%
    - Maintainability Index: #{analysis.maintainability_index}%

    ## Dependencies

    - Total: #{calculate_total_dependencies(analysis.structure)}
    - Unused: #{length(analysis.dependencies.unused)}
    """
  end

  defp analyze_main_components(analysis) do
    # Analyze main components from entry points and structure
    "Main components analysis would go here."
  end

  defp determine_architecture_type(analysis) do
    case analysis.language do
      :elixir -> "OTP Application"
      :python -> "Python Application"
      :javascript -> "Node.js Application"
      :rust -> "Rust Application"
      _ -> "Unknown"
    end
  end

  defp format_structure(structure) do
    "Directory structure formatting would go here."
  end

  defp format_dependency_graph(dependencies) do
    "Dependency graph visualization would go here."
  end

  defp generate_file_specific_suggestions(current_file, analysis) do
    # Generate suggestions based on current file
    []
  end

  defp generate_project_wide_suggestions(analysis) do
    analysis.recommendations
  end

  defp generate_language_specific_suggestions(language, analysis) do
    case language do
      :elixir -> ["Consider using proper OTP patterns", "Add proper supervision trees"]
      :python -> ["Add type hints", "Use virtual environments"]
      :javascript -> ["Consider using TypeScript", "Add proper error handling"]
      _ -> []
    end
  end

  defp calculate_overall_health_score(analysis) do
    # Calculate weighted health score
    quality_weight = 0.3
    test_weight = 0.25
    maintainability_weight = 0.25
    documentation_weight = 0.2

    score = (analysis.code_quality_score * quality_weight) +
            ((analysis.test_coverage.estimated_coverage || 0) * test_weight) +
            (analysis.maintainability_index * maintainability_weight) +
            (calculate_documentation_score(analysis.documentation_coverage) * documentation_weight)

    round(score)
  end

  defp calculate_documentation_score(documentation_coverage) do
    score = 0
    score = if documentation_coverage[:readme_present], do: score + 40, else: score
    score = score + ((documentation_coverage[:inline_docs_coverage] || 0) * 0.6)
    min(100, score)
  end

  defp identify_health_issues(analysis) do
    issues = []

    if analysis.code_quality_score < 50 do
      issues = ["Low code quality score" | issues]
    end

    if (analysis.test_coverage.estimated_coverage || 0) < 30 do
      issues = ["Low test coverage" | issues]
    end

    if analysis.maintainability_index < 50 do
      issues = ["Poor maintainability" | issues]
    end

    if length(analysis.dependencies.unused) > 5 do
      issues = ["Many unused dependencies" | issues]
    end

    issues
  end

  defp generate_cache_key(project_path, analysis_type) do
    # Generate a cache key based on project path and analysis type
    path_hash = :crypto.hash(:md5, project_path) |> Base.encode16()
    "#{path_hash}_#{analysis_type}"
  end
end
