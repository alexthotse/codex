defmodule QuintessenceElixir.Security.CommandValidator do
  @moduledoc """
  Command Validation Engine for secure command execution.
  Provides comprehensive validation of commands, arguments, and file paths.
  """

  require Logger
  alias QuintessenceElixir.Security.SecurityMonitor

  defmodule ValidationRule do
    @moduledoc """
    Command validation rule structure.
    """
    defstruct [
      :name,
      :pattern,
      :allowed_args,
      :blocked_args,
      :required_args,
      :path_restrictions,
      :resource_limits,
      :risk_level
    ]
  end

  defmodule ValidationResult do
    @moduledoc """
    Result of command validation.
    """
    defstruct [
      :valid,
      :command,
      :sanitized_args,
      :warnings,
      :risk_assessment,
      :validation_errors
    ]
  end

  # Client API

  @doc """
  Validate a command and its arguments against security policies.
  """
  def validate_command(command, args, allowed_commands \\ nil) do
    allowed_list = allowed_commands || get_default_allowed_commands()

    case command_allowed?(command, allowed_list) do
      true ->
        validate_command_details(command, args)
      false ->
        SecurityMonitor.log_event(:command_blocked, %{command: command, reason: :not_in_allowlist})
        {:error, :command_not_allowed}
    end
  end

  @doc """
  Validate file paths for security.
  """
  def validate_file_path(path, operation \\ :read) do
    cond do
      contains_path_traversal?(path) ->
        {:error, :path_traversal_detected}

      is_system_path?(path) && operation != :read ->
        {:error, :system_path_modification_blocked}

      exceeds_path_length_limit?(path) ->
        {:error, :path_too_long}

      true ->
        {:ok, sanitize_path(path)}
    end
  end

  @doc """
  Sanitize command arguments to prevent injection attacks.
  """
  def sanitize_arguments(args) when is_list(args) do
    Enum.map(args, &sanitize_argument/1)
  end

  def sanitize_arguments(args), do: sanitize_argument(args)

  @doc """
  Assess risk level of a command execution.
  """
  def assess_risk_level(command, args) do
    risk_factors = [
      command_risk(command),
      argument_risk(args),
      path_risk(args)
    ]

    # Calculate overall risk level
    max_risk = Enum.max(risk_factors)

    cond do
      max_risk >= 8 -> :high
      max_risk >= 5 -> :medium
      max_risk >= 2 -> :low
      true -> :minimal
    end
  end

  @doc """
  Get validation rules for a specific command.
  """
  def get_command_rules(command) do
    rules = get_validation_rules()
    Map.get(rules, command, get_default_rule())
  end

  # Internal Functions

  defp validate_command_details(command, args) do
    rule = get_command_rules(command)

    validation_result = %ValidationResult{
      valid: true,
      command: command,
      sanitized_args: [],
      warnings: [],
      risk_assessment: assess_risk_level(command, args),
      validation_errors: []
    }

    # Validate arguments
    case validate_arguments(args, rule) do
      {:ok, sanitized_args} ->
        # Validate paths in arguments
        case validate_paths_in_args(sanitized_args) do
          {:ok, final_args} ->
            # Check resource limits
            case check_resource_limits(command, final_args, rule.resource_limits) do
              :ok ->
                {:ok, %{validation_result |
                  sanitized_args: final_args,
                  warnings: generate_warnings(command, final_args)
                }}

              {:error, reason} ->
                {:error, reason}
            end

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp validate_arguments(args, rule) do
    try do
      sanitized = Enum.map(args, fn arg ->
        cond do
          arg in rule.blocked_args ->
            throw({:error, :blocked_argument})

          contains_shell_injection?(arg) ->
            throw({:error, :shell_injection_detected})

          true ->
            sanitize_argument(arg)
        end
      end)

      # Check required arguments
      if rule.required_args do
        missing_args = rule.required_args -- Enum.take(args, length(rule.required_args))
        if length(missing_args) > 0 do
          throw({:error, :missing_required_arguments})
        end
      end

      {:ok, sanitized}
    catch
      {:error, reason} -> {:error, reason}
    end
  end

  defp validate_paths_in_args(args) do
    Enum.reduce_while(args, {:ok, []}, fn arg, {:ok, acc} ->
      case extract_paths_from_arg(arg) do
        [] ->
          {:cont, {:ok, [arg | acc]}}

        paths ->
          case validate_paths(paths) do
            {:ok, sanitized_paths} ->
              sanitized_arg = replace_paths_in_arg(arg, paths, sanitized_paths)
              {:cont, {:ok, [sanitized_arg | acc]}}

            {:error, reason} ->
              {:halt, {:error, reason}}
          end
      end
    end)
    |> case do
      {:ok, reversed} -> {:ok, Enum.reverse(reversed)}
      error -> error
    end
  end

  defp validate_paths(paths) do
    results = Enum.map(paths, &validate_file_path/1)

    case Enum.find(results, fn {status, _} -> status == :error end) do
      nil ->
        {:ok, Enum.map(results, fn {:ok, path} -> path end)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp check_resource_limits(_command, _args, nil), do: :ok

  defp check_resource_limits(command, args, limits) do
    # Check if command execution would exceed resource limits
    # This would integrate with ResourceManager
    :ok
  end

  defp generate_warnings(command, args) do
    warnings = []

    # Add warnings for potentially risky operations
    warnings =
      if assess_risk_level(command, args) == :high do
        ["High-risk command execution detected" | warnings]
      else
        warnings
      end

    # Add warnings for file system operations
    warnings =
      if Enum.any?(args, &String.contains?(&1, "/etc")) do
        ["System file access detected" | warnings]
      else
        warnings
      end

    warnings
  end

  # Security Checks

  defp command_allowed?(command, allowed_list) do
    Enum.any?(allowed_list, fn allowed ->
      case allowed do
        ^command -> true
        pattern when is_binary(pattern) ->
          String.match?(command, ~r/#{pattern}/)
        _ -> false
      end
    end)
  end

  defp contains_path_traversal?(path) do
    String.contains?(path, "..") or
    String.contains?(path, "\\") or
    String.match?(path, ~r/%2e%2e/i)
  end

  defp is_system_path?(path) do
    system_paths = ["/etc", "/bin", "/sbin", "/usr", "/var", "/root", "/home"]
    Enum.any?(system_paths, &String.starts_with?(path, &1))
  end

  defp exceeds_path_length_limit?(path) do
    String.length(path) > 4096
  end

  defp contains_shell_injection?(arg) do
    injection_patterns = [
      ~r/;/,
      ~r/\|/,
      ~r/`/,
      ~r/\$\(/,
      ~r/>\s*\/dev/,
      ~r/>\s*\/etc/
    ]

    Enum.any?(injection_patterns, &String.match?(arg, &1))
  end

  defp sanitize_argument(arg) when is_binary(arg) do
    # Remove or escape dangerous characters
    arg
    |> String.replace(";", "")
    |> String.replace("|", "")
    |> String.replace("`", "")
    |> String.replace("$", "")
    |> String.trim()
  end

  defp sanitize_argument(arg), do: arg

  defp sanitize_path(path) do
    # Normalize and clean the path
    path
    |> Path.expand()
    |> Path.absname()
  end

  defp extract_paths_from_arg(arg) do
    # Extract potential file paths from argument
    # This is a simplified implementation
    if String.starts_with?(arg, "/") or String.starts_with?(arg, "./") or String.starts_with?(arg, "../") do
      [arg]
    else
      []
    end
  end

  defp replace_paths_in_arg(arg, _original_paths, _sanitized_paths) do
    # Replace paths in argument with sanitized versions
    # This is a simplified implementation
    arg
  end

  # Risk Assessment

  defp command_risk(command) do
    high_risk_commands = ["rm", "dd", "mkfs", "fdisk", "chmod", "chown", "sudo", "su"]
    medium_risk_commands = ["wget", "curl", "ssh", "scp", "mount", "umount"]
    low_risk_commands = ["ls", "cat", "grep", "find", "ps", "top"]

    cond do
      command in high_risk_commands -> 8
      command in medium_risk_commands -> 5
      command in low_risk_commands -> 2
      true -> 1
    end
  end

  defp argument_risk(args) do
    risk = 0

    Enum.each(args, fn arg ->
      cond do
        String.contains?(arg, "*") -> risk + 3
        String.contains?(arg, "/etc") -> risk + 4
        String.contains?(arg, "/root") -> risk + 5
        String.contains?(arg, "--recursive") or String.contains?(arg, "-r") -> risk + 2
        true -> risk
      end
    end)

    risk
  end

  defp path_risk(args) do
    risk = 0

    Enum.each(args, fn arg ->
      cond do
        contains_path_traversal?(arg) -> risk + 10
        is_system_path?(arg) -> risk + 6
        true -> risk
      end
    end)

    risk
  end

  # Configuration

  defp get_default_allowed_commands do
    [
      "ls", "cat", "grep", "find", "ps", "top", "df", "du",
      "head", "tail", "wc", "sort", "uniq", "cut", "awk",
      "sed", "echo", "pwd", "date", "whoami", "id"
    ]
  end

  defp get_validation_rules do
    %{
      "rm" => %ValidationRule{
        name: "remove",
        blocked_args: ["-rf", "--recursive", "--force"],
        required_args: [],
        risk_level: :high
      },
      "chmod" => %ValidationRule{
        name: "change_mode",
        blocked_args: [],
        required_args: ["mode", "file"],
        risk_level: :medium
      }
    }
  end

  defp get_default_rule do
    %ValidationRule{
      name: "default",
      blocked_args: [],
      required_args: [],
      risk_level: :low
    }
  end
end
