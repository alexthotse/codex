defmodule QuintessenceElixir.AI.ML.Models.LocalModelManager do
  @moduledoc """
  Unified manager for local model providers.
  Provides a single interface to manage multiple local model runners (Ollama, LM Studio, VLLM, etc.)
  """

  use GenServer
  require Logger
  alias QuintessenceElixir.AI.ML.Models.ModelRegistry
  alias QuintessenceElixir.AI.ML.Models.LocalModelProvider

  defmodule State do
    @moduledoc "Manager state"
    defstruct providers: %{},
               active_provider: nil,
               config: %{},
               health_checks: %{},
               concurrent_requests: %{},
               max_concurrent: 5,
               model_context_windows: %{}
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initialize a local model provider
  """
  def init_provider(provider_type, config \\ %{}) do
    GenServer.call(__MODULE__, {:init_provider, provider_type, config})
  end

  @doc """
  List all available models across all providers
  """
  def list_all_models do
    GenServer.call(__MODULE__, :list_all_models)
  end

  @doc """
  List models for a specific provider
  """
  def list_provider_models(provider_type) do
    GenServer.call(__MODULE__, {:list_provider_models, provider_type})
  end

  @doc """
  Generate text using the best available local model
  """
  def generate_text(prompt, options \\ %{}) do
    GenServer.call(__MODULE__, {:generate_text, prompt, options})
  end

  @doc """
  Generate text using a specific provider
  """
  def generate_with_provider(provider_type, model_name, prompt, options \\ %{}) do
    GenServer.call(__MODULE__, {:generate_with_provider, provider_type, model_name, prompt, options})
  end

  @doc """
  Pull/download a model for a specific provider
  """
  def pull_model(provider_type, model_name) do
    GenServer.call(__MODULE__, {:pull_model, provider_type, model_name})
  end

  @doc """
  Delete a model from a specific provider
  """
  def delete_model(provider_type, model_name) do
    GenServer.call(__MODULE__, {:delete_model, provider_type, model_name})
  end

  @doc """
  Check health status of all providers
  """
  def check_all_providers do
    GenServer.call(__MODULE__, :check_all_providers)
  end

  @doc """
  Get provider status
  """
  def get_provider_status(provider_type) do
    GenServer.call(__MODULE__, {:get_provider_status, provider_type})
  end

  @doc """
  Set active provider for automatic model selection
  """
  def set_active_provider(provider_type) do
    GenServer.call(__MODULE__, {:set_active_provider, provider_type})
  end

  @doc """
  Discover and register models from all available providers
  """
  def discover_models do
    GenServer.call(__MODULE__, :discover_models)
  end

  @doc """
  Execute requests concurrently across multiple providers
  """
  def execute_concurrent(prompt, options \\ %{}, providers \\ nil) do
    GenServer.call(__MODULE__, {:execute_concurrent, prompt, options, providers})
  end

  @doc """
  Get optimal context window for a model
  """
  def get_optimal_context(model_name) do
    GenServer.call(__MODULE__, {:get_optimal_context, model_name})
  end

  @doc """
  Set dynamic context window for a model
  """
  def set_dynamic_context(model_name, context_size) do
    GenServer.call(__MODULE__, {:set_dynamic_context, model_name, context_size})
  end

  @doc """
  Get concurrent request status
  """
  def get_concurrent_status do
    GenServer.call(__MODULE__, :get_concurrent_status)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Local Model Manager")

    # Initialize with default configuration
    config = %{
      auto_discovery: true,
      health_check_interval: 30_000,  # 30 seconds
      default_provider: :ollama,
      fallback_providers: [:lm_studio, :vllm, :jai]
    }

    state = %State{config: config}

    # Start health check timer
    Process.send_after(self(), :health_check, config.health_check_interval)

    {:ok, state}
  end

  @impl true
  def handle_call({:init_provider, provider_type, config}, _from, state) do
    case LocalModelProvider.create_provider(provider_type, config) do
      {:ok, provider_module} ->
        # Start the provider process
        case provider_module.start_link(config) do
          {:ok, pid} ->
            new_providers = Map.put(state.providers, provider_type, %{module: provider_module, pid: pid, config: config})
            Logger.info("Initialized provider: #{provider_type}")
            {:reply, {:ok, pid}, %{state | providers: new_providers}}
          {:error, reason} ->
            Logger.error("Failed to start provider #{provider_type}: #{reason}")
            {:reply, {:error, "Failed to start provider: #{reason}"}, state}
        end
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:list_all_models, _from, state) do
    all_models = Enum.flat_map(state.providers, fn {provider_type, provider_info} ->
      case list_provider_models(provider_type) do
        {:ok, models} ->
          Enum.map(models, fn model -> Map.put(model, :provider, provider_type) end)
        {:error, _} ->
          []
      end
    end)

    {:reply, {:ok, all_models}, state}
  end

  @impl true
  def handle_call({:list_provider_models, provider_type}, _from, state) do
    case Map.get(state.providers, provider_type) do
      nil ->
        {:reply, {:error, "Provider #{provider_type} not initialized"}, state}
      %{module: module} ->
        result = module.list_models()
        {:reply, result, state}
    end
  end

  @impl true
  def handle_call({:generate_text, prompt, options}, _from, state) do
    # Use active provider or find best available
    provider_type = state.active_provider || find_best_provider(state)

    if provider_type do
      # Find a suitable model from this provider
      case get_provider_models(provider_type) do
        {:ok, models} when length(models) > 0 ->
          model_name = List.first(models).name
          handle_call({:generate_with_provider, provider_type, model_name, prompt, options}, _from, state)
        _ ->
          {:reply, {:error, "No models available for provider #{provider_type}"}, state}
      end
    else
      {:reply, {:error, "No active provider available"}, state}
    end
  end

  @impl true
  def handle_call({:generate_with_provider, provider_type, model_name, prompt, options}, _from, state) do
    case Map.get(state.providers, provider_type) do
      nil ->
        {:reply, {:error, "Provider #{provider_type} not initialized"}, state}
      %{module: module} ->
        result = module.generate(model_name, prompt, options)
        # Update usage statistics
        if match?({:ok, _}, result) do
          ModelRegistry.update_usage(model_name)
        end
        {:reply, result, state}
    end
  end

  @impl true
  def handle_call({:pull_model, provider_type, model_name}, _from, state) do
    case Map.get(state.providers, provider_type) do
      nil ->
        {:reply, {:error, "Provider #{provider_type} not initialized"}, state}
      %{module: module} ->
        result = module.pull_model(model_name)
        {:reply, result, state}
    end
  end

  @impl true
  def handle_call({:delete_model, provider_type, model_name}, _from, state) do
    case Map.get(state.providers, provider_type) do
      nil ->
        {:reply, {:error, "Provider #{provider_type} not initialized"}, state}
      %{module: module} ->
        result = module.delete_model(model_name)
        {:reply, result, state}
    end
  end

  @impl true
  def handle_call(:check_all_providers, _from, state) do
    health_status = Enum.map(state.providers, fn {provider_type, %{module: module}} ->
      case module.check_status() do
        {:ok, status} -> {provider_type, status}
        {:error, reason} -> {provider_type, %{available: false, error: reason}}
      end
    end)
    |> Enum.into(%{})

    {:reply, {:ok, health_status}, %{state | health_checks: health_status}}
  end

  @impl true
  def handle_call({:get_provider_status, provider_type}, _from, state) do
    case Map.get(state.health_checks, provider_type) do
      nil ->
        case Map.get(state.providers, provider_type) do
          nil -> {:reply, {:error, "Provider #{provider_type} not initialized"}, state}
          %{module: module} ->
            result = module.check_status()
            {:reply, result, state}
        end
      status ->
        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:set_active_provider, provider_type}, _from, state) do
    if Map.has_key?(state.providers, provider_type) do
      Logger.info("Set active provider to: #{provider_type}")
      {:reply, :ok, %{state | active_provider: provider_type}}
    else
      {:reply, {:error, "Provider #{provider_type} not available"}, state}
    end
  end

  @impl true
  def handle_call(:discover_models, _from, state) do
    discovered_count = Enum.reduce(state.providers, 0, fn {provider_type, %{module: module}}, acc ->
      case module.list_models() do
        {:ok, models} ->
          Enum.each(models, fn model ->
            # Register each model in the model registry
            ModelRegistry.register_local_model(
              %{
                name: "#{provider_type}/#{model.name}",
                type: :text_generation,
                framework: Atom.to_string(provider_type),
                metadata: model.details
              },
              provider_type,
              %{}
            )
          end)
          acc + length(models)
        {:error, _} ->
          acc
      end
    end)

    Logger.info("Discovered and registered #{discovered_count} local models")
    {:reply, {:ok, discovered_count}, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform health checks for all providers
    health_status = Enum.map(state.providers, fn {provider_type, %{module: module}} ->
      case module.check_status() do
        {:ok, status} -> {provider_type, status}
        {:error, reason} -> {provider_type, %{available: false, error: reason}}
      end
    end)
    |> Enum.into(%{})

    # Schedule next health check
    Process.send_after(self(), :health_check, state.config.health_check_interval)

    {:noreply, %{state | health_checks: health_status}}
  end

  # Private functions

  defp find_best_provider(state) do
    # Find the first available provider in order of preference
    Enum.find(state.config.fallback_providers ++ [state.config.default_provider], fn provider_type ->
      case Map.get(state.health_checks, provider_type) do
        %{available: true} -> true
        _ -> false
      end
    end)
  end

  defp get_provider_models(provider_type) do
    # This would typically call the provider's list_models function
    # For now, return a mock response
    {:ok, [%{name: "default-model"}]}
  end
end
