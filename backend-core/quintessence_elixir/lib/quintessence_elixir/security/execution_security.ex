defmodule QuintessenceElixir.Security.ExecutionSecurity do
  @moduledoc """
  Execution Security module providing timeout management, resource limits, and secure execution controls.
  """

  use GenServer
  require Logger
  alias QuintessenceElixir.Security.{ResourceManager, SecurityMonitor}

  defmodule ExecutionLimits do
    @moduledoc """
    Resource limits for command execution.
    """
    defstruct [
      :max_cpu_percent,
      :max_memory_mb,
      :max_execution_time_seconds,
      :max_output_size_kb,
      :max_file_descriptors,
      :network_enabled,
      :allowed_network_ports
    ]
  end

  defmodule ExecutionMonitor do
    @moduledoc """
    Monitor for tracking execution progress and enforcing limits.
    """
    defstruct [
      :execution_id,
      :pid,
      :start_time,
      :limits,
      :resource_usage,
      :timeout_ref,
      :monitor_ref
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start monitoring an execution with specified limits.
  """
  def start_execution_monitor(execution_id, pid, limits) do
    GenServer.call(__MODULE__, {:start_monitor, execution_id, pid, limits})
  end

  @doc """
  Stop monitoring an execution.
  """
  def stop_execution_monitor(execution_id) do
    GenServer.call(__MODULE__, {:stop_monitor, execution_id})
  end

  @doc """
  Get current resource usage for an execution.
  """
  def get_execution_usage(execution_id) do
    GenServer.call(__MODULE__, {:get_usage, execution_id})
  end

  @doc """
  Force terminate an execution that has exceeded limits.
  """
  def terminate_execution(execution_id, reason) do
    GenServer.call(__MODULE__, {:terminate_execution, execution_id, reason})
  end

  @doc """
  Update execution limits dynamically.
  """
  def update_limits(execution_id, new_limits) do
    GenServer.call(__MODULE__, {:update_limits, execution_id, new_limits})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Execution Security Monitor")

    # Initialize ETS table for execution monitoring
    :ets.new(:execution_monitors, [:named_table, :set, :protected])

    # Start periodic resource checking
    {:ok, timer} = :timer.send_interval(1000, :check_resource_limits)

    {:ok, %{
      monitors: %{},
      timer: timer,
      next_monitor_id: 1
    }}
  end

  @impl true
  def handle_call({:start_monitor, execution_id, pid, limits}, _from, state) do
    # Create execution monitor
    monitor = %ExecutionMonitor{
      execution_id: execution_id,
      pid: pid,
      start_time: DateTime.utc_now(),
      limits: limits,
      resource_usage: %{cpu: 0, memory: 0, time_elapsed: 0},
      timeout_ref: nil,
      monitor_ref: nil
    }

    # Setup timeout if specified
    monitor = if limits.max_execution_time_seconds do
      timeout_ref = :timer.apply_after(
        limits.max_execution_time_seconds * 1000,
        __MODULE__,
        :handle_timeout,
        [execution_id]
      )
      %{monitor | timeout_ref: timeout_ref}
    else
      monitor
    end

    # Monitor the process
    monitor_ref = Process.monitor(pid)
    monitor = %{monitor | monitor_ref: monitor_ref}

    # Store monitor
    :ets.insert(:execution_monitors, {execution_id, monitor})

    Logger.info("Started monitoring execution #{execution_id}")
    SecurityMonitor.log_event(:execution_monitor_started, %{execution_id: execution_id, limits: limits})

    {:reply, {:ok, execution_id}, state}
  end

  @impl true
  def handle_call({:stop_monitor, execution_id}, _from, state) do
    case :ets.lookup(:execution_monitors, execution_id) do
      [{^execution_id, monitor}] ->
        # Cancel timeout
        if monitor.timeout_ref do
          :timer.cancel(monitor.timeout_ref)
        end

        # Remove monitor
        :ets.delete(:execution_monitors, execution_id)

        Logger.info("Stopped monitoring execution #{execution_id}")
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :monitor_not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_usage, execution_id}, _from, state) do
    case :ets.lookup(:execution_monitors, execution_id) do
      [{^execution_id, monitor}] ->
        current_usage = get_current_resource_usage(monitor.pid)
        {:reply, {:ok, current_usage}, state}

      [] ->
        {:reply, {:error, :monitor_not_found}, state}
    end
  end

  @impl true
  def handle_call({:terminate_execution, execution_id, reason}, _from, state) do
    case :ets.lookup(:execution_monitors, execution_id) do
      [{^execution_id, monitor}] ->
        # Terminate the process
        if Process.alive?(monitor.pid) do
          Process.exit(monitor.pid, :killed)
        end

        # Log termination
        SecurityMonitor.log_event(:execution_terminated, %{
          execution_id: execution_id,
          reason: reason,
          duration: DateTime.diff(DateTime.utc_now(), monitor.start_time)
        })

        # Stop monitoring
        :ets.delete(:execution_monitors, execution_id)

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :monitor_not_found}, state}
    end
  end

  @impl true
  def handle_call({:update_limits, execution_id, new_limits}, _from, state) do
    case :ets.lookup(:execution_monitors, execution_id) do
      [{^execution_id, monitor}] ->
        updated_monitor = %{monitor | limits: Map.merge(monitor.limits, new_limits)}
        :ets.insert(:execution_monitors, {execution_id, updated_monitor})

        Logger.info("Updated limits for execution #{execution_id}")
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :monitor_not_found}, state}
    end
  end

  @impl true
  def handle_info(:check_resource_limits, state) do
    # Check all active monitors for resource limit violations
    monitors = :ets.match(:execution_monitors, {:"$1", :"$2"})

    Enum.each(monitors, fn [{execution_id, monitor}] ->
      check_limits_and_act(execution_id, monitor)
    end)

    {:noreply, state}
  end

  @impl true
  def handle_info({:DOWN, monitor_ref, :process, pid, reason}, state) do
    # Find the monitor for this process
    case :ets.match(:execution_monitors, {:"$1", %{monitor_ref: monitor_ref}}) do
      [[execution_id, monitor]] ->
        # Log process termination
        SecurityMonitor.log_event(:execution_process_down, %{
          execution_id: execution_id,
          reason: reason,
          duration: DateTime.diff(DateTime.utc_now(), monitor.start_time)
        })

        # Cleanup monitor
        :ets.delete(:execution_monitors, execution_id)

      [] ->
        Logger.warn("Received DOWN message for unknown process #{inspect(pid)}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:timeout, execution_id}, state) do
    # Handle timeout
    case :ets.lookup(:execution_monitors, execution_id) do
      [{^execution_id, monitor}] ->
        Logger.warn("Execution #{execution_id} timed out")

        # Terminate the execution
        if Process.alive?(monitor.pid) do
          Process.exit(monitor.pid, :timeout)
        end

        SecurityMonitor.log_event(:execution_timeout, %{
          execution_id: execution_id,
          timeout_seconds: monitor.limits.max_execution_time_seconds
        })

        # Cleanup
        :ets.delete(:execution_monitors, execution_id)

      [] ->
        Logger.warn("Timeout received for unknown execution #{execution_id}")
    end

    {:noreply, state}
  end

  # Helper Functions

  defp check_limits_and_act(execution_id, monitor) do
    current_usage = get_current_resource_usage(monitor.pid)
    limits = monitor.limits

    violations = []

    # Check CPU limit
    if limits.max_cpu_percent && current_usage.cpu > limits.max_cpu_percent do
      violations = [:cpu_limit_exceeded | violations]
    end

    # Check memory limit
    if limits.max_memory_mb && current_usage.memory > limits.max_memory_mb * 1024 * 1024 do
      violations = [:memory_limit_exceeded | violations]
    end

    # Check execution time
    time_elapsed = DateTime.diff(DateTime.utc_now(), monitor.start_time)
    if limits.max_execution_time_seconds && time_elapsed > limits.max_execution_time_seconds do
      violations = [:time_limit_exceeded | violations]
    end

    # Take action if there are violations
    if length(violations) > 0 do
      Logger.warn("Resource limits exceeded for execution #{execution_id}: #{inspect(violations)}")

      # Terminate the execution
      if Process.alive?(monitor.pid) do
        Process.exit(monitor.pid, :resource_limit_exceeded)
      end

      SecurityMonitor.log_event(:resource_limit_exceeded, %{
        execution_id: execution_id,
        violations: violations,
        usage: current_usage
      })

      # Cleanup monitor
      :ets.delete(:execution_monitors, execution_id)
    end
  end

  defp get_current_resource_usage(pid) do
    # Get actual resource usage for the process
    # This would integrate with system monitoring tools
    # For now, return mock data
    %{
      cpu: :rand.uniform(100),
      memory: :rand.uniform(512) * 1024 * 1024,
      time_elapsed: 0
    }
  end

  # Public function for timeout handling
  def handle_timeout(execution_id) do
    send(__MODULE__, {:timeout, execution_id})
  end

  # Default limits
  def default_limits do
    %ExecutionLimits{
      max_cpu_percent: 80,
      max_memory_mb: 512,
      max_execution_time_seconds: 300,
      max_output_size_kb: 1024,
      max_file_descriptors: 1024,
      network_enabled: false,
      allowed_network_ports: []
    }
  end
end
