defmodule QuintessenceElixir.Security.ResourceManager do
  @moduledoc """
  Resource Management system for tracking and controlling memory, CPU, disk, and network usage.
  Provides real-time monitoring and enforcement of resource limits.
  """

  use GenServer
  require Logger
  alias QuintessenceElixir.Security.SecurityMonitor

  defmodule ResourceLimits do
    @moduledoc """
    Resource limit configuration.
    """
    defstruct [
      :cpu_percent,
      :memory_mb,
      :disk_mb,
      :network_bandwidth_kbps,
      :max_processes,
      :max_file_descriptors,
      :max_open_files
    ]
  end

  defmodule ResourceUsage do
    @moduledoc """
    Current resource usage metrics.
    """
    defstruct [
      :timestamp,
      :cpu_percent,
      :memory_mb,
      :disk_used_mb,
      :network_rx_kbps,
      :network_tx_kbps,
      :process_count,
      :file_descriptors,
      :open_files
    ]
  end

  defmodule ExecutionResourceTracker do
    @moduledoc """
    Resource tracking for individual executions.
    """
    defstruct [
      :execution_id,
      :start_usage,
      :current_usage,
      :peak_usage,
      :limits,
      :violations
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start monitoring system resources.
  """
  def start_monitoring do
    GenServer.call(__MODULE__, :start_monitoring)
  end

  @doc """
  Get current system resource usage.
  """
  def get_system_usage do
    GenServer.call(__MODULE__, :get_system_usage)
  end

  @doc """
  Check if resource availability meets requirements.
  """
  def check_resource_availability(limits) do
    GenServer.call(__MODULE__, {:check_availability, limits})
  end

  @doc """
  Start tracking resources for an execution.
  """
  def start_execution_monitoring(execution_id, limits) do
    GenServer.call(__MODULE__, {:start_execution_tracking, execution_id, limits})
  end

  @doc """
  Stop tracking resources for an execution.
  """
  def stop_execution_monitoring(execution_id) do
    GenServer.call(__MODULE__, {:stop_execution_tracking, execution_id})
  end

  @doc """
  Get resource usage for a specific execution.
  """
  def get_execution_resource_usage(execution_id) do
    GenServer.call(__MODULE__, {:get_execution_usage, execution_id})
  end

  @doc """
  Get resource usage history.
  """
  def get_usage_history(hours \\ 1) do
    GenServer.call(__MODULE__, {:get_usage_history, hours})
  end

  @doc """
  Set resource limits dynamically.
  """
  def set_resource_limits(limits) do
    GenServer.call(__MODULE__, {:set_limits, limits})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Resource Manager")

    # Initialize ETS tables
    :ets.new(:resource_usage_history, [:named_table, :ordered_set, :protected])
    :ets.new(:execution_trackers, [:named_table, :set, :protected])

    # Default resource limits
    default_limits = %ResourceLimits{
      cpu_percent: 80,
      memory_mb: 1024,
      disk_mb: 10_000,
      network_bandwidth_kbps: 10_000,
      max_processes: 100,
      max_file_descriptors: 1024,
      max_open_files: 1000
    }

    {:ok, %{
      monitoring_active: false,
      current_limits: default_limits,
      usage_history: [],
      execution_trackers: %{},
      monitoring_timer: nil
    }}
  end

  @impl true
  def handle_call(:start_monitoring, _from, state) do
    if state.monitoring_active do
      {:reply, {:error, :already_monitoring}, state}
    else
      # Start periodic resource monitoring
      {:ok, timer} = :timer.send_interval(5000, :collect_resource_usage)  # Every 5 seconds

      Logger.info("Started resource monitoring")
      {:reply, :ok, %{state | monitoring_active: true, monitoring_timer: timer}}
    end
  end

  @impl true
  def handle_call(:get_system_usage, _from, state) do
    usage = collect_current_usage()
    {:reply, {:ok, usage}, state}
  end

  @impl true
  def handle_call({:check_availability, limits}, _from, state) do
    current_usage = collect_current_usage()

    available = %{
      cpu_available: state.current_limits.cpu_percent - current_usage.cpu_percent,
      memory_available: state.current_limits.memory_mb - current_usage.memory_mb,
      disk_available: state.current_limits.disk_mb - current_usage.disk_used_mb,
      network_available: state.current_limits.network_bandwidth_kbps - max(current_usage.network_rx_kbps, current_usage.network_tx_kbps)
    }

    sufficient = cond do
      limits.cpu_percent && available.cpu_available < limits.cpu_percent -> false
      limits.memory_mb && available.memory_available < limits.memory_mb -> false
      limits.disk_mb && available.disk_available < limits.disk_mb -> false
      limits.network_bandwidth_kbps && available.network_available < limits.network_bandwidth_kbps -> false
      true -> true
    end

    if sufficient do
      {:reply, {:ok, available}, state}
    else
      SecurityMonitor.log_event(:insufficient_resources, %{requested: limits, available: available})
      {:reply, {:error, :insufficient_resources}, state}
    end
  end

  @impl true
  def handle_call({:start_execution_tracking, execution_id, limits}, _from, state) do
    start_usage = collect_current_usage()

    tracker = %ExecutionResourceTracker{
      execution_id: execution_id,
      start_usage: start_usage,
      current_usage: start_usage,
      peak_usage: start_usage,
      limits: limits,
      violations: []
    }

    :ets.insert(:execution_trackers, {execution_id, tracker})

    Logger.info("Started resource tracking for execution #{execution_id}")
    {:reply, {:ok, execution_id}, state}
  end

  @impl true
  def handle_call({:stop_execution_tracking, execution_id}, _from, state) do
    case :ets.lookup(:execution_trackers, execution_id) do
      [{^execution_id, tracker}] ->
        final_usage = collect_current_usage()

        # Calculate resource consumption
        consumption = %{
          cpu_used: final_usage.cpu_percent - tracker.start_usage.cpu_percent,
          memory_used: final_usage.memory_mb - tracker.start_usage.memory_mb,
          duration_seconds: DateTime.diff(DateTime.utc_now(), tracker.start_usage.timestamp)
        }

        :ets.delete(:execution_trackers, execution_id)

        Logger.info("Stopped resource tracking for execution #{execution_id}")
        {:reply, {:ok, consumption}, state}

      [] ->
        {:reply, {:error, :tracker_not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_execution_usage, execution_id}, _from, state) do
    case :ets.lookup(:execution_trackers, execution_id) do
      [{^execution_id, tracker}] ->
        {:reply, {:ok, tracker}, state}
      [] ->
        {:reply, {:error, :tracker_not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_usage_history, hours}, _from, state) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -hours, :hour)

    history = :ets.match(:resource_usage_history, {:"$1", :"$2"})
    recent_history = history
      |> Enum.filter(fn {timestamp, _} -> DateTime.compare(timestamp, cutoff_time) == :gt end)
      |> Enum.sort_by(fn {timestamp, _} -> timestamp end, &>=/2)
      |> Enum.map(fn {_, usage} -> usage end)

    {:reply, {:ok, recent_history}, state}
  end

  @impl true
  def handle_call({:set_limits, limits}, _from, state) do
    Logger.info("Updated resource limits: #{inspect(limits)}")
    {:reply, :ok, %{state | current_limits: limits}}
  end

  @impl true
  def handle_info(:collect_resource_usage, state) do
    usage = collect_current_usage()

    # Store in history
    :ets.insert(:resource_usage_history, {usage.timestamp, usage})

    # Update execution trackers
    update_execution_trackers(usage)

    # Check for system resource alerts
    check_system_resource_alerts(usage, state.current_limits)

    # Keep only recent history (last 24 hours)
    cleanup_old_history()

    {:noreply, state}
  end

  # Helper Functions

  defp collect_current_usage do
    # Collect actual system resource usage
    # In a real implementation, this would use system monitoring tools
    # For now, return simulated data
    %ResourceUsage{
      timestamp: DateTime.utc_now(),
      cpu_percent: :rand.uniform(100),
      memory_mb: 512 + :rand.uniform(512),
      disk_used_mb: 1000 + :rand.uniform(9000),
      network_rx_kbps: :rand.uniform(5000),
      network_tx_kbps: :rand.uniform(5000),
      process_count: 50 + :rand.uniform(50),
      file_descriptors: 100 + :rand.uniform(900),
      open_files: 200 + :rand.uniform(800)
    }
  end

  defp update_execution_trackers(current_usage) do
    trackers = :ets.match(:execution_trackers, {:"$1", :"$2"})

    Enum.each(trackers, fn [{execution_id, tracker}] ->
      # Update current usage
      updated_tracker = %{tracker | current_usage: current_usage}

      # Update peak usage
      peak_usage = %ResourceUsage{
        timestamp: current_usage.timestamp,
        cpu_percent: max(tracker.peak_usage.cpu_percent, current_usage.cpu_percent),
        memory_mb: max(tracker.peak_usage.memory_mb, current_usage.memory_mb),
        disk_used_mb: max(tracker.peak_usage.disk_used_mb, current_usage.disk_used_mb),
        network_rx_kbps: max(tracker.peak_usage.network_rx_kbps, current_usage.network_rx_kbps),
        network_tx_kbps: max(tracker.peak_usage.network_tx_kbps, current_usage.network_tx_kbps),
        process_count: max(tracker.peak_usage.process_count, current_usage.process_count),
        file_descriptors: max(tracker.peak_usage.file_descriptors, current_usage.file_descriptors),
        open_files: max(tracker.peak_usage.open_files, current_usage.open_files)
      }

      updated_tracker = %{updated_tracker | peak_usage: peak_usage}

      # Check for limit violations
      violations = check_execution_limit_violations(updated_tracker)
      updated_tracker = %{updated_tracker | violations: tracker.violations ++ violations}

      :ets.insert(:execution_trackers, {execution_id, updated_tracker})

      # Alert on violations
      if length(violations) > 0 do
        SecurityMonitor.log_event(:execution_resource_violation, %{
          execution_id: execution_id,
          violations: violations,
          current_usage: current_usage
        })
      end
    end)
  end

  defp check_execution_limit_violations(tracker) do
    violations = []

    limits = tracker.limits
    usage = tracker.current_usage

    if limits.cpu_percent && usage.cpu_percent > limits.cpu_percent do
      violations = [:cpu_limit_exceeded | violations]
    end

    if limits.memory_mb && usage.memory_mb > limits.memory_mb do
      violations = [:memory_limit_exceeded | violations]
    end

    if limits.network_bandwidth_kbps &&
       (usage.network_rx_kbps > limits.network_bandwidth_kbps ||
        usage.network_tx_kbps > limits.network_bandwidth_kbps) do
      violations = [:network_limit_exceeded | violations]
    end

    violations
  end

  defp check_system_resource_alerts(usage, limits) do
    alerts = []

    if usage.cpu_percent > limits.cpu_percent * 0.9 do
      alerts = [:high_cpu_usage | alerts]
    end

    if usage.memory_mb > limits.memory_mb * 0.9 do
      alerts = [:high_memory_usage | alerts]
    end

    if usage.disk_used_mb > limits.disk_mb * 0.9 do
      alerts = [:high_disk_usage | alerts]
    end

    if length(alerts) > 0 do
      SecurityMonitor.log_event(:system_resource_alert, %{
        alerts: alerts,
        current_usage: usage,
        limits: limits
      })
    end
  end

  defp cleanup_old_history do
    cutoff_time = DateTime.add(DateTime.utc_now(), -24, :hour)

    old_entries = :ets.match(:resource_usage_history, {:"$1", :"$2"})
    |> Enum.filter(fn {timestamp, _} -> DateTime.compare(timestamp, cutoff_time) == :lt end)

    Enum.each(old_entries, fn {timestamp, _} ->
      :ets.delete(:resource_usage_history, timestamp)
    end)
  end

  # System monitoring functions (would be implemented with actual system tools)

  def get_cpu_usage do
    # Implementation would use :erlang.system_info or external tools
    {:ok, :rand.uniform(100)}
  end

  def get_memory_usage do
    # Implementation would use :erlang.memory or external tools
    {:ok, 512 + :rand.uniform(512)}
  end

  def get_disk_usage do
    # Implementation would use System.cmd or external tools
    {:ok, 1000 + :rand.uniform(9000)}
  end

  def get_network_usage do
    # Implementation would use external monitoring tools
    {:ok, %{rx: :rand.uniform(5000), tx: :rand.uniform(5000)}}
  end

  def get_process_count do
    # Implementation would use System.cmd or :erlang.system_info
    {:ok, 50 + :rand.uniform(50)}
  end
end
