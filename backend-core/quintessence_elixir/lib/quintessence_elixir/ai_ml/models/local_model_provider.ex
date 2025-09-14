defmodule QuintessenceElixir.AI.ML.Models.LocalModelProvider do
  @moduledoc """
  Unified interface for local model providers (Ollama, LM Studio, etc.)
  Provides a consistent API for interacting with different local model runners.
  """

  @type provider_type :: :ollama | :lm_studio | :gpt4all | :localai | :vllm | :jai | :text_generation_webui | :koboldai
  @type model_info :: %{
    name: String.t(),
    size: String.t(),
    modified_at: String.t(),
    digest: String.t(),
    details: map()
  }
  @type generation_options :: %{
    temperature: float(),
    top_p: float(),
    top_k: integer(),
    max_tokens: integer(),
    stream: boolean(),
    stop: [String.t()]
  }
  @type generation_response :: %{
    response: String.t(),
    done: boolean(),
    context: [integer()],
    total_duration: integer(),
    load_duration: integer(),
    prompt_eval_count: integer(),
    prompt_eval_duration: integer(),
    eval_count: integer(),
    eval_duration: integer()
  }

  @callback list_models() :: {:ok, [model_info()]} | {:error, String.t()}
  @callback pull_model(model_name :: String.t()) :: :ok | {:error, String.t()}
  @callback delete_model(model_name :: String.t()) :: :ok | {:error, String.t()}
  @callback generate(model_name :: String.t(), prompt :: String.t(), options :: generation_options()) ::
              {:ok, generation_response()} | {:error, String.t()}
  @callback generate_stream(model_name :: String.t(), prompt :: String.t(), options :: generation_options()) ::
              {:ok, Stream.t()} | {:error, String.t()}
  @callback check_status() :: {:ok, map()} | {:error, String.t()}
  @callback get_model_info(model_name :: String.t()) :: {:ok, model_info()} | {:error, String.t()}

  defmacro __using__(_opts) do
    quote do
      @behaviour QuintessenceElixir.AI.ML.Models.LocalModelProvider

      def child_spec(opts) do
        %{
          id: __MODULE__,
          start: {__MODULE__, :start_link, [opts]},
          type: :worker,
          restart: :permanent,
          shutdown: 5000
        }
      end

      defoverridable child_spec: 1
    end
  end

  @doc """
  Factory function to create provider instances based on type
  """
  @spec create_provider(provider_type(), config :: map()) ::
          {:ok, module()} | {:error, String.t()}
  def create_provider(:ollama, config) do
    {:ok, QuintessenceElixir.AI.ML.Models.Providers.Ollama}
  end

  def create_provider(:lm_studio, config) do
    {:ok, QuintessenceElixir.AI.ML.Models.Providers.LMStudio}
  end

  def create_provider(:gpt4all, config) do
    {:ok, QuintessenceElixir.AI.ML.Models.Providers.GPT4All}
  end

  def create_provider(:localai, config) do
    {:ok, QuintessenceElixir.AI.ML.Models.Providers.LocalAI}
  end

  def create_provider(:vllm, config) do
    {:ok, QuintessenceElixir.AI.ML.Models.Providers.VLLM}
  end

  def create_provider(:jai, config) do
    {:ok, QuintessenceElixir.AI.ML.Models.Providers.Jai}
  end

  def create_provider(:text_generation_webui, config) do
    {:ok, QuintessenceElixir.AI.ML.Models.Providers.TextGenerationWebUI}
  end

  def create_provider(:koboldai, config) do
    {:ok, QuintessenceElixir.AI.ML.Models.Providers.KoboldAI}
  end

  def create_provider(type, _config) do
    {:error, "Unsupported provider type: #{type}"}
  end

  @doc """
  Get default generation options
  """
  @spec default_options() :: generation_options()
  def default_options do
    %{
      temperature: 0.7,
      top_p: 0.9,
      top_k: 40,
      max_tokens: 2048,
      stream: false,
      stop: []
    }
  end

  @doc """
  Validate generation options
  """
  @spec validate_options(options :: generation_options()) :: {:ok, generation_options()} | {:error, String.t()}
  def validate_options(options) do
    with :ok <- validate_temperature(options.temperature),
         :ok <- validate_top_p(options.top_p),
         :ok <- validate_top_k(options.top_k),
         :ok <- validate_max_tokens(options.max_tokens) do
      {:ok, options}
    end
  end

  defp validate_temperature(temp) when is_float(temp) and temp >= 0.0 and temp <= 2.0, do: :ok
  defp validate_temperature(_), do: {:error, "Temperature must be between 0.0 and 2.0"}

  defp validate_top_p(top_p) when is_float(top_p) and top_p >= 0.0 and top_p <= 1.0, do: :ok
  defp validate_top_p(_), do: {:error, "Top-p must be between 0.0 and 1.0"}

  defp validate_top_k(top_k) when is_integer(top_k) and top_k >= 1 and top_k <= 100, do: :ok
  defp validate_top_k(_), do: {:error, "Top-k must be between 1 and 100"}

  defp validate_max_tokens(tokens) when is_integer(tokens) and tokens >= 1 and tokens <= 32768, do: :ok
  defp validate_max_tokens(_), do: {:error, "Max tokens must be between 1 and 32768"}
end
