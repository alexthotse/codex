defmodule QuintessenceElixir.Security.SecurityPolicy do
  @moduledoc """
  Security Policy configuration and management module.
  Provides centralized policy management, validation, and dynamic updates.
  """

  use GenServer
  require Logger
  alias QuintessenceElixir.Security.{SecurityMonitor, CommandValidator}

  defmodule SecurityConfig do
    @moduledoc """
    Main security configuration structure.
    """
    defstruct [
      :version,
      :last_updated,
      :command_policies,
      :file_access_policies,
      :network_policies,
      :resource_limits,
      :approval_policies,
      :monitoring_policies,
      :environment_policies
    ]
  end

  defmodule CommandPolicy do
    @moduledoc """
    Command execution policy.
    """
    defstruct [
      :allowed_commands,
      :blocked_commands,
      :risk_thresholds,
      :auto_approval_limit,
      :require_approval_above,
      :argument_validation,
      :path_restrictions
    ]
  end

  defmodule FileAccessPolicy do
    @moduledoc """
    File access policy.
    """
    defstruct [
      :allowed_paths,
      :blocked_paths,
      :read_only_paths,
      :max_file_size_mb,
      :allowed_extensions,
      :blocked_extensions,
      :require_approval_for
    ]
  end

  defmodule NetworkPolicy do
    @moduledoc """
    Network access policy.
    """
    defstruct [
      :allow_outbound,
      :allow_inbound,
      :allowed_ports,
      :blocked_ports,
      :allowed_domains,
      :blocked_domains,
      :max_connections,
      :bandwidth_limits
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current security configuration.
  """
  def get_config do
    GenServer.call(__MODULE__, :get_config)
  end

  @doc """
  Update security configuration.
  """
  def update_config(new_config) do
    GenServer.call(__MODULE__, {:update_config, new_config})
  end

  @doc """
  Validate a security configuration.
  """
  def validate_config(config) do
    GenServer.call(__MODULE__, {:validate_config, config})
  end

  @doc """
  Get policy for a specific area.
  """
  def get_policy(area) do
    GenServer.call(__MODULE__, {:get_policy, area})
  end

  @doc """
  Update a specific policy area.
  """
  def update_policy(area, policy) do
    GenServer.call(__MODULE__, {:update_policy, area, policy})
  end

  @doc """
  Load configuration from file.
  """
  def load_from_file(path) do
    GenServer.call(__MODULE__, {:load_from_file, path})
  end

  @doc """
  Save current configuration to file.
  """
  def save_to_file(path) do
    GenServer.call(__MODULE__, {:save_to_file, path})
  end

  @doc """
  Reset to default configuration.
  """
  def reset_to_defaults do
    GenServer.call(__MODULE__, :reset_to_defaults)
  end

  @doc """
  Get configuration validation errors.
  """
  def get_validation_errors do
    GenServer.call(__MODULE__, :get_validation_errors)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Security Policy Manager")

    # Load default configuration
    default_config = create_default_config()

    {:ok, %{
      config: default_config,
      validation_errors: [],
      config_file_path: nil
    }}
  end

  @impl true
  def handle_call(:get_config, _from, state) do
    {:reply, {:ok, state.config}, state}
  end

  @impl true
  def handle_call({:update_config, new_config}, _from, state) do
    case validate_config_structure(new_config) do
      {:ok, validated_config} ->
        updated_config = %{validated_config |
          version: state.config.version + 1,
          last_updated: DateTime.utc_now()
        }

        SecurityMonitor.log_event(:security_config_updated, %{
          old_version: state.config.version,
          new_version: updated_config.version
        })

        Logger.info("Security configuration updated to version #{updated_config.version}")
        {:reply, :ok, %{state | config: updated_config, validation_errors: []}}

      {:error, errors} ->
        Logger.error("Security configuration validation failed: #{inspect(errors)}")
        {:reply, {:error, errors}, %{state | validation_errors: errors}}
    end
  end

  @impl true
  def handle_call({:validate_config, config}, _from, state) do
    result = validate_config_structure(config)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_policy, area}, _from, state) do
    policy = get_policy_from_config(state.config, area)
    {:reply, {:ok, policy}, state}
  end

  @impl true
  def handle_call({:update_policy, area, policy}, _from, state) do
    case validate_policy(area, policy) do
      {:ok, validated_policy} ->
        updated_config = update_policy_in_config(state.config, area, validated_policy)

        SecurityMonitor.log_event(:security_policy_updated, %{
          area: area,
          changes: :policy_updated
        })

        {:reply, :ok, %{state | config: updated_config}}

      {:error, errors} ->
        {:reply, {:error, errors}, state}
    end
  end

  @impl true
  def handle_call({:load_from_file, path}, _from, state) do
    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content, keys: :atoms) do
          {:ok, config_data} ->
            case validate_config_structure(config_data) do
              {:ok, validated_config} ->
                Logger.info("Loaded security configuration from #{path}")
                {:reply, :ok, %{state | config: validated_config, config_file_path: path}}

              {:error, errors} ->
                {:reply, {:error, errors}, state}
            end

          {:error, reason} ->
            {:reply, {:error, "JSON decode error: #{inspect(reason)}"}, state}
        end

      {:error, reason} ->
        {:reply, {:error, "File read error: #{inspect(reason)}"}, state}
    end
  end

  @impl true
  def handle_call({:save_to_file, path}, _from, state) do
    config_json = Jason.encode!(state.config, pretty: true)

    case File.write(path, config_json) do
      :ok ->
        Logger.info("Saved security configuration to #{path}")
        {:reply, :ok, %{state | config_file_path: path}}

      {:error, reason} ->
        {:reply, {:error, "File write error: #{inspect(reason)}"}, state}
    end
  end

  @impl true
  def handle_call(:reset_to_defaults, _from, state) do
    default_config = create_default_config()

    SecurityMonitor.log_event(:security_config_reset, %{reason: :reset_to_defaults})

    Logger.info("Reset security configuration to defaults")
    {:reply, :ok, %{state | config: default_config, validation_errors: []}}
  end

  @impl true
  def handle_call(:get_validation_errors, _from, state) do
    {:reply, {:ok, state.validation_errors}, state}
  end

  # Helper Functions

  defp create_default_config do
    %SecurityConfig{
      version: 1,
      last_updated: DateTime.utc_now(),
      command_policies: create_default_command_policy(),
      file_access_policies: create_default_file_policy(),
      network_policies: create_default_network_policy(),
      resource_limits: create_default_resource_limits(),
      approval_policies: create_default_approval_policy(),
      monitoring_policies: create_default_monitoring_policy(),
      environment_policies: create_default_environment_policy()
    }
  end

  defp create_default_command_policy do
    %CommandPolicy{
      allowed_commands: [
        "ls", "cat", "grep", "find", "ps", "top", "df", "du",
        "head", "tail", "wc", "sort", "uniq", "cut", "awk",
        "sed", "echo", "pwd", "date", "whoami", "id"
      ],
      blocked_commands: [
        "rm", "dd", "mkfs", "fdisk", "chmod", "chown", "sudo", "su",
        "passwd", "usermod", "userdel", "groupmod", "mount", "umount"
      ],
      risk_thresholds: %{
        low: 2,
        medium: 5,
        high: 8
      },
      auto_approval_limit: 3,
      require_approval_above: 7,
      argument_validation: true,
      path_restrictions: true
    }
  end

  defp create_default_file_policy do
    %FileAccessPolicy{
      allowed_paths: ["/tmp", "/var/tmp", "/home/user"],
      blocked_paths: ["/etc", "/bin", "/sbin", "/usr", "/root", "/var"],
      read_only_paths: ["/etc/passwd", "/etc/group"],
      max_file_size_mb: 100,
      allowed_extensions: [".txt", ".log", ".json", ".yaml", ".yml"],
      blocked_extensions: [".exe", ".bat", ".cmd", ".sh", ".py", ".rb"],
      require_approval_for: ["write", "delete", "execute"]
    }
  end

  defp create_default_network_policy do
    %NetworkPolicy{
      allow_outbound: false,
      allow_inbound: false,
      allowed_ports: [80, 443],
      blocked_ports: [22, 23, 3389],
      allowed_domains: ["github.com", "hex.pm"],
      blocked_domains: [],
      max_connections: 10,
      bandwidth_limits: %{upload_kbps: 1000, download_kbps: 1000}
    }
  end

  defp create_default_resource_limits do
    %{
      cpu_percent: 80,
      memory_mb: 512,
      disk_mb: 1000,
      execution_timeout_seconds: 300,
      max_concurrent_executions: 5
    }
  end

  defp create_default_approval_policy do
    %{
      auto_approve_below_risk: 3,
      require_manager_approval_above: 8,
      approval_timeout_minutes: 30,
      max_pending_requests: 10,
      notification_channels: [:log, :email]
    }
  end

  defp create_default_monitoring_policy do
    %{
      enable_audit_logging: true,
      enable_anomaly_detection: true,
      alert_on_high_risk: true,
      log_retention_days: 30,
      monitoring_interval_seconds: 60
    }
  end

  defp create_default_environment_policy do
    %{
      allowed_env_vars: ["PATH", "HOME", "USER", "SHELL"],
      blocked_env_vars: ["SECRET", "PASSWORD", "TOKEN"],
      sandbox_enabled: true,
      isolation_level: :standard
    }
  end

  defp validate_config_structure(config) do
    # Validate the overall structure of the configuration
    required_fields = [:command_policies, :file_access_policies, :network_policies]

    missing_fields = Enum.filter(required_fields, fn field ->
      not Map.has_key?(config, field)
    end)

    if length(missing_fields) > 0 do
      {:error, "Missing required fields: #{inspect(missing_fields)}"}
    else
      {:ok, config}
    end
  end

  defp validate_policy(area, policy) do
    # Validate policy structure based on area
    case area do
      :command_policies ->
        validate_command_policy(policy)

      :file_access_policies ->
        validate_file_policy(policy)

      :network_policies ->
        validate_network_policy(policy)

      _ ->
        {:ok, policy}
    end
  end

  defp validate_command_policy(policy) do
    cond do
      not is_list(policy.allowed_commands) ->
        {:error, "allowed_commands must be a list"}

      not is_list(policy.blocked_commands) ->
        {:error, "blocked_commands must be a list"}

      true ->
        {:ok, policy}
    end
  end

  defp validate_file_policy(policy) do
    cond do
      not is_list(policy.allowed_paths) ->
        {:error, "allowed_paths must be a list"}

      not is_list(policy.blocked_paths) ->
        {:error, "blocked_paths must be a list"}

      true ->
        {:ok, policy}
    end
  end

  defp validate_network_policy(policy) do
    cond do
      not is_list(policy.allowed_ports) ->
        {:error, "allowed_ports must be a list"}

      not is_list(policy.blocked_ports) ->
        {:error, "blocked_ports must be a list"}

      true ->
        {:ok, policy}
    end
  end

  defp get_policy_from_config(config, area) do
    Map.get(config, area)
  end

  defp update_policy_in_config(config, area, policy) do
    Map.put(config, area, policy)
  end
end
