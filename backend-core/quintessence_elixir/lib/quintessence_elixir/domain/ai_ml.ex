defmodule QuintessenceElixir.AI.ML do
  @moduledoc """
  Main entry point for AI/ML capabilities in Codex Elixir.
  Provides high-level APIs for model inference, embeddings, reasoning,
  and multi-modal processing with automatic resource management.
  """

  alias QuintessenceElixir.AI.ML.{
    Models,
    Engine,
    Inference,
    Reasoning,
    Embeddings,
    Multimodal,
    Optimization
  }

  require Logger

  @doc """
  Initialize AI/ML system with configuration.
  """
  def init(opts \\ []) do
    Logger.info("Initializing AI/ML system")

    # Configure Nx backend
    configure_nx_backend(opts)

    # Start AI/ML supervisor if not already started
    case Process.whereis(QuintessenceElixir.AI.ML.Supervisor) do
      nil ->
        {:ok, _pid} = QuintessenceElixir.AI.ML.Supervisor.start_link(opts)
        :ok
      _pid ->
        :already_started
    end
  end

  @doc """
  Perform text generation with specified model.
  """
  def generate_text(prompt, opts \\ []) do
    model_name = Keyword.get(opts, :model, "gpt-3.5-turbo")
    Inference.InferenceCoordinator.generate_text(prompt, model_name, opts)
  end

  @doc """
  Generate embeddings for text.
  """
  def embed_text(text, opts \\ []) do
    model_name = Keyword.get(opts, :model, "text-embedding-ada-002")
    Embeddings.EmbeddingService.embed(text, model_name, opts)
  end

  @doc """
  Perform semantic similarity search.
  """
  def similarity_search(query_embedding, embeddings, opts \\ []) do
    Embeddings.VectorStore.similarity_search(query_embedding, embeddings, opts)
  end

  @doc """
  Analyze code with AI models.
  """
  def analyze_code(code, opts \\ []) do
    Inference.InferenceCoordinator.analyze_code(code, opts)
  end

  @doc """
  Process multi-modal input (text + images).
  """
  def process_multimodal(text, images, opts \\ []) do
    Multimodal.ImageProcessor.process_multimodal(text, images, opts)
  end

  @doc """
  Perform chain-of-thought reasoning.
  """
  def reason_with_cot(prompt, opts \\ []) do
    Reasoning.ReasoningEngine.chain_of_thought(prompt, opts)
  end

  @doc """
  Summarize text content.
  """
  def summarize(text, opts \\ []) do
    Reasoning.SummarizationService.summarize(text, opts)
  end

  @doc """
  Optimize model performance.
  """
  def optimize_model(model_name, opts \\ []) do
    Optimization.PerformanceOptimizer.optimize(model_name, opts)
  end

  @doc """
  Get system health and metrics.
  """
  def health_check do
    %{
      models_loaded: Models.ModelRegistry.list_loaded_models(),
      inference_queue: Inference.InferenceCoordinator.get_queue_status(),
      memory_usage: Optimization.ResourceManager.get_memory_usage(),
      gpu_available: Nx.Backend.get(Nx.default_backend()) == Nx.BinaryBackend
    }
  end

  @doc """
  Shutdown AI/ML system gracefully.
  """
  def shutdown do
    Logger.info("Shutting down AI/ML system")

    # Stop supervisor
    case Process.whereis(QuintessenceElixir.AI.ML.Supervisor) do
      nil -> :ok
      pid ->
        Supervisor.stop(pid)
        :ok
    end
  end

  # Private functions

  defp configure_nx_backend(opts) do
    backend = Keyword.get(opts, :nx_backend, :torchx)

    case backend do
      :exla ->
        Nx.default_backend(EXLA.Backend)
      :torchx ->
        # Torchx is the default, no configuration needed
        :ok
      :binary ->
        Nx.default_backend(Nx.BinaryBackend)
      _ ->
        Logger.warning("Unknown Nx backend: #{backend}, using default")
    end
  end
end
