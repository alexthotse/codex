defmodule QuintessenceElixir.ConfigManager do
  @moduledoc """
  Configuration Manager GenServer for handling application configuration.
  Supports dynamic configuration loading, validation, and hot-reloading.
  """

  use GenServer
  require Logger

  @default_config %{
    # Server configuration
    server: %{
      host: "localhost",
      port: 8080,
      max_connections: 100
    },

    # Session configuration
    session: %{
      timeout: 3600,  # 1 hour
      max_sessions: 50,
      cleanup_interval: 300  # 5 minutes
    },

    # Task configuration
    task: %{
      max_concurrent: 10,
      timeout: 300,  # 5 minutes
      retry_attempts: 3
    },

    # Model configuration
    model: %{
      default_provider: "openai",
      timeout: 120,
      max_tokens: 4096
    },

    # Persistence configuration
    persistence: %{
      save_interval: 300,  # 5 minutes
      max_backups: 10,
      compress_backups: true
    },

    # Security configuration
    security: %{
      allowed_commands: ["ls", "cat", "grep", "find", "head", "tail"],
      allowed_paths: ["/tmp", "/var/log", "./"],
      max_execution_time: 60,
      sandbox_enabled: true
    },

    # Metrics configuration
    metrics: %{
      retention_seconds: 3600,  # 1 hour
      collection_interval: 10,  # 10 seconds
      export_enabled: true
    },

    # Logging configuration
    logging: %{
      level: :info,
      format: :json
    }
  }

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get a configuration value by key path.
  Example: get_config([:server, :port])
  """
  def get_config(key_path) when is_list(key_path) do
    GenServer.call(__MODULE__, {:get_config, key_path})
  end

  @doc """
  Set a configuration value by key path.
  Example: set_config([:server, :port], 9090)
  """
  def set_config(key_path, value) when is_list(key_path) do
    GenServer.call(__MODULE__, {:set_config, key_path, value})
  end

  @doc """
  Reload configuration from external sources.
  """
  def reload_config do
    GenServer.call(__MODULE__, :reload_config)
  end

  @doc """
  Get the entire configuration.
  """
  def get_all_config do
    GenServer.call(__MODULE__, :get_all_config)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Configuration Manager")

    # Load initial configuration
    config = load_config()

    # Set up file system monitoring for config changes (if needed)
    # This could be extended to watch config files

    {:ok, config}
  end

  @impl true
  def handle_call({:get_config, key_path}, _from, config) do
    value = get_in(config, key_path)
    {:reply, value, config}
  end

  @impl true
  def handle_call({:set_config, key_path, value}, _from, config) do
    new_config = put_in(config, key_path, value)
    Logger.info("Configuration updated: #{inspect(key_path)} = #{inspect(value)}")
    {:reply, :ok, new_config}
  end

  @impl true
  def handle_call(:reload_config, _from, _config) do
    new_config = load_config()
    Logger.info("Configuration reloaded")
    {:reply, :ok, new_config}
  end

  @impl true
  def handle_call(:get_all_config, _from, config) do
    {:reply, config, config}
  end

  # Helper Functions

  defp load_config do
    # Load from environment variables, config files, etc.
    # For now, return defaults merged with any environment overrides

    config = @default_config

    # Override with environment variables
    config
    |> override_from_env(:server, :port, "CODEX_PORT")
    |> override_from_env(:server, :host, "CODEX_HOST")
    |> override_from_env(:logging, :level, "CODEX_LOG_LEVEL")
  end

  defp override_from_env(config, section, key, env_var) do
    case System.get_env(env_var) do
      nil -> config
      value -> put_in(config, [section, key], parse_env_value(value))
    end
  end

  defp parse_env_value(value) do
    case Integer.parse(value) do
      {int, ""} -> int
      _ ->
        case Float.parse(value) do
          {float, ""} -> float
          _ ->
            case value do
              "true" -> true
              "false" -> false
              _ -> value
            end
        end
    end
  end
end
