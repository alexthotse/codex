defmodule QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration do
  @moduledoc """
  Intelligent Code Generation Engine for OpenSWE framework.

  Provides context-aware code generation capabilities including:
  - Function and class generation
  - Test case generation
  - Documentation generation
  - Boilerplate code generation
  - API endpoint generation
  """

  use GenServer
  require Logger

  defmodule GenerationResult do
    @moduledoc "Structure for code generation results"
    defstruct [
      :generated_code,
      :language,
      :type,
      :context,
      :quality_score,
      :suggestions,
      :warnings,
      :metadata,
      :generated_at
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate code based on natural language description.
  """
  def generate(prompt, context \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:generate, prompt, context, opts}, :infinity)
  end

  @doc """
  Generate a function based on specification.
  """
  def generate_function(spec, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_function, spec, language, opts})
  end

  @doc """
  Generate a class/struct based on specification.
  """
  def generate_class(spec, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_class, spec, language, opts})
  end

  @doc """
  Generate test cases for given code.
  """
  def generate_tests(code, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_tests, code, language, opts})
  end

  @doc """
  Generate documentation for code.
  """
  def generate_documentation(code, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_documentation, code, language, opts})
  end

  @doc """
  Generate API endpoints based on specification.
  """
  def generate_api_endpoints(spec, framework \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_api_endpoints, spec, framework, opts})
  end

  @doc """
  Generate boilerplate code for common patterns.
  """
  def generate_boilerplate(pattern, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_boilerplate, pattern, language, opts})
  end

  @doc """
  Get available generation templates.
  """
  def get_templates(language \\ :all) do
    GenServer.call(__MODULE__, {:get_templates, language})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting Intelligent Code Generation Engine")

    # Load generation templates and patterns
    templates = load_generation_templates()

    {:ok, %{templates: templates, ai_enabled: Keyword.get(opts, :ai_enabled, true)}}
  end

  @impl true
  def handle_call({:generate, prompt, context, opts}, _from, state) do
    result = perform_generation(prompt, context, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:generate_function, spec, language, opts}, _from, state) do
    result = generate_function_code(spec, language, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:generate_class, spec, language, opts}, _from, state) do
    result = generate_class_code(spec, language, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:generate_tests, code, language, opts}, _from, state) do
    result = generate_test_cases(code, language, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:generate_documentation, code, language, opts}, _from, state) do
    result = generate_code_documentation(code, language, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:generate_api_endpoints, spec, framework, opts}, _from, state) do
    result = generate_api_endpoint_code(spec, framework, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:generate_boilerplate, pattern, language, opts}, _from, state) do
    result = generate_boilerplate_code(pattern, language, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_templates, language}, _from, state) do
    templates = get_available_templates(language, state)
    {:reply, {:ok, templates}, state}
  end

  # Generation Functions

  defp perform_generation(prompt, context, opts, state) do
    Logger.info("Generating code from prompt: #{String.slice(prompt, 0, 50)}...")

    # Detect language from context or prompt
    language = detect_language_from_prompt(prompt, context, opts)

    # Use AI/ML system for intelligent generation
    if state.ai_enabled do
      generate_with_ai(prompt, context, language, opts)
    else
      generate_with_templates(prompt, context, language, opts, state)
    end
  end

  defp generate_function_code(spec, language, opts, state) do
    Logger.info("Generating function: #{spec.name || "unnamed"}")

    detected_language = detect_language(spec, language)

    # Generate function based on specification
    case detected_language do
      :elixir -> generate_elixir_function(spec, opts)
      :python -> generate_python_function(spec, opts)
      :javascript -> generate_javascript_function(spec, opts)
      :rust -> generate_rust_function(spec, opts)
      :go -> generate_go_function(spec, opts)
      _ -> generate_generic_function(spec, opts)
    end
  end

  defp generate_class_code(spec, language, opts, state) do
    Logger.info("Generating class: #{spec.name || "unnamed"}")

    detected_language = detect_language(spec, language)

    case detected_language do
      :elixir -> generate_elixir_module(spec, opts)
      :python -> generate_python_class(spec, opts)
      :javascript -> generate_javascript_class(spec, opts)
      :rust -> generate_rust_struct(spec, opts)
      :go -> generate_go_struct(spec, opts)
      _ -> generate_generic_class(spec, opts)
    end
  end

  defp generate_test_cases(code, language, opts, state) do
    Logger.info("Generating test cases for code")

    detected_language = detect_language_from_code(code, language)

    case detected_language do
      :elixir -> generate_elixir_tests(code, opts)
      :python -> generate_python_tests(code, opts)
      :javascript -> generate_javascript_tests(code, opts)
      :rust -> generate_rust_tests(code, opts)
      _ -> generate_generic_tests(code, opts)
    end
  end

  defp generate_code_documentation(code, language, opts, state) do
    Logger.info("Generating documentation for code")

    detected_language = detect_language_from_code(code, language)

    case detected_language do
      :elixir -> generate_elixir_docs(code, opts)
      :python -> generate_python_docs(code, opts)
      :javascript -> generate_javascript_docs(code, opts)
      :rust -> generate_rust_docs(code, opts)
      _ -> generate_generic_docs(code, opts)
    end
  end

  defp generate_api_endpoint_code(spec, framework, opts, state) do
    Logger.info("Generating API endpoints")

    detected_framework = detect_framework(spec, framework)

    case detected_framework do
      :phoenix -> generate_phoenix_endpoints(spec, opts)
      :express -> generate_express_endpoints(spec, opts)
      :fastapi -> generate_fastapi_endpoints(spec, opts)
      :axum -> generate_axum_endpoints(spec, opts)
      _ -> generate_generic_api_endpoints(spec, opts)
    end
  end

  defp generate_boilerplate_code(pattern, language, opts, state) do
    Logger.info("Generating boilerplate code for pattern: #{pattern}")

    template = get_boilerplate_template(pattern, language, state)

    if template do
      fill_template(template, opts)
    else
      %GenerationResult{
        generated_code: "",
        language: language,
        type: :boilerplate,
        context: %{pattern: pattern},
        quality_score: 0,
        suggestions: [],
        warnings: ["No template found for pattern: #{pattern}"],
        metadata: %{},
        generated_at: DateTime.utc_now()
      }
    end
  end

  # Language-specific generation functions

  defp generate_elixir_function(spec, opts) do
    name = spec.name || "generated_function"
    params = spec.parameters || []
    return_type = spec.return_type || "any"
    body = spec.body || "# TODO: Implement function logic"

    param_string = Enum.map_join(params, ", ", fn param ->
      "#{param.name} :: #{param.type || "any"}"
    end)

    code = """
    @doc \"\"\"
    #{spec.description || "Generated function"}
    \"\"\"
    @spec #{name}(#{param_string}) :: #{return_type}
    def #{name}(#{Enum.map_join(params, ", ", & &1.name)}) do
      #{body}
    end
    """

    %GenerationResult{
      generated_code: code,
      language: :elixir,
      type: :function,
      context: spec,
      quality_score: 85,
      suggestions: ["Add proper error handling", "Consider adding guards"],
      warnings: [],
      metadata: %{params_count: length(params)},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_python_function(spec, opts) do
    name = spec.name || "generated_function"
    params = spec.parameters || []
    return_type = spec.return_type || "Any"
    body = spec.body || "    # TODO: Implement function logic\n    pass"

    param_string = Enum.map_join(params, ", ", fn param ->
      "#{param.name}: #{param.type || "Any"}"
    end)

    code = """
    def #{name}(#{param_string}) -> #{return_type}:
    \"\"\"#{spec.description || "Generated function"}\"\"\"
    #{body}
    """

    %GenerationResult{
      generated_code: code,
      language: :python,
      type: :function,
      context: spec,
      quality_score: 80,
      suggestions: ["Add type hints for all parameters", "Consider adding docstring"],
      warnings: [],
      metadata: %{params_count: length(params)},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_javascript_function(spec, opts) do
    name = spec.name || "generatedFunction"
    params = spec.parameters || []
    body = spec.body || "  // TODO: Implement function logic"

    param_string = Enum.map_join(params, ", ", & &1.name)

    code = """
    /**
     * #{spec.description || "Generated function"}
     */
    function #{name}(#{param_string}) {
    #{body}
    }
    """

    %GenerationResult{
      generated_code: code,
      language: :javascript,
      type: :function,
      context: spec,
      quality_score: 75,
      suggestions: ["Consider using arrow function syntax", "Add JSDoc comments"],
      warnings: [],
      metadata: %{params_count: length(params)},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_rust_function(spec, opts) do
    name = spec.name || "generated_function"
    params = spec.parameters || []
    return_type = spec.return_type || "()"
    body = spec.body || "    // TODO: Implement function logic\n    todo!()"

    param_string = Enum.map_join(params, ", ", fn param ->
      "#{param.name}: #{param.type || "String"}"
    end)

    code = """
    /// #{spec.description || "Generated function"}
    fn #{name}(#{param_string}) -> #{return_type} {
    #{body}
    }
    """

    %GenerationResult{
      generated_code: code,
      language: :rust,
      type: :function,
      context: spec,
      quality_score: 90,
      suggestions: ["Add proper error handling with Result", "Consider using references for large parameters"],
      warnings: [],
      metadata: %{params_count: length(params)},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_go_function(spec, opts) do
    name = spec.name || "GeneratedFunction"
    params = spec.parameters || []
    return_type = spec.return_type || "interface{}"
    body = spec.body || "\t// TODO: Implement function logic"

    param_string = Enum.map_join(params, ", ", fn param ->
      "#{param.name} #{param.type || "interface{}"}"
    end)

    code = """
    // #{spec.description || "Generated function"}
    func #{name}(#{param_string}) #{return_type} {
    #{body}
    }
    """

    %GenerationResult{
      generated_code: code,
      language: :go,
      type: :function,
      context: spec,
      quality_score: 85,
      suggestions: ["Add proper error handling", "Consider using pointers for large structs"],
      warnings: [],
      metadata: %{params_count: length(params)},
      generated_at: DateTime.utc_now()
    }
  end

  # Class/Module generation

  defp generate_elixir_module(spec, opts) do
    name = spec.name || "GeneratedModule"
    functions = spec.functions || []

    function_code = Enum.map_join(functions, "\n\n", fn func_spec ->
      generate_elixir_function(func_spec, opts).generated_code
    end)

    code = """
    defmodule #{name} do
      @moduledoc \"\"\"
      #{spec.description || "Generated module"}
      \"\"\"

    #{function_code}
    end
    """

    %GenerationResult{
      generated_code: code,
      language: :elixir,
      type: :module,
      context: spec,
      quality_score: 85,
      suggestions: ["Add proper module documentation", "Consider using behaviours"],
      warnings: [],
      metadata: %{functions_count: length(functions)},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_python_class(spec, opts) do
    name = spec.name || "GeneratedClass"
    methods = spec.methods || []

    method_code = Enum.map_join(methods, "\n\n", fn method_spec ->
      generate_python_function(method_spec, opts).generated_code
      |> String.replace("def ", "    def ")
      |> String.replace("\n", "\n    ")
    end)

    code = """
    class #{name}:
        \"\"\"#{spec.description || "Generated class"}\"\"\"

    #{method_code}
    """

    %GenerationResult{
      generated_code: code,
      language: :python,
      type: :class,
      context: spec,
      quality_score: 80,
      suggestions: ["Add __init__ method", "Consider using dataclasses"],
      warnings: [],
      metadata: %{methods_count: length(methods)},
      generated_at: DateTime.utc_now()
    }
  end

  # Test generation

  defp generate_elixir_tests(code, opts) do
    # Parse the code to extract functions
    functions = extract_functions_from_code(code, :elixir)

    test_cases = Enum.map(functions, fn func ->
      generate_elixir_test_case(func, opts)
    end)

    test_code = Enum.join(test_cases, "\n\n")

    %GenerationResult{
      generated_code: test_code,
      language: :elixir,
      type: :tests,
      context: %{source_code: code},
      quality_score: 75,
      suggestions: ["Add more edge case tests", "Consider property-based testing"],
      warnings: [],
      metadata: %{test_count: length(test_cases)},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_elixir_test_case(func, opts) do
    func_name = func.name
    test_name = "test_#{func_name}"

    """
    test "#{test_name}" do
      # TODO: Implement test for #{func_name}
      assert true
    end
    """
  end

  # Documentation generation

  defp generate_elixir_docs(code, opts) do
    # Parse code and generate documentation
    functions = extract_functions_from_code(code, :elixir)

    docs = Enum.map_join(functions, "\n\n", fn func ->
      """
      @doc \"\"\"
      #{func.name} - TODO: Add description

      ## Parameters
      #{Enum.map_join(func.params || [], "\n", &"* `#{&1}` - TODO: Add parameter description")}

      ## Returns
      TODO: Add return value description
      \"\"\"
      """
    end)

    %GenerationResult{
      generated_code: docs,
      language: :elixir,
      type: :documentation,
      context: %{source_code: code},
      quality_score: 70,
      suggestions: ["Add detailed parameter descriptions", "Include examples"],
      warnings: [],
      metadata: %{functions_documented: length(functions)},
      generated_at: DateTime.utc_now()
    }
  end

  # API endpoint generation

  defp generate_phoenix_endpoints(spec, opts) do
    endpoints = spec.endpoints || []

    controller_code = Enum.map_join(endpoints, "\n\n", fn endpoint ->
      generate_phoenix_controller_action(endpoint)
    end)

    router_code = Enum.map_join(endpoints, "\n", fn endpoint ->
      "    #{generate_phoenix_router_entry(endpoint)}"
    end)

    code = """
    # Controller
    defmodule #{spec.controller_name || "GeneratedController"} do
      use #{spec.web_module || "MyAppWeb"}, :controller

    #{controller_code}
    end

    # Router
    scope "/api", #{spec.web_module || "MyAppWeb"} do
      pipe_through :api
    #{router_code}
    end
    """

    %GenerationResult{
      generated_code: code,
      language: :elixir,
      type: :api_endpoints,
      context: spec,
      quality_score: 85,
      suggestions: ["Add proper error handling", "Consider using OpenAPI specs"],
      warnings: [],
      metadata: %{endpoints_count: length(endpoints)},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_phoenix_controller_action(endpoint) do
    action_name = endpoint.action || "index"
    method = endpoint.method || "GET"

    """
      def #{action_name}(conn, _params) do
        # TODO: Implement #{method} #{endpoint.path || "/"} endpoint
        json(conn, %{message: "#{action_name} endpoint"})
      end
    """
  end

  defp generate_phoenix_router_entry(endpoint) do
    method = String.downcase(endpoint.method || "get")
    "#{method} \"#{endpoint.path || "/\""}", #{endpoint.controller || "GeneratedController"}, :#{endpoint.action || "index"}"
  end

  # Utility functions

  defp detect_language_from_prompt(prompt, context, opts) do
    # Detect language from prompt and context
    cond do
      String.contains?(prompt, "elixir") or context[:language] == :elixir -> :elixir
      String.contains?(prompt, "python") or context[:language] == :python -> :python
      String.contains?(prompt, "javascript") or context[:language] == :javascript -> :javascript
      String.contains?(prompt, "rust") or context[:language] == :rust -> :rust
      String.contains?(prompt, "go") or context[:language] == :go -> :go
      true -> opts[:default_language] || :elixir
    end
  end

  defp detect_language(spec, :auto) do
    # Detect language from spec
    detect_language_from_prompt("", spec, [])
  end

  defp detect_language(_spec, language), do: language

  defp detect_language_from_code(code, :auto) do
    cond do
      String.contains?(code, "defmodule") -> :elixir
      String.contains?(code, "def ") and String.contains?(code, ":") -> :python
      String.contains?(code, "function") or String.contains?(code, "const") -> :javascript
      String.contains?(code, "fn ") -> :rust
      String.contains?(code, "func ") -> :go
      true -> :unknown
    end
  end

  defp detect_language_from_code(_code, language), do: language

  defp detect_framework(spec, :auto) do
    # Detect framework from spec
    cond do
      String.contains?(inspect(spec), "phoenix") -> :phoenix
      String.contains?(inspect(spec), "express") -> :express
      String.contains?(inspect(spec), "fastapi") -> :fastapi
      String.contains?(inspect(spec), "axum") -> :axum
      true -> :generic
    end
  end

  defp detect_framework(_spec, framework), do: framework

  defp extract_functions_from_code(code, :elixir) do
    # Simple function extraction for Elixir
    Regex.scan(~r/def\s+(\w+)\s*\(/, code)
    |> Enum.map(fn [_, name] -> %{name: name, params: []} end)
  end

  defp generate_with_ai(prompt, context, language, opts) do
    # Use AI/ML system for generation
    enhanced_prompt = """
    Generate #{language} code based on this description:

    #{prompt}

    Context: #{inspect(context)}

    Please provide well-structured, documented code that follows best practices for #{language}.
    """

    case QuintessenceElixir.AI.ML.generate_text(enhanced_prompt, model: "gpt-4") do
      {:ok, response} ->
        %GenerationResult{
          generated_code: response.output,
          language: language,
          type: :ai_generated,
          context: %{prompt: prompt, ai_context: context},
          quality_score: 85,
          suggestions: ["Review generated code for correctness", "Add error handling"],
          warnings: ["AI-generated code should be reviewed"],
          metadata: %{ai_model: "gpt-4"},
          generated_at: DateTime.utc_now()
        }
      {:error, reason} ->
        Logger.error("AI generation failed: #{inspect(reason)}")
        generate_with_templates(prompt, context, language, opts, %{})
    end
  end

  defp generate_with_templates(prompt, context, language, opts, state) do
    # Fallback to template-based generation
    %GenerationResult{
      generated_code: "# TODO: Implement #{prompt}",
      language: language,
      type: :template_generated,
      context: %{prompt: prompt},
      quality_score: 50,
      suggestions: ["Implement the actual logic"],
      warnings: ["Template-based generation used"],
      metadata: %{},
      generated_at: DateTime.utc_now()
    }
  end

  defp get_boilerplate_template(pattern, language, state) do
    # Get boilerplate template
    templates = state.templates[language] || %{}

    case pattern do
      "web_server" ->
        case language do
          :elixir -> phoenix_web_server_template()
          :python -> flask_web_server_template()
          :javascript -> express_web_server_template()
          _ -> nil
        end
      "database_model" ->
        case language do
          :elixir -> ecto_model_template()
          :python -> sqlalchemy_model_template()
          _ -> nil
        end
      _ -> nil
    end
  end

  defp fill_template(template, opts) do
    # Fill template with provided options
    Enum.reduce(opts, template, fn {key, value}, acc ->
      placeholder = "{{#{key}}}"
      String.replace(acc, placeholder, to_string(value))
    end)
  end

  defp get_available_templates(language, state) do
    case language do
      :all -> state.templates
      lang -> state.templates[lang] || %{}
    end
  end

  # Template definitions

  defp phoenix_web_server_template do
    """
    defmodule {{module_name}} do
      use Phoenix.Controller

      def index(conn, _params) do
        json(conn, %{message: "Hello from {{module_name}}"})
      end
    end
    """
  end

  defp flask_web_server_template do
    """
    from flask import Flask

    app = Flask(__name__)

    @app.route('/')
    def hello():
        return {'message': 'Hello from Flask'}

    if __name__ == '__main__':
        app.run(debug=True)
    """
  end

  defp express_web_server_template do
    """
    const express = require('express');
    const app = express();

    app.use(express.json());

    app.get('/', (req, res) => {
      res.json({ message: 'Hello from Express' });
    });

    const PORT = process.env.PORT || 3000;
    app.listen(PORT, () => {
      console.log(`Server running on port ${PORT}`);
    });
    """
  end

  defp ecto_model_template do
    """
    defmodule {{module_name}} do
      use Ecto.Schema
      import Ecto.Changeset

      schema "{{table_name}}" do
        field :name, :string
        field :description, :string

        timestamps()
      end

      @doc false
      def changeset({{singular_name}}, attrs) do
        {{singular_name}}
        |> cast(attrs, [:name, :description])
        |> validate_required([:name])
      end
    end
    """
  end

  defp sqlalchemy_model_template do
    """
    from sqlalchemy import Column, Integer, String, create_engine
    from sqlalchemy.ext.declarative import declarative_base

    Base = declarative_base()

    class {{class_name}}(Base):
        __tablename__ = '{{table_name}}'

        id = Column(Integer, primary_key=True)
        name = Column(String)
        description = Column(String)
    """
  end

  # Load templates (simplified)
  defp load_generation_templates do
    %{
      elixir: %{
        function: "def {{name}}({{params}}) do\n  {{body}}\nend",
        module: "defmodule {{name}} do\n  {{content}}\nend",
        test: "test \"{{description}}\" do\n  {{assertions}}\nend"
      },
      python: %{
        function: "def {{name}}({{params}}):\n    {{{body}}}",
        class: "class {{name}}:\n    {{{content}}}",
        test: "def test_{{name}}(self):\n        {{{assertions}}}"
      },
      javascript: %{
        function: "function {{name}}({{params}}) {\n  {{body}}\n}",
        class: "class {{name}} {\n  {{content}}\n}",
        test: "test('{{description}}', () => {\n  {{assertions}}\n});"
      }
    }
  end

  # Generic fallbacks

  defp generate_generic_function(spec, opts) do
    %GenerationResult{
      generated_code: "# TODO: Implement #{spec.name || "function"}",
      language: :unknown,
      type: :function,
      context: spec,
      quality_score: 30,
      suggestions: ["Specify a supported language"],
      warnings: ["Generic template used"],
      metadata: %{},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_generic_class(spec, opts) do
    %GenerationResult{
      generated_code: "# TODO: Implement #{spec.name || "class"}",
      language: :unknown,
      type: :class,
      context: spec,
      quality_score: 30,
      suggestions: ["Specify a supported language"],
      warnings: ["Generic template used"],
      metadata: %{},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_generic_tests(code, opts) do
    %GenerationResult{
      generated_code: "# TODO: Generate tests",
      language: :unknown,
      type: :tests,
      context: %{source_code: code},
      quality_score: 30,
      suggestions: ["Specify a supported language"],
      warnings: ["Generic template used"],
      metadata: %{},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_generic_docs(code, opts) do
    %GenerationResult{
      generated_code: "# TODO: Generate documentation",
      language: :unknown,
      type: :documentation,
      context: %{source_code: code},
      quality_score: 30,
      suggestions: ["Specify a supported language"],
      warnings: ["Generic template used"],
      metadata: %{},
      generated_at: DateTime.utc_now()
    }
  end

  defp generate_generic_api_endpoints(spec, opts) do
    %GenerationResult{
      generated_code: "# TODO: Generate API endpoints",
      language: :unknown,
      type: :api_endpoints,
      context: spec,
      quality_score: 30,
      suggestions: ["Specify a supported framework"],
      warnings: ["Generic template used"],
      metadata: %{},
      generated_at: DateTime.utc_now()
    }
  end
end
