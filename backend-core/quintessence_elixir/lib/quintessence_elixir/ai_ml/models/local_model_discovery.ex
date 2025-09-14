defmodule QuintessenceElixir.AI.ML.Models.LocalModelDiscovery do
  @moduledoc """
  Automatic discovery and management of local models across all providers.
  Scans configured providers, discovers available models, and registers them.
  """

  use GenServer
  require Logger
  alias QuintessenceElixir.AI.ML.Models.ModelRegistry
  alias QuintessenceElixir.AI.ML.Models.LocalModelManager
  alias QuintessenceElixir.AI.ML.Models.LocalModelConfig

  defmodule DiscoveryState do
    @moduledoc "State for model discovery"
    defstruct [
      :scan_interval,
      :last_scan,
      :discovered_models,
      :failed_providers,
      :active_providers,
      :scan_in_progress
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start automatic model discovery
  """
  def start_discovery do
    GenServer.call(__MODULE__, :start_discovery)
  end

  @doc """
  Stop automatic model discovery
  """
  def stop_discovery do
    GenServer.call(__MODULE__, :stop_discovery)
  end

  @doc """
  Manually trigger model discovery
  """
  def discover_now do
    GenServer.call(__MODULE__, :discover_now)
  end

  @doc """
  Get discovery status
  """
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Get discovered models
  """
  def get_discovered_models do
    GenServer.call(__MODULE__, :get_discovered_models)
  end

  @doc """
  Refresh model information for a specific provider
  """
  def refresh_provider(provider_type) do
    GenServer.call(__MODULE__, {:refresh_provider, provider_type})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting Local Model Discovery")

    scan_interval = Keyword.get(opts, :scan_interval, 300_000)  # 5 minutes default

    state = %DiscoveryState{
      scan_interval: scan_interval,
      last_scan: nil,
      discovered_models: %{},
      failed_providers: [],
      active_providers: [],
      scan_in_progress: false
    }

    # Start automatic discovery if enabled in config
    case LocalModelConfig.get_global_config() do
      {:ok, config} ->
        if config.auto_discovery do
          Process.send_after(self(), :auto_discover, 5000)  # Start after 5 seconds
        end
      _ ->
        Logger.warning("Could not load global config for auto-discovery")
    end

    {:ok, state}
  end

  @impl true
  def handle_call(:start_discovery, _from, state) do
    if state.scan_in_progress do
      {:reply, {:error, "Discovery already in progress"}, state}
    else
      Process.send_after(self(), :auto_discover, 1000)
      {:reply, :ok, %{state | scan_in_progress: true}}
    end
  end

  @impl true
  def handle_call(:stop_discovery, _from, state) do
    {:reply, :ok, %{state | scan_in_progress: false}}
  end

  @impl true
  def handle_call(:discover_now, _from, state) do
    if state.scan_in_progress do
      {:reply, {:error, "Discovery already in progress"}, state}
    else
      new_state = perform_discovery(state)
      {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      scan_in_progress: state.scan_in_progress,
      last_scan: state.last_scan,
      discovered_count: count_discovered_models(state.discovered_models),
      active_providers: state.active_providers,
      failed_providers: state.failed_providers,
      next_scan: if state.scan_in_progress do
        nil
      else
        DateTime.add(DateTime.utc_now(), state.scan_interval, :millisecond)
      end
    }
    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:get_discovered_models, _from, state) do
    {:reply, {:ok, state.discovered_models}, state}
  end

  @impl true
  def handle_call({:refresh_provider, provider_type}, _from, state) do
    case discover_provider_models(provider_type) do
      {:ok, models} ->
        updated_models = Map.put(state.discovered_models, provider_type, models)
        Logger.info("Refreshed #{length(models)} models for provider #{provider_type}")
        {:reply, {:ok, models}, %{state | discovered_models: updated_models}}
      {:error, reason} ->
        Logger.error("Failed to refresh provider #{provider_type}: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:auto_discover, state) do
    if state.scan_in_progress do
      # Reschedule if already in progress
      Process.send_after(self(), :auto_discover, state.scan_interval)
      {:noreply, state}
    else
      new_state = perform_discovery(state)
      Process.send_after(self(), :auto_discover, state.scan_interval)
      {:noreply, new_state}
    end
  end

  # Private functions

  defp perform_discovery(state) do
    Logger.info("Starting model discovery across all providers")

    # Get global config to know which providers are enabled
    case LocalModelConfig.get_global_config() do
      {:ok, config} ->
        enabled_providers = config.providers
        |> Enum.filter(fn {_type, provider_config} -> provider_config.enabled end)
        |> Enum.map(fn {type, _config} -> type end)

        Logger.info("Discovering models from providers: #{inspect(enabled_providers)}")

        {discovered_models, active_providers, failed_providers} = Enum.reduce(
          enabled_providers,
          {state.discovered_models, [], []},
          fn provider_type, {models_acc, active_acc, failed_acc} ->
            case discover_provider_models(provider_type) do
              {:ok, models} ->
                Logger.info("Discovered #{length(models)} models from #{provider_type}")
                {Map.put(models_acc, provider_type, models), [provider_type | active_acc], failed_acc}
              {:error, reason} ->
                Logger.warning("Failed to discover models from #{provider_type}: #{reason}")
                {models_acc, active_acc, [provider_type | failed_acc]}
            end
          end
        )

        # Register discovered models
        total_registered = register_discovered_models(discovered_models)

        Logger.info("Model discovery complete. Registered #{total_registered} models total.")

        %{state |
          discovered_models: discovered_models,
          active_providers: active_providers,
          failed_providers: failed_providers,
          last_scan: DateTime.utc_now(),
          scan_in_progress: false
        }
      {:error, reason} ->
        Logger.error("Failed to get global config for discovery: #{reason}")
        %{state | scan_in_progress: false}
    end
  end

  defp discover_provider_models(provider_type) do
    # Initialize provider if not already done
    case LocalModelManager.init_provider(provider_type) do
      {:ok, _pid} ->
        # Wait a moment for provider to initialize
        Process.sleep(1000)

        # Try to list models
        case LocalModelManager.list_provider_models(provider_type) do
          {:ok, models} ->
            # Enhance models with provider information
            enhanced_models = Enum.map(models, fn model ->
              Map.put(model, :provider, provider_type)
            end)
            {:ok, enhanced_models}
          {:error, reason} ->
            {:error, reason}
        end
      {:error, reason} ->
        {:error, "Failed to initialize provider: #{reason}"}
    end
  end

  defp register_discovered_models(discovered_models) do
    Enum.reduce(discovered_models, 0, fn {provider_type, models}, total_count ->
      Enum.reduce(models, total_count, fn model, count ->
        # Create model info for registry
        model_info = %{
          name: "#{provider_type}/#{model.name}",
          type: :text_generation,
          framework: Atom.to_string(provider_type),
          parameters: model.details["parameters"] || 0,
          metadata: Map.put(model.details, :provider, provider_type),
          supported_backends: [:cpu, :gpu],
          loaded_at: DateTime.utc_now(),
          is_local: true,
          provider_type: provider_type
        }

        case ModelRegistry.register_local_model(model_info, provider_type, %{}) do
          :ok ->
            count + 1
          {:error, reason} ->
            Logger.warning("Failed to register model #{model.name}: #{reason}")
            count
        end
      end)
    end)
  end

  defp count_discovered_models(discovered_models) do
    Enum.reduce(discovered_models, 0, fn {_provider, models}, count ->
      count + length(models)
    end)
  end
end
