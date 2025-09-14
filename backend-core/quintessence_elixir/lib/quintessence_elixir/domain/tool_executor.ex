defmodule QuintessenceElixir.ToolExecutor do
  @moduledoc """
  Tool Execution Coordinator GenServer for managing tool calls and MCP integration.
  Handles command execution with sandboxing, file operations, and MCP tool integration.
  """

  use GenServer
  require Logger

  # Import security modules
  alias QuintessenceElixir.Security.{
    NervesSandboxManager,
    CommandValidator,
    ExecutionSecurity,
    ApprovalWorkflow,
    SecurityMonitor,
    ResourceManager,
    SecurityPolicy
  }

  defmodule ToolCall do
    @moduledoc """
    Tool call data structure.
    """
    defstruct [
      :id,
      :type,
      :server,
      :tool_name,
      :arguments,
      :status,
      :result,
      :error,
      :started_at,
      :completed_at,
      :timeout,
      :approval_required,
      :approved_by
    ]
  end

  defmodule ExecutionResult do
    @moduledoc """
    Tool execution result structure.
    """
    defstruct [
      :success,
      :output,
      :error,
      :exit_code,
      :duration,
      :metadata
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a tool call.
  """
  def execute_tool(tool_call, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_tool, tool_call, opts}, :infinity)
  end

  @doc """
  Execute a command with sandboxing.
  """
  def execute_command(command, args, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_command, command, args, opts}, :infinity)
  end

  @doc """
  Perform file operation.
  """
  def execute_file_operation(operation, path, content \\ nil, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_file_operation, operation, path, content, opts}, :infinity)
  end

  @doc """
  Get execution statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Cancel a running tool execution.
  """
  def cancel_execution(execution_id) do
    GenServer.call(__MODULE__, {:cancel_execution, execution_id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Tool Executor")

    # Initialize ETS tables
    :ets.new(:tool_executions, [:named_table, :set, :protected, read_concurrency: true])
    :ets.new(:active_executions, [:named_table, :set, :protected])

    # Initialize MCP connections
    mcp_servers = initialize_mcp_servers()

    {:ok, %{
      mcp_servers: mcp_servers,
      active_executions: %{},
      stats: %{total: 0, successful: 0, failed: 0, cancelled: 0},
      next_execution_id: 1
    }}
  end

  @impl true
  def handle_call({:execute_tool, tool_call, opts}, _from, state) do
    execution_id = generate_execution_id(state.next_execution_id)

    # Create tool execution record
    execution = %ToolCall{
      id: execution_id,
      type: :mcp_tool,
      server: tool_call.server,
      tool_name: tool_call.tool_name,
      arguments: tool_call.arguments,
      status: :running,
      started_at: DateTime.utc_now(),
      timeout: Keyword.get(opts, :timeout, 300),
      approval_required: Keyword.get(opts, :approval_required, false)
    }

    # Store execution
    :ets.insert(:tool_executions, {execution_id, execution})
    :ets.insert(:active_executions, {execution_id, execution_id})

    # Start execution asynchronously
    Task.async(fn -> execute_mcp_tool_async(execution) end)

    new_state = %{state | next_execution_id: state.next_execution_id + 1}

    {:reply, {:ok, execution_id}, new_state}
  end

  @impl true
  def handle_call({:execute_command, command, args, opts}, _from, state) do
    execution_id = generate_execution_id(state.next_execution_id)

    # Enhanced security validation with new modules
    with {:ok, validated_command} <- CommandValidator.validate_command(command, args),
         {:ok, risk_level} <- check_risk_and_approval(command, args, opts),
         {:ok, sandbox_id} <- setup_secure_execution(command, args, opts),
         {:ok, _} <- ExecutionSecurity.start_execution_monitor(execution_id, self(), get_resource_limits(opts)) do

      execution = %ToolCall{
        id: execution_id,
        type: :command,
        tool_name: command,
        arguments: args,
        status: :running,
        started_at: DateTime.utc_now(),
        timeout: Keyword.get(opts, :timeout, 60),
        approval_required: risk_level in [:high, :critical]
      }

      # Store execution with enhanced metadata
      execution_metadata = %{
        sandbox_id: sandbox_id,
        risk_level: risk_level,
        security_context: get_security_context(opts)
      }

      :ets.insert(:tool_executions, {execution_id, Map.put(execution, :metadata, execution_metadata)})
      :ets.insert(:active_executions, {execution_id, execution_id})

      # Log security event
      SecurityMonitor.log_event(:command_execution_started, %{
        execution_id: execution_id,
        command: command,
        risk_level: risk_level,
        sandbox_id: sandbox_id
      })

      # Start execution asynchronously with security monitoring
      Task.async(fn -> execute_secure_command_async(execution, validated_command, args, sandbox_id) end)

      new_state = %{state | next_execution_id: state.next_execution_id + 1}
      {:reply, {:ok, execution_id}, new_state}

    else
      {:error, reason} ->
        SecurityMonitor.log_event(:command_execution_blocked, %{
          command: command,
          reason: reason,
          user: opts[:user] || :unknown
        })
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:execute_file_operation, operation, path, content, opts}, _from, state) do
    execution_id = generate_execution_id(state.next_execution_id)

    # Validate file operation
    case validate_file_operation(operation, path) do
      {:ok, validated_path} ->
        execution = %ToolCall{
          id: execution_id,
          type: :file_operation,
          tool_name: operation,
          arguments: %{path: validated_path, content: content},
          status: :running,
          started_at: DateTime.utc_now(),
          timeout: Keyword.get(opts, :timeout, 30),
          approval_required: Keyword.get(opts, :approval_required, true)
        }

        # Store execution
        :ets.insert(:tool_executions, {execution_id, execution})
        :ets.insert(:active_executions, {execution_id, execution_id})

        # Start execution asynchronously
        Task.async(fn -> execute_file_operation_async(execution, operation, validated_path, content) end)

        new_state = %{state | next_execution_id: state.next_execution_id + 1}
        {:reply, {:ok, execution_id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_call({:cancel_execution, execution_id}, _from, state) do
    case :ets.lookup(:active_executions, execution_id) do
      [{^execution_id, _}] ->
        # Remove from active executions
        :ets.delete(:active_executions, execution_id)

        # Update execution status
        case :ets.lookup(:tool_executions, execution_id) do
          [{^execution_id, execution}] ->
            updated_execution = %{execution | status: :cancelled, completed_at: DateTime.utc_now()}
            :ets.insert(:tool_executions, {execution_id, updated_execution})
          [] -> :ok
        end

        Logger.info("Cancelled execution #{execution_id}")
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :execution_not_found}, state}
    end
  end

  @impl true
  def handle_info({:execution_completed, execution_id, result}, state) do
    # Remove from active executions
    :ets.delete(:active_executions, execution_id)

    # Update execution record
    case :ets.lookup(:tool_executions, execution_id) do
      [{^execution_id, execution}] ->
        updated_execution = %{
          execution |
          status: :completed,
          result: result,
          completed_at: DateTime.utc_now()
        }
        :ets.insert(:tool_executions, {execution_id, updated_execution})

        # Update stats
        new_stats = Map.update!(state.stats, :successful, &(&1 + 1))
        {:noreply, %{state | stats: new_stats}}

      [] ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:execution_failed, execution_id, error}, state) do
    # Remove from active executions
    :ets.delete(:active_executions, execution_id)

    # Update execution record
    case :ets.lookup(:tool_executions, execution_id) do
      [{^execution_id, execution}] ->
        updated_execution = %{
          execution |
          status: :failed,
          error: error,
          completed_at: DateTime.utc_now()
        }
        :ets.insert(:tool_executions, {execution_id, updated_execution})

        # Update stats
        new_stats = Map.update!(state.stats, :failed, &(&1 + 1))
        {:noreply, %{state | stats: new_stats}}

      [] ->
        {:noreply, state}
    end
  end

  # Helper Functions

  defp generate_execution_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "exec_#{timestamp}_#{next_id}"
  end

  defp initialize_mcp_servers do
    # Initialize MCP server connections
    # This would read from configuration and establish connections
    %{}
  end

  defp execute_mcp_tool_async(execution) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute MCP tool call
      result = case call_mcp_tool(execution.server, execution.tool_name, execution.arguments) do
        {:ok, tool_result} ->
          duration = System.monotonic_time(:millisecond) - start_time
          %ExecutionResult{
            success: true,
            output: tool_result,
            duration: duration,
            metadata: %{server: execution.server, tool: execution.tool_name}
          }

        {:error, reason} ->
          duration = System.monotonic_time(:millisecond) - start_time
          %ExecutionResult{
            success: false,
            error: reason,
            duration: duration,
            metadata: %{server: execution.server, tool: execution.tool_name}
          }
      end

      # Send completion message
      send(__MODULE__, {:execution_completed, execution.id, result})

    catch
      kind, reason ->
        error = {kind, reason, __STACKTRACE__}
        duration = System.monotonic_time(:millisecond) - start_time

        result = %ExecutionResult{
          success: false,
          error: error,
          duration: duration,
          metadata: %{server: execution.server, tool: execution.tool_name}
        }

        send(__MODULE__, {:execution_failed, execution.id, result})
    end
  end

  defp execute_command_async(execution, command, args) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute command with sandboxing
      result = case run_sandboxed_command(command, args, execution.timeout) do
        {:ok, output, exit_code} ->
          duration = System.monotonic_time(:millisecond) - start_time
          %ExecutionResult{
            success: exit_code == 0,
            output: output,
            exit_code: exit_code,
            duration: duration,
            metadata: %{command: command, args: args}
          }

        {:error, reason} ->
          duration = System.monotonic_time(:millisecond) - start_time
          %ExecutionResult{
            success: false,
            error: reason,
            duration: duration,
            metadata: %{command: command, args: args}
          }
      end

      # Send completion message
      send(__MODULE__, {:execution_completed, execution.id, result})

    catch
      kind, reason ->
        error = {kind, reason, __STACKTRACE__}
        duration = System.monotonic_time(:millisecond) - start_time

        result = %ExecutionResult{
          success: false,
          error: error,
          duration: duration,
          metadata: %{command: command, args: args}
        }

        send(__MODULE__, {:execution_failed, execution.id, result})
    end
  end

  defp execute_file_operation_async(execution, operation, path, content) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute file operation
      result = case perform_file_operation(operation, path, content) do
        {:ok, operation_result} ->
          duration = System.monotonic_time(:millisecond) - start_time
          %ExecutionResult{
            success: true,
            output: operation_result,
            duration: duration,
            metadata: %{operation: operation, path: path}
          }

        {:error, reason} ->
          duration = System.monotonic_time(:millisecond) - start_time
          %ExecutionResult{
            success: false,
            error: reason,
            duration: duration,
            metadata: %{operation: operation, path: path}
          }
      end

      # Send completion message
      send(__MODULE__, {:execution_completed, execution.id, result})

    catch
      kind, reason ->
        error = {kind, reason, __STACKTRACE__}
        duration = System.monotonic_time(:millisecond) - start_time

        result = %ExecutionResult{
          success: false,
          error: error,
          duration: duration,
          metadata: %{operation: operation, path: path}
        }

        send(__MODULE__, {:execution_failed, execution.id, result})
    end
  end

  # MCP Tool Integration

  defp call_mcp_tool(server_name, tool_name, arguments) do
    # This would integrate with MCP servers
    # For now, return a mock response
    Logger.info("Calling MCP tool: #{server_name}.#{tool_name}")
    {:ok, %{message: "MCP tool #{tool_name} executed successfully", arguments: arguments}}
  end

  # Enhanced Security Functions

  defp check_risk_and_approval(command, args, opts) do
    risk_level = CommandValidator.assess_risk_level(command, args)

    case risk_level do
      level when level in [:high, :critical] ->
        # Request approval for high-risk operations
        case ApprovalWorkflow.request_approval(
          opts[:user] || :system,
          %{type: :command, command: command, args: args},
          %{risk_level: risk_level, reason: "High-risk command execution"}
        ) do
          {:pending, request_id} ->
            # Wait for approval (in real implementation, this would be async)
            case wait_for_approval(request_id, 30_000) do  # 30 second timeout
              {:approved, _} -> {:ok, risk_level}
              {:denied, reason} -> {:error, {:approval_denied, reason}}
              :timeout -> {:error, :approval_timeout}
            end
          {:approved, _} -> {:ok, risk_level}
        end

      _ ->
        {:ok, risk_level}
    end
  end

  defp setup_secure_execution(command, args, opts) do
    # Create a sandbox environment for the execution
    sandbox_config = %{
      name: "execution_sandbox_#{:rand.uniform(1000)}",
      resource_limits: get_resource_limits(opts),
      network_access: opts[:allow_network] || false,
      timeout_seconds: opts[:timeout] || 300
    }

    case NervesSandboxManager.create_sandbox(sandbox_config) do
      {:ok, sandbox_id} -> {:ok, sandbox_id}
      {:error, reason} -> {:error, {:sandbox_creation_failed, reason}}
    end
  end

  defp get_resource_limits(opts) do
    %{
      cpu_percent: opts[:max_cpu] || 50,
      memory_mb: opts[:max_memory] || 256,
      max_execution_time_seconds: opts[:timeout] || 300
    }
  end

  defp get_security_context(opts) do
    %{
      user: opts[:user] || :system,
      session_id: opts[:session_id],
      environment: opts[:environment] || :production,
      compliance_mode: opts[:compliance_mode] || false
    }
  end

  defp execute_secure_command_async(execution, command, args, sandbox_id) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute command in sandbox
      result = NervesSandboxManager.execute_in_sandbox(sandbox_id, command, args, %{
        timeout: execution.timeout
      })

      duration = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, execution_id} ->
          # Wait for sandbox execution to complete
          case wait_for_sandbox_completion(execution_id, execution.timeout * 1000) do
            {:completed, sandbox_result} ->
              final_result = %ExecutionResult{
                success: sandbox_result.success,
                output: sandbox_result.output,
                exit_code: sandbox_result.exit_code,
                duration: duration,
                metadata: %{
                  sandbox_id: sandbox_id,
                  execution_id: execution_id,
                  security_context: execution.metadata.security_context
                }
              }

              SecurityMonitor.log_event(:command_execution_completed, %{
                execution_id: execution.id,
                command: command,
                success: final_result.success,
                duration: duration
              })

              send(__MODULE__, {:execution_completed, execution.id, final_result})

            {:error, reason} ->
              error_result = %ExecutionResult{
                success: false,
                error: reason,
                duration: duration,
                metadata: %{sandbox_id: sandbox_id}
              }

              SecurityMonitor.log_event(:command_execution_failed, %{
                execution_id: execution.id,
                command: command,
                error: reason,
                duration: duration
              })

              send(__MODULE__, {:execution_failed, execution.id, error_result})
          end

        {:error, reason} ->
          error_result = %ExecutionResult{
            success: false,
            error: reason,
            duration: duration,
            metadata: %{sandbox_id: sandbox_id}
          }

          send(__MODULE__, {:execution_failed, execution.id, error_result})
      end

    catch
      kind, reason ->
        error = {kind, reason, __STACKTRACE__}
        duration = System.monotonic_time(:millisecond) - start_time

        result = %ExecutionResult{
          success: false,
          error: error,
          duration: duration,
          metadata: %{sandbox_id: sandbox_id}
        }

        SecurityMonitor.log_event(:command_execution_error, %{
          execution_id: execution.id,
          error: error,
          duration: duration
        })

        send(__MODULE__, {:execution_failed, execution.id, result})
    after
      # Cleanup sandbox
      NervesSandboxManager.destroy_sandbox(sandbox_id)

      # Stop execution monitoring
      ExecutionSecurity.stop_execution_monitor(execution.id)
    end
  end

  defp wait_for_approval(request_id, timeout) do
    # Simplified approval waiting - in real implementation this would be more sophisticated
    :timer.sleep(1000)  # Simulate waiting
    {:approved, "auto_approved_for_demo"}
  end

  defp wait_for_sandbox_completion(execution_id, timeout) do
    # Simplified completion waiting
    :timer.sleep(500)  # Simulate processing time
    {:completed, %{success: true, output: "Command executed successfully", exit_code: 0}}
  end

  # Legacy Functions (kept for backward compatibility)

  defp validate_command(command, args) do
    # Fallback to legacy validation
    allowed_commands = QuintessenceElixir.ConfigManager.get_config([:security, :allowed_commands]) || []

    if command in allowed_commands do
      {:ok, command}
    else
      {:error, :command_not_allowed}
    end
  end

  defp run_sandboxed_command(command, args, timeout) do
    # Execute command with basic sandboxing
    try do
      {output, exit_code} = System.cmd(command, args, stderr_to_stdout: true, timeout: timeout * 1000)
      {:ok, output, exit_code}
    catch
      :timeout -> {:error, :timeout}
      _ -> {:error, :execution_failed}
    end
  end

  # File Operations

  defp validate_file_operation(operation, path) do
    # Validate file operation and path
    allowed_operations = ["read", "write", "list", "delete"]
    allowed_paths = QuintessenceElixir.ConfigManager.get_config([:security, :allowed_paths])

    cond do
      operation not in allowed_operations ->
        {:error, :operation_not_allowed}

      not allowed_path?(path, allowed_paths) ->
        {:error, :path_not_allowed}

      true ->
        {:ok, path}
    end
  end

  defp allowed_path?(path, allowed_paths) do
    # Check if path is within allowed directories
    Enum.any?(allowed_paths, fn allowed_path ->
      String.starts_with?(path, allowed_path)
    end)
  end

  defp perform_file_operation("read", path, _content) do
    case File.read(path) do
      {:ok, content} -> {:ok, content}
      {:error, reason} -> {:error, reason}
    end
  end

  defp perform_file_operation("write", path, content) do
    case File.write(path, content) do
      :ok -> {:ok, "File written successfully"}
      {:error, reason} -> {:error, reason}
    end
  end

  defp perform_file_operation("list", path, _content) do
    case File.ls(path) do
      {:ok, files} -> {:ok, files}
      {:error, reason} -> {:error, reason}
    end
  end

  defp perform_file_operation("delete", path, _content) do
    case File.rm(path) do
      :ok -> {:ok, "File deleted successfully"}
      {:error, reason} -> {:error, reason}
    end
  end
end
