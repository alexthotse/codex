defmodule QuintessenceElixir.AI.ML.Models.ModelRegistry do
  @moduledoc """
  Model Registry for managing AI model metadata and configurations.
  Provides centralized model discovery, versioning, and metadata management.
  """

  use GenServer
  require Logger

  defmodule ModelInfo do
    @moduledoc "Model information structure"
    defstruct [
      :name,
      :type,
      :version,
      :framework,
      :architecture,
      :parameters,
      :input_shape,
      :output_shape,
      :supported_backends,
      :metadata,
      :loaded_at,
      :last_used,
      :usage_count,
      # Local model specific fields
      :provider_type,
      :provider_config,
      :local_path,
      :is_local,
      :gpu_accelerated,
      :memory_usage
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new model in the registry.
  """
  def register_model(model_info) do
    GenServer.call(__MODULE__, {:register_model, model_info})
  end

  @doc """
  Get model information by name.
  """
  def get_model(name) do
    GenServer.call(__MODULE__, {:get_model, name})
  end

  @doc """
  List all registered models.
  """
  def list_models do
    GenServer.call(__MODULE__, :list_models)
  end

  @doc """
  List loaded models.
  """
  def list_loaded_models do
    GenServer.call(__MODULE__, :list_loaded_models)
  end

  @doc """
  Update model usage statistics.
  """
  def update_usage(name) do
    GenServer.cast(__MODULE__, {:update_usage, name})
  end

  @doc """
  Unregister a model.
  """
  def unregister_model(name) do
    GenServer.call(__MODULE__, {:unregister_model, name})
  end

  @doc """
  Register a local model with provider information.
  """
  def register_local_model(model_info, provider_type, provider_config) do
    GenServer.call(__MODULE__, {:register_local_model, model_info, provider_type, provider_config})
  end

  @doc """
  List all local models.
  """
  def list_local_models do
    GenServer.call(__MODULE__, :list_local_models)
  end

  @doc """
  Get local models by provider type.
  """
  def get_models_by_provider(provider_type) do
    GenServer.call(__MODULE__, {:get_models_by_provider, provider_type})
  end

  @doc """
  Update local model status and metadata.
  """
  def update_local_model_status(name, status_info) do
    GenServer.cast(__MODULE__, {:update_local_model_status, name, status_info})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Model Registry")

    # Initialize ETS table for model storage
    :ets.new(:model_registry, [:named_table, :set, :protected, read_concurrency: true])

    # Register default models
    register_default_models()

    {:ok, %{}}
  end

  @impl true
  def handle_call({:register_model, model_info}, _from, state) do
    model = %ModelInfo{
      model_info |
      loaded_at: DateTime.utc_now(),
      usage_count: 0
    }

    :ets.insert(:model_registry, {model.name, model})
    Logger.info("Registered model: #{model.name}")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_model, name}, _from, state) do
    case :ets.lookup(:model_registry, name) do
      [{^name, model}] ->
        # Update last used timestamp
        updated_model = %{model | last_used: DateTime.utc_now()}
        :ets.insert(:model_registry, {name, updated_model})
        {:reply, {:ok, updated_model}, state}
      [] ->
        {:reply, {:error, :model_not_found}, state}
    end
  end

  @impl true
  def handle_call(:list_models, _from, state) do
    models = :ets.select(:model_registry, [{{:"$1", :"$2"}, [], [:"$2"]}])
    {:reply, models, state}
  end

  @impl true
  def handle_call(:list_loaded_models, _from, state) do
    loaded_models = :ets.select(:model_registry, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :loaded_at, :"$2"}, {:const, nil}, :not}
      ], [:"$1"]}
    ])
    {:reply, loaded_models, state}
  end

  @impl true
  def handle_call({:unregister_model, name}, _from, state) do
    :ets.delete(:model_registry, name)
    Logger.info("Unregistered model: #{name}")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:register_local_model, model_info, provider_type, provider_config}, _from, state) do
    model = %ModelInfo{
      model_info |
      provider_type: provider_type,
      provider_config: provider_config,
      is_local: true,
      loaded_at: DateTime.utc_now(),
      usage_count: 0
    }

    :ets.insert(:model_registry, {model.name, model})
    Logger.info("Registered local model: #{model.name} (#{provider_type})")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:list_local_models, _from, state) do
    local_models = :ets.select(:model_registry, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :is_local, :"$2"}, true}
      ], [:"$2"]}
    ])
    {:reply, local_models, state}
  end

  @impl true
  def handle_call({:get_models_by_provider, provider_type}, _from, state) do
    provider_models = :ets.select(:model_registry, [
      {{:"$1", :"$2"}, [
        {:andalso,
          {:==, {:map_get, :is_local, :"$2"}, true},
          {:==, {:map_get, :provider_type, :"$2"}, {:const, provider_type}}
        }
      ], [:"$2"]}
    ])
    {:reply, provider_models, state}
  end

  @impl true
  def handle_cast({:update_usage, name}, state) do
    case :ets.lookup(:model_registry, name) do
      [{^name, model}] ->
        updated_model = %{
          model |
          usage_count: model.usage_count + 1,
          last_used: DateTime.utc_now()
        }
        :ets.insert(:model_registry, {name, updated_model})
      [] ->
        Logger.warning("Attempted to update usage for unknown model: #{name}")
    end
    {:noreply, state}
  end

  @impl true
  def handle_cast({:update_local_model_status, name, status_info}, state) do
    case :ets.lookup(:model_registry, name) do
      [{^name, model}] ->
        updated_model = Map.merge(model, status_info)
        updated_model = %{updated_model | last_used: DateTime.utc_now()}
        :ets.insert(:model_registry, {name, updated_model})
        Logger.info("Updated local model status: #{name}")
      [] ->
        Logger.warning("Attempted to update status for unknown local model: #{name}")
    end
    {:noreply, state}
  end

  # Private functions

  defp register_default_models do
    default_models = [
      %{
        name: "gpt-3.5-turbo",
        type: :text_generation,
        version: "3.5",
        framework: :openai,
        architecture: :transformer,
        parameters: 175_000_000,
        input_shape: [2048],
        output_shape: [2048],
        supported_backends: [:cpu, :gpu],
        metadata: %{max_tokens: 4096, context_window: 4096}
      },
      %{
        name: "text-embedding-ada-002",
        type: :embedding,
        version: "2",
        framework: :openai,
        architecture: :transformer,
        parameters: 1_500_000_000,
        input_shape: [8192],
        output_shape: [1536],
        supported_backends: [:cpu, :gpu],
        metadata: %{dimensions: 1536, max_tokens: 8192}
      },
      %{
        name: "codellama-7b",
        type: :code_generation,
        version: "7b",
        framework: :huggingface,
        architecture: :llama,
        parameters: 7_000_000_000,
        input_shape: [4096],
        output_shape: [4096],
        supported_backends: [:cpu, :gpu],
        metadata: %{specialization: :code, languages: [:python, :javascript, :elixir]}
      },
      %{
        name: "clip-vit-base-patch32",
        type: :vision,
        version: "base",
        framework: :huggingface,
        architecture: :transformer,
        parameters: 151_000_000,
        input_shape: [224, 224, 3],
        output_shape: [512],
        supported_backends: [:cpu, :gpu],
        metadata: %{vision_model: true, text_model: true}
      }
    ]

    Enum.each(default_models, &register_model/1)
  end
end
