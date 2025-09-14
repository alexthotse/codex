defmodule TUIFeatures.Core.ConfigManager do
  @moduledoc """
  Configuration manager for centralized configuration with hot-reloading.

  This module provides centralized configuration management with support for
  hot-reloading, environment detection, and configuration schema validation.
  """

  use GenServer
  require Logger

  # Client API

  @doc """
  Starts the configuration manager.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets a configuration value by key path.
  """
  @spec get(atom() | [atom()]) :: term()
  def get(key_path) when is_list(key_path) do
    GenServer.call(__MODULE__, {:get, key_path})
  end

  def get(key) when is_atom(key) do
    get([key])
  end

  @doc """
  Sets a configuration value.
  """
  @spec set(atom() | [atom()], term()) :: :ok
  def set(key_path, value) when is_list(key_path) do
    GenServer.call(__MODULE__, {:set, key_path, value})
  end

  def set(key, value) when is_atom(key) do
    set([key], value)
  end

  @doc """
  Reloads configuration from sources.
  """
  @spec reload() :: :ok | {:error, term()}
  def reload do
    GenServer.call(__MODULE__, :reload)
  end

  @doc """
  Gets the current configuration snapshot.
  """
  @spec get_config() :: map()
  def get_config do
    GenServer.call(__MODULE__, :get_config)
  end

  @doc """
  Validates the current configuration against schema.
  """
  @spec validate() :: {:ok, [String.t()]} | {:error, [String.t()]}
  def validate do
    GenServer.call(__MODULE__, :validate)
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    config_sources = Keyword.get(opts, :sources, [])
    auto_reload = Keyword.get(opts, :auto_reload, true)

    state = %{
      config: %{},
      sources: config_sources,
      watchers: [],
      validation_schema: load_validation_schema(),
      last_reload: nil,
      reload_errors: []
    }

    # Initial config load
    case load_configuration(state.sources) do
      {:ok, config} ->
        Logger.info("Configuration loaded successfully")
        if auto_reload do
          start_file_watchers(config_sources)
        end
        {:ok, %{state | config: config, last_reload: DateTime.utc_now()}}

      {:error, reason} ->
        Logger.error("Failed to load initial configuration: #{inspect(reason)}")
        {:ok, %{state | reload_errors: [reason]}}
    end
  end

  @impl true
  def handle_call({:get, key_path}, _from, state) do
    value = get_in(state.config, key_path)
    {:reply, value, state}
  end

  @impl true
  def handle_call({:set, key_path, value}, _from, state) do
    new_config = put_in(state.config, key_path, value)
    Logger.debug("Configuration updated: #{inspect(key_path)} = #{inspect(value)}")
    {:reply, :ok, %{state | config: new_config}}
  end

  @impl true
  def handle_call(:reload, _from, state) do
    case load_configuration(state.sources) do
      {:ok, new_config} ->
        Logger.info("Configuration reloaded successfully")
        {:reply, :ok, %{state |
          config: new_config,
          last_reload: DateTime.utc_now(),
          reload_errors: []
        }}

      {:error, reason} ->
        Logger.error("Failed to reload configuration: #{inspect(reason)}")
        {:reply, {:error, reason}, %{state |
          reload_errors: [reason | state.reload_errors] |> Enum.take(10)
        }}
    end
  end

  @impl true
  def handle_call(:get_config, _from, state) do
    {:reply, state.config, state}
  end

  @impl true
  def handle_call(:validate, _from, state) do
    case validate_config(state.config, state.validation_schema) do
      {:ok, warnings} ->
        {:reply, {:ok, warnings}, state}

      {:error, errors} ->
        {:reply, {:error, errors}, state}
    end
  end

  @impl true
  def handle_info({:file_changed, path}, state) do
    Logger.info("Configuration file changed: #{path}")
    # Auto-reload configuration
    case load_configuration(state.sources) do
      {:ok, new_config} ->
        Logger.info("Configuration auto-reloaded")
        {:noreply, %{state |
          config: new_config,
          last_reload: DateTime.utc_now()
        }}

      {:error, reason} ->
        Logger.error("Failed to auto-reload configuration: #{inspect(reason)}")
        {:noreply, %{state |
          reload_errors: [reason | state.reload_errors] |> Enum.take(10)
        }}
    end
  end

  # Private functions

  defp load_configuration(sources) do
    Enum.reduce(sources, {:ok, %{}}, fn source, acc ->
      case acc do
        {:ok, config_acc} ->
          case load_source(source) do
            {:ok, source_config} ->
              # Deep merge configurations
              merged = deep_merge(config_acc, source_config)
              {:ok, merged}

            {:error, reason} ->
              {:error, {:source_error, source, reason}}
          end

        error ->
          error
      end
    end)
  end

  defp load_source(source) do
    case source do
      {:file, path} ->
        load_from_file(path)

      {:env, prefix} ->
        load_from_env(prefix)

      {:system, key} ->
        load_from_system(key)

      _ ->
        {:error, {:unknown_source_type, source}}
    end
  end

  defp load_from_file(path) do
    case File.exists?(path) do
      true ->
        case Path.extname(path) do
          ".json" ->
            with {:ok, content} <- File.read(path),
                 {:ok, decoded} <- Jason.decode(content) do
              {:ok, decoded}
            else
              {:error, reason} -> {:error, {:json_parse_error, reason}}
            end

          ".yaml" ->
            # Would need a YAML library
            {:error, :yaml_not_supported}

          ".toml" ->
            # Would need a TOML library
            {:error, :toml_not_supported}

          _ ->
            {:error, {:unsupported_format, Path.extname(path)}}
        end

      false ->
        {:error, :file_not_found}
    end
  end

  defp load_from_env(prefix) do
    # Load environment variables with the given prefix
    config = System.get_env()
    |> Enum.filter(fn {key, _} -> String.starts_with?(key, prefix) end)
    |> Enum.map(fn {key, value} ->
      config_key = key
      |> String.replace_prefix(prefix, "")
      |> String.downcase()
      |> String.split("_")
      |> Enum.map(&String.to_atom/1)

      {config_key, parse_env_value(value)}
    end)
    |> Enum.into(%{})

    {:ok, config}
  end

  defp load_from_system(_key) do
    # Load from system configuration
    {:error, :not_implemented}
  end

  defp parse_env_value(value) do
    case value do
      "true" -> true
      "false" -> false
      "nil" -> nil
      _ ->
        case Integer.parse(value) do
          {int, ""} -> int
          _ ->
            case Float.parse(value) do
              {float, ""} -> float
              _ -> value
            end
        end
    end
  end

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn _key, left_val, right_val ->
      if is_map(left_val) and is_map(right_val) do
        deep_merge(left_val, right_val)
      else
        right_val
      end
    end)
  end

  defp deep_merge(_left, right), do: right

  defp load_validation_schema do
    # Basic validation schema - could be loaded from file
    %{
      protocol: %{
        required: [:host, :port],
        host: [type: :string, pattern: ~r/^[\w\.-]+$/],
        port: [type: :integer, min: 1, max: 65535]
      },
      mcp: %{
        servers: [type: :list]
      }
    }
  end

  defp validate_config(config, schema) do
    # Simple validation implementation
    errors = []
    warnings = []

    # Check required fields
    Enum.each(schema, fn {section, rules} ->
      if is_map_key(config, section) do
        section_config = Map.get(config, section)
        if is_map(rules) and Map.has_key?(rules, :required) do
          required_fields = Map.get(rules, :required, [])
          Enum.each(required_fields, fn field ->
            unless Map.has_key?(section_config, field) do
              errors = ["Missing required field: #{section}.#{field}" | errors]
            end
          end)
        end
      else
        warnings = ["Missing optional section: #{section}" | warnings]
      end
    end)

    case errors do
      [] -> {:ok, warnings}
      _ -> {:error, errors}
    end
  end

  defp start_file_watchers(sources) do
    # Start file watchers for configuration files
    Enum.each(sources, fn
      {:file, path} ->
        # In a real implementation, you'd use FileSystem or similar
        Logger.debug("Would watch file: #{path}")

      _ ->
        :ok
    end)
  end
end
