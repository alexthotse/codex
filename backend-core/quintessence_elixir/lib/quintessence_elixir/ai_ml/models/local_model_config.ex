defmodule QuintessenceElixir.AI.ML.Models.LocalModelConfig do
  @moduledoc """
  Configuration management for local model providers.
  Handles loading, validation, and management of local model configurations.
  """

  use GenServer
  require Logger

  defmodule ProviderConfig do
    @moduledoc "Configuration for a specific provider"
    defstruct [
      :type,
      :enabled,
      :host,
      :port,
      :api_key,
      :timeout,
      :stream_timeout,
      :retry_attempts,
      :retry_delay,
      :model_path,
      :gpu_accelerated,
      :gpu_devices,
      :max_memory,
      :model_cache_dir,
      :auto_start,
      :health_check_interval,
      :custom_options
    ]
  end

  defmodule GlobalConfig do
    @moduledoc "Global local model configuration"
    defstruct [
      :enabled,
      :default_provider,
      :fallback_providers,
      :auto_discovery,
      :health_check_interval,
      :performance_monitoring,
      :cache_enabled,
      :cache_dir,
      :log_level,
      :max_concurrent_requests,
      :request_timeout,
      :stream_timeout,
      :model_registry_enabled,
      :providers
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get global configuration
  """
  def get_global_config do
    GenServer.call(__MODULE__, :get_global_config)
  end

  @doc """
  Get configuration for a specific provider
  """
  def get_provider_config(provider_type) do
    GenServer.call(__MODULE__, {:get_provider_config, provider_type})
  end

  @doc """
  Update global configuration
  """
  def update_global_config(config) do
    GenServer.call(__MODULE__, {:update_global_config, config})
  end

  @doc """
  Update provider configuration
  """
  def update_provider_config(provider_type, config) do
    GenServer.call(__MODULE__, {:update_provider_config, provider_type, config})
  end

  @doc """
  Load configuration from file
  """
  def load_config(file_path \\ "config/local_models.exs") do
    GenServer.call(__MODULE__, {:load_config, file_path})
  end

  @doc """
  Save current configuration to file
  """
  def save_config(file_path \\ "config/local_models.exs") do
    GenServer.call(__MODULE__, {:save_config, file_path})
  end

  @doc """
  Validate configuration
  """
  def validate_config(config) do
    GenServer.call(__MODULE__, {:validate_config, config})
  end

  @doc """
  Get default configuration
  """
  def default_config do
    %GlobalConfig{
      enabled: true,
      default_provider: :ollama,
      fallback_providers: [:lm_studio, :vllm, :jai],
      auto_discovery: true,
      health_check_interval: 30_000,
      performance_monitoring: true,
      cache_enabled: true,
      cache_dir: Path.join(System.user_home!(), ".cache/quintessence/models"),
      log_level: :info,
      max_concurrent_requests: 10,
      request_timeout: 300_000,
      stream_timeout: 600_000,
      model_registry_enabled: true,
      providers: %{
        ollama: %ProviderConfig{
          type: :ollama,
          enabled: true,
          host: "http://localhost:11434",
          port: 11434,
          timeout: 300_000,
          stream_timeout: 600_000,
          retry_attempts: 3,
          retry_delay: 1000,
          model_path: nil,
          gpu_accelerated: true,
          gpu_devices: "auto",
          max_memory: nil,
          model_cache_dir: Path.join(System.user_home!(), ".ollama/models"),
          auto_start: true,
          health_check_interval: 30_000,
          custom_options: %{}
        },
        lm_studio: %ProviderConfig{
          type: :lm_studio,
          enabled: false,
          host: "http://localhost:1234",
          port: 1234,
          api_key: nil,
          timeout: 300_000,
          stream_timeout: 600_000,
          retry_attempts: 3,
          retry_delay: 1000,
          model_path: nil,
          gpu_accelerated: true,
          gpu_devices: "auto",
          max_memory: nil,
          model_cache_dir: Path.join(System.user_home!(), "LM Studio/models"),
          auto_start: false,
          health_check_interval: 30_000,
          custom_options: %{}
        },
        vllm: %ProviderConfig{
          type: :vllm,
          enabled: false,
          host: "http://localhost:8000",
          port: 8000,
          timeout: 300_000,
          stream_timeout: 600_000,
          retry_attempts: 3,
          retry_delay: 1000,
          model_path: nil,
          gpu_accelerated: true,
          gpu_devices: "auto",
          max_memory: nil,
          model_cache_dir: Path.join(System.user_home!(), ".cache/vllm"),
          auto_start: false,
          health_check_interval: 30_000,
          custom_options: %{}
        },
        jai: %ProviderConfig{
          type: :jai,
          enabled: false,
          host: "http://localhost:8080",
          port: 8080,
          api_key: nil,
          timeout: 300_000,
          stream_timeout: 600_000,
          retry_attempts: 3,
          retry_delay: 1000,
          model_path: nil,
          gpu_accelerated: true,
          gpu_devices: "auto",
          max_memory: nil,
          model_cache_dir: Path.join(System.user_home!(), ".cache/jai"),
          auto_start: false,
          health_check_interval: 30_000,
          custom_options: %{}
        }
      }
    }
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Local Model Config Manager")

    # Load default configuration
    config = default_config()

    # Try to load from file if it exists
    config_file = "config/local_models.exs"
    if File.exists?(config_file) do
      case load_config_from_file(config_file) do
        {:ok, loaded_config} ->
          config = merge_configs(config, loaded_config)
          Logger.info("Loaded configuration from #{config_file}")
        {:error, reason} ->
          Logger.warning("Failed to load config from #{config_file}: #{reason}")
      end
    end

    {:ok, config}
  end

  @impl true
  def handle_call(:get_global_config, _from, config) do
    {:reply, config, config}
  end

  @impl true
  def handle_call({:get_provider_config, provider_type}, _from, config) do
    case Map.get(config.providers, provider_type) do
      nil ->
        {:reply, {:error, "Provider #{provider_type} not configured"}, config}
      provider_config ->
        {:reply, {:ok, provider_config}, config}
    end
  end

  @impl true
  def handle_call({:update_global_config, new_config}, _from, config) do
    updated_config = merge_configs(config, new_config)
    {:reply, :ok, updated_config}
  end

  @impl true
  def handle_call({:update_provider_config, provider_type, provider_config}, _from, config) do
    updated_providers = Map.put(config.providers, provider_type, provider_config)
    updated_config = %{config | providers: updated_providers}
    {:reply, :ok, updated_config}
  end

  @impl true
  def handle_call({:load_config, file_path}, _from, config) do
    case load_config_from_file(file_path) do
      {:ok, loaded_config} ->
        updated_config = merge_configs(config, loaded_config)
        Logger.info("Loaded configuration from #{file_path}")
        {:reply, :ok, updated_config}
      {:error, reason} ->
        {:reply, {:error, reason}, config}
    end
  end

  @impl true
  def handle_call({:save_config, file_path}, _from, config) do
    case save_config_to_file(config, file_path) do
      :ok ->
        Logger.info("Saved configuration to #{file_path}")
        {:reply, :ok, config}
      {:error, reason} ->
        {:reply, {:error, reason}, config}
    end
  end

  @impl true
  def handle_call({:validate_config, config}, _from, state) do
    case validate_configuration(config) do
      :ok ->
        {:reply, :ok, state}
      {:error, errors} ->
        {:reply, {:error, errors}, state}
    end
  end

  # Private functions

  defp load_config_from_file(file_path) do
    try do
      {config, _binding} = Code.eval_file(file_path)
      {:ok, config}
    rescue
      e ->
        {:error, "Failed to load config: #{Exception.message(e)}"}
    end
  end

  defp save_config_to_file(config, file_path) do
    # Ensure directory exists
    File.mkdir_p!(Path.dirname(file_path))

    # Convert config to Elixir code
    config_code = """
    # Local Models Configuration
    # Generated at #{DateTime.utc_now()}

    %QuintessenceElixir.AI.ML.Models.LocalModelConfig.GlobalConfig{
      enabled: #{inspect(config.enabled)},
      default_provider: #{inspect(config.default_provider)},
      fallback_providers: #{inspect(config.fallback_providers)},
      auto_discovery: #{inspect(config.auto_discovery)},
      health_check_interval: #{config.health_check_interval},
      performance_monitoring: #{inspect(config.performance_monitoring)},
      cache_enabled: #{inspect(config.cache_enabled)},
      cache_dir: #{inspect(config.cache_dir)},
      log_level: #{inspect(config.log_level)},
      max_concurrent_requests: #{config.max_concurrent_requests},
      request_timeout: #{config.request_timeout},
      stream_timeout: #{config.stream_timeout},
      model_registry_enabled: #{inspect(config.model_registry_enabled)},
      providers: %{
        #{Enum.map_join(config.providers, ",\n        ", fn {type, provider_config} ->
          """
          #{type}: %QuintessenceElixir.AI.ML.Models.LocalModelConfig.ProviderConfig{
            type: #{inspect(provider_config.type)},
            enabled: #{inspect(provider_config.enabled)},
            host: #{inspect(provider_config.host)},
            port: #{provider_config.port},
            api_key: #{inspect(provider_config.api_key)},
            timeout: #{provider_config.timeout},
            stream_timeout: #{provider_config.stream_timeout},
            retry_attempts: #{provider_config.retry_attempts},
            retry_delay: #{provider_config.retry_delay},
            model_path: #{inspect(provider_config.model_path)},
            gpu_accelerated: #{inspect(provider_config.gpu_accelerated)},
            gpu_devices: #{inspect(provider_config.gpu_devices)},
            max_memory: #{inspect(provider_config.max_memory)},
            model_cache_dir: #{inspect(provider_config.model_cache_dir)},
            auto_start: #{inspect(provider_config.auto_start)},
            health_check_interval: #{provider_config.health_check_interval},
            custom_options: #{inspect(provider_config.custom_options)}
          }"""
        end)}
      }
    }
    """

    try do
      File.write!(file_path, config_code)
      :ok
    rescue
      e ->
        {:error, "Failed to save config: #{Exception.message(e)}"}
    end
  end

  defp merge_configs(base_config, override_config) do
    # Deep merge of configurations
    Map.merge(base_config, override_config, fn
      :providers, base_providers, override_providers ->
        Map.merge(base_providers, override_providers, fn _key, base_provider, override_provider ->
          Map.merge(base_provider, override_provider)
        end)
      _key, _base_value, override_value ->
        override_value
    end)
  end

  defp validate_configuration(config) do
    errors = []

    # Validate global config
    errors = if config.enabled not in [true, false] do
      ["enabled must be boolean" | errors]
    else
      errors
    end

    errors = if config.default_provider not in [:ollama, :lm_studio, :vllm, :jai, :text_generation_webui, :koboldai] do
      ["invalid default_provider" | errors]
    else
      errors
    end

    # Validate provider configs
    provider_errors = Enum.flat_map(config.providers, fn {type, provider_config} ->
      validate_provider_config(type, provider_config)
    end)

    errors = errors ++ provider_errors

    if errors == [] do
      :ok
    else
      {:error, errors}
    end
  end

  defp validate_provider_config(type, config) do
    errors = []

    errors = if config.enabled not in [true, false] do
      ["#{type}: enabled must be boolean" | errors]
    else
      errors
    end

    errors = if is_binary(config.host) and config.host =~ ~r/^https?:\/\/.+/ do
      errors
    else
      ["#{type}: invalid host format" | errors]
    end

    errors = if is_integer(config.port) and config.port > 0 and config.port < 65536 do
      errors
    else
      ["#{type}: invalid port number" | errors]
    end

    errors = if is_integer(config.timeout) and config.timeout > 0 do
      errors
    else
      ["#{type}: invalid timeout" | errors]
    end

    errors
  end
end
