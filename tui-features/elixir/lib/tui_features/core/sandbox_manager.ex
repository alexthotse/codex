defmodule TUIFeatures.Core.SandboxManager do
  @moduledoc """
  Sandbox manager for controlling execution environments.

  This module manages execution environments with security policies,
  resource limits, and isolation controls for safe command execution.
  """

  use GenServer
  require Logger

  # Client API

  @doc """
  Starts the sandbox manager.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Executes a command in a sandboxed environment.
  """
  @spec execute_command([String.t()], map()) :: {:ok, map()} | {:error, term()}
  def execute_command(command, opts \\ %{}) do
    GenServer.call(__MODULE__, {:execute_command, command, opts}, 60_000)
  end

  @doc """
  Validates if a command can be executed safely.
  """
  @spec validate_command([String.t()]) :: {:ok, :safe} | {:error, term()}
  def validate_command(command) do
    GenServer.call(__MODULE__, {:validate_command, command})
  end

  @doc """
  Gets the current sandbox status.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Updates sandbox configuration.
  """
  @spec update_config(map()) :: :ok
  def update_config(config) do
    GenServer.call(__MODULE__, {:update_config, config})
  end

  @doc """
  Gets sandbox statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    default_config = %{
      max_execution_time: 30_000, # 30 seconds
      max_memory_mb: 100,
      max_cpu_percent: 50,
      allowed_commands: ["ls", "cat", "grep", "find", "head", "tail", "wc", "sort", "uniq"],
      blocked_commands: ["rm", "mv", "cp", "chmod", "chown", "sudo", "su"],
      network_access: false,
      file_system_restrictions: :workspace_only
    }

    config = Keyword.get(opts, :config, default_config)

    state = %{
      config: config,
      active_sandboxes: %{},
      sandbox_counter: 0,
      stats: %{
        total_executions: 0,
        successful_executions: 0,
        failed_executions: 0,
        blocked_commands: 0,
        avg_execution_time: 0
      },
      execution_times: [],
      security_events: []
    }

    Logger.info("SandboxManager initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:execute_command, command, opts}, _from, state) do
    case validate_command_for_execution(command, state.config) do
      {:ok, :safe} ->
        sandbox_id = generate_sandbox_id(state)
        execution_opts = Map.merge(state.config, opts)

        # Start command execution in sandbox
        case execute_in_sandbox(command, execution_opts) do
          {:ok, result} ->
            new_stats = update_execution_stats(state.stats, :success, result.execution_time)
            Logger.info("Command executed successfully in sandbox #{sandbox_id}")
            {:reply, {:ok, result}, %{state | stats: new_stats}}

          {:error, reason} ->
            new_stats = update_execution_stats(state.stats, :failure, 0)
            Logger.error("Command execution failed in sandbox #{sandbox_id}: #{inspect(reason)}")
            {:reply, {:error, reason}, %{state | stats: new_stats}}
        end

      {:error, reason} ->
        new_stats = %{state.stats | blocked_commands: state.stats.blocked_commands + 1}
        Logger.warn("Command blocked: #{inspect(command)} - #{inspect(reason)}")
        {:reply, {:error, reason}, %{state | stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:validate_command, command}, _from, state) do
    case validate_command_for_execution(command, state.config) do
      {:ok, :safe} -> {:reply, {:ok, :safe}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      active_sandboxes: map_size(state.active_sandboxes),
      config: state.config,
      security_events: length(state.security_events)
    }
    {:reply, status, state}
  end

  @impl true
  def handle_call({:update_config, new_config}, _from, state) do
    merged_config = Map.merge(state.config, new_config)
    Logger.info("Sandbox configuration updated")
    {:reply, :ok, %{state | config: merged_config}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_info({:sandbox_completed, sandbox_id, result}, state) do
    # Clean up completed sandbox
    new_active = Map.delete(state.active_sandboxes, sandbox_id)
    Logger.debug("Sandbox #{sandbox_id} completed")
    {:noreply, %{state | active_sandboxes: new_active}}
  end

  @impl true
  def handle_info({:sandbox_timeout, sandbox_id}, state) do
    # Handle sandbox timeout
    case Map.get(state.active_sandboxes, sandbox_id) do
      nil ->
        Logger.warn("Timeout for unknown sandbox: #{sandbox_id}")
        {:noreply, state}

      sandbox_info ->
        # Kill the sandbox process
        if sandbox_info.pid do
          Process.exit(sandbox_info.pid, :kill)
        end

        new_active = Map.delete(state.active_sandboxes, sandbox_id)
        security_event = %{
          type: :timeout,
          sandbox_id: sandbox_id,
          command: sandbox_info.command,
          timestamp: DateTime.utc_now()
        }
        new_events = [security_event | state.security_events] |> Enum.take(100)

        Logger.warn("Sandbox #{sandbox_id} timed out")
        {:noreply, %{state |
          active_sandboxes: new_active,
          security_events: new_events
        }}
    end
  end

  # Private functions

  defp generate_sandbox_id(state) do
    "sandbox-#{state.sandbox_counter + 1}"
  end

  defp validate_command_for_execution(command, config) do
    cond do
      # Check if command is explicitly blocked
      command_blocked?(command, config) ->
        {:error, :command_blocked}

      # Check if command is allowed
      not command_allowed?(command, config) ->
        {:error, :command_not_allowed}

      # Check command arguments for dangerous patterns
      dangerous_arguments?(command) ->
        {:error, :dangerous_arguments}

      # All checks passed
      true ->
        {:ok, :safe}
    end
  end

  defp command_blocked?(command, config) do
    blocked_commands = Map.get(config, :blocked_commands, [])
    command_name = List.first(command)

    Enum.any?(blocked_commands, fn blocked ->
      String.contains?(command_name, blocked)
    end)
  end

  defp command_allowed?(command, config) do
    allowed_commands = Map.get(config, :allowed_commands, [])
    command_name = List.first(command)

    # If no allowlist is specified, allow all non-blocked commands
    if allowed_commands == [] do
      true
    else
      Enum.any?(allowed_commands, fn allowed ->
        String.contains?(command_name, allowed)
      end)
    end
  end

  defp dangerous_arguments?(command) do
    # Check for dangerous argument patterns
    dangerous_patterns = [
      ~r/\.\./,  # Directory traversal
      ~r/\/etc/, # System files
      ~r/\/home/, # User directories
      ~r/\*.*/,  # Wildcards that could be dangerous
      ~r/rm\s+-rf/, # Dangerous rm commands
      ~r/sudo/, # Privilege escalation
      ~r/\|/,   # Pipes that could be chained
      ~r/`/,    # Command substitution
      ~r/\$/,   # Variable expansion
    ]

    command_string = Enum.join(command, " ")

    Enum.any?(dangerous_patterns, fn pattern ->
      Regex.match?(pattern, command_string)
    end)
  end

  defp execute_in_sandbox(command, opts) do
    # In a real implementation, this would:
    # 1. Create an isolated process or container
    # 2. Set up resource limits
    # 3. Execute the command with restrictions
    # 4. Monitor execution and collect results

    # For now, simulate sandboxed execution
    start_time = System.monotonic_time(:millisecond)

    try do
      # Simulate command execution
      {output, exit_code} = case simulate_command_execution(command) do
        {:ok, result} -> {result, 0}
        {:error, error} -> {error, 1}
      end

      execution_time = System.monotonic_time(:millisecond) - start_time

      result = %{
        output: output,
        exit_code: exit_code,
        execution_time: execution_time,
        resource_usage: %{
          memory_mb: :rand.uniform(50),
          cpu_percent: :rand.uniform(30)
        }
      }

      {:ok, result}
    rescue
      e ->
        execution_time = System.monotonic_time(:millisecond) - start_time
        {:error, {:execution_failed, e, execution_time}}
    end
  end

  defp simulate_command_execution(command) do
    # Simulate command execution for testing
    command_name = List.first(command)

    case command_name do
      "ls" ->
        {:ok, "file1.txt\nfile2.txt\ndirectory1/\n"}

      "cat" ->
        case Enum.at(command, 1) do
          nil -> {:error, "cat: missing file operand"}
          "file1.txt" -> {:ok, "This is the content of file1.txt\n"}
          "file2.txt" -> {:ok, "This is the content of file2.txt\n"}
          _ -> {:error, "cat: #{Enum.at(command, 1)}: No such file or directory"}
        end

      "grep" ->
        {:ok, "matching line 1\nmatching line 2\n"}

      _ ->
        {:error, "#{command_name}: command not found"}
    end
  end

  defp update_execution_stats(stats, result, execution_time) do
    new_times = if execution_time > 0 do
      [execution_time | stats.execution_times] |> Enum.take(100)
    else
      stats.execution_times
    end

    avg_time = if new_times != [] do
      Enum.sum(new_times) / length(new_times)
    else
      0
    end

    %{
      stats |
      total_executions: stats.total_executions + 1,
      successful_executions: stats.successful_executions + if(result == :success, do: 1, else: 0),
      failed_executions: stats.failed_executions + if(result == :failure, do: 1, else: 0),
      avg_execution_time: avg_time,
      execution_times: new_times
    }
  end

  # Security monitoring functions

  defmodule SecurityMonitor do
    @moduledoc """
    Security monitoring utilities for the sandbox manager.
    """

    @doc """
    Logs a security event.
    """
    @spec log_event(atom(), map()) :: :ok
    def log_event(event_type, details) do
      event = %{
        type: event_type,
        details: details,
        timestamp: DateTime.utc_now(),
        severity: severity_level(event_type)
      }

      Logger.warn("Security event: #{event_type} - #{inspect(details)}")
      # In a real implementation, this would persist to a security log
      :ok
    end

    @doc """
    Checks if a command violates security policies.
    """
    @spec check_security_violation([String.t()], map()) :: {:ok, :safe} | {:error, atom()}
    def check_security_violation(command, config) do
      cond do
        contains_shell_metacharacters?(command) ->
          log_event(:shell_metacharacters, %{command: command})
          {:error, :shell_metacharacters}

        attempts_privilege_escalation?(command) ->
          log_event(:privilege_escalation, %{command: command})
          {:error, :privilege_escalation}

        accesses_restricted_paths?(command, config) ->
          log_event(:restricted_path_access, %{command: command})
          {:error, :restricted_path_access}

        true ->
          {:ok, :safe}
      end
    end

    defp contains_shell_metacharacters?(command) do
      metacharacters = [";", "&", "|", "`", "$(", "${", ">", "<", ">>", "<<"]
      command_string = Enum.join(command, " ")

      Enum.any?(metacharacters, fn char ->
        String.contains?(command_string, char)
      end)
    end

    defp attempts_privilege_escalation?(command) do
      privilege_commands = ["sudo", "su", "doas", "runas", "pkexec"]
      command_name = List.first(command)

      command_name in privilege_commands
    end

    defp accesses_restricted_paths?(command, config) do
      restricted_paths = Map.get(config, :restricted_paths, ["/etc", "/home", "/root", "/var"])
      command_string = Enum.join(command, " ")

      Enum.any?(restricted_paths, fn path ->
        String.contains?(command_string, path)
      end)
    end

    defp severity_level(event_type) do
      case event_type do
        :shell_metacharacters -> :high
        :privilege_escalation -> :critical
        :restricted_path_access -> :medium
        _ -> :low
      end
    end
  end
end
