defmodule QuintessenceElixir.AI.ML.Supervisor do
  @moduledoc """
  Main supervisor for AI/ML services.
  Manages the lifecycle of all AI/ML components including model management,
  inference services, and optimization workers.
  """

  use Supervisor
  require Logger

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting AI/ML Supervisor")

    children = [
      # Model Registry and Cache
      {QuintessenceElixir.AI.ML.Models.ModelRegistry, []},
      {QuintessenceElixir.AI.ML.Models.ModelCache, []},

      # Computation Engine
      {QuintessenceElixir.AI.ML.Engine.NxEngine, []},

      # Inference Services
      {QuintessenceElixir.AI.ML.Inference.InferenceCoordinator, []},
      {QuintessenceElixir.AI.ML.Inference.StreamingManager, []},

      # Reasoning and Processing
      {QuintessenceElixir.AI.ML.Reasoning.ReasoningEngine, []},
      {QuintessenceElixir.AI.ML.Reasoning.SummarizationService, []},

      # Embeddings and Vector Operations
      {QuintessenceElixir.AI.ML.Embeddings.EmbeddingService, []},
      {QuintessenceElixir.AI.ML.Embeddings.VectorStore, []},

      # Multi-Modal Processing
      {QuintessenceElixir.AI.ML.Multimodal.ImageProcessor, []},
      {QuintessenceElixir.AI.ML.Multimodal.CodeImageCorrelator, []},

      # Performance Optimization
      {QuintessenceElixir.AI.ML.Optimization.PerformanceOptimizer, []},
      {QuintessenceElixir.AI.ML.Optimization.ResourceManager, []},

      # Worker Pools
      :poolboy.child_spec(:inference_workers,
        name: {:local, :inference_workers},
        worker_module: QuintessenceElixir.AI.ML.Inference.InferenceWorker,
        size: 10,
        max_overflow: 20
      ),

      :poolboy.child_spec(:embedding_workers,
        name: {:local, :embedding_workers},
        worker_module: QuintessenceElixir.AI.ML.Embeddings.EmbeddingWorker,
        size: 5,
        max_overflow: 10
      )
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
