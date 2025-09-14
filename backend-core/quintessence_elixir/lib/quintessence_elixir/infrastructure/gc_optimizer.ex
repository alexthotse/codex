defmodule QuintessenceElixir.GCOptimizer do
  @moduledoc """
  Intelligent garbage collection optimizer that implements adaptive GC strategies,
  memory pressure handling, and process-specific optimization.
  """

  use GenServer
  require Logger

  defmodule GCStats do
    @moduledoc "Garbage collection statistics"
    defstruct [
      :timestamp,
      :total_collections,
      :words_reclaimed,
      :time_spent,
      :major_collections,
      :minor_collections,
      :heap_size,
      :old_heap_size,
      :young_heap_size,
      :efficiency_ratio
    ]
  end

  defmodule ProcessGCInfo do
    @moduledoc "Per-process GC information"
    defstruct [
      :pid,
      :name,
      :gc_runs,
      :memory_before,
      :memory_after,
      :last_gc_time,
      :gc_frequency,
      :memory_pressure
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Trigger adaptive garbage collection based on system conditions.
  """
  def adaptive_gc do
    GenServer.cast(__MODULE__, :adaptive_gc)
  end

  @doc """
  Optimize GC for high-throughput scenarios.
  """
  def optimize_for_throughput do
    GenServer.cast(__MODULE__, :optimize_for_throughput)
  end

  @doc """
  Optimize GC for low-latency scenarios.
  """
  def optimize_for_latency do
    GenServer.cast(__MODULE__, :optimize_for_latency)
  end

  @doc """
  Get GC performance statistics.
  """
  def get_gc_stats do
    GenServer.call(__MODULE__, :get_gc_stats)
  end

  @doc """
  Force GC on processes with high memory pressure.
  """
  def gc_high_memory_processes do
    GenServer.cast(__MODULE__, :gc_high_memory_processes)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting GC Optimizer")

    # Initialize GC state
    state = %{
      gc_stats: [],
      process_gc_info: %{},
      optimization_mode: :balanced, # :throughput, :latency, :balanced
      last_adaptive_gc: DateTime.utc_now(),
      gc_pressure_threshold: 0.8, # 80% heap utilization
      adaptive_gc_interval: 60_000 # 1 minute
    }

    # Schedule adaptive GC
    schedule_adaptive_gc(state.adaptive_gc_interval)

    {:ok, state}
  end

  @impl true
  def handle_call(:get_gc_stats, _from, state) do
    current_stats = collect_gc_stats()
    {:reply, current_stats, state}
  end

  @impl true
  def handle_cast(:adaptive_gc, state) do
    # Analyze system conditions and perform appropriate GC
    system_memory = :erlang.memory()
    total_memory = system_memory[:total]
    process_memory = system_memory[:processes]

    # Calculate memory pressure
    memory_pressure = process_memory / max(total_memory, 1)

    # Choose GC strategy based on conditions
    cond do
      memory_pressure > 0.9 ->
        # High memory pressure - aggressive GC
        Logger.info("High memory pressure detected (#{Float.round(memory_pressure * 100, 1)}%) - performing aggressive GC")
        perform_aggressive_gc()

      memory_pressure > 0.7 ->
        # Moderate memory pressure - standard GC
        Logger.info("Moderate memory pressure detected - performing standard GC")
        perform_standard_gc()

      true ->
        # Low memory pressure - light GC
        perform_light_gc()
    end

    # Update last adaptive GC time
    new_state = %{state | last_adaptive_gc: DateTime.utc_now()}

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:optimize_for_throughput, state) do
    Logger.info("Optimizing GC for high throughput")

    # Configure Erlang VM for throughput
    # Increase heap sizes and reduce GC frequency
    configure_vm_for_throughput()

    {:noreply, %{state | optimization_mode: :throughput}}
  end

  @impl true
  def handle_cast(:optimize_for_latency, state) do
    Logger.info("Optimizing GC for low latency")

    # Configure Erlang VM for latency
    # Smaller heaps, more frequent GC
    configure_vm_for_latency()

    {:noreply, %{state | optimization_mode: :latency}}
  end

  @impl true
  def handle_cast(:gc_high_memory_processes, state) do
    # Find processes with high memory usage
    high_memory_processes = find_high_memory_processes()

    # Perform targeted GC on these processes
    Enum.each(high_memory_processes, fn {pid, memory} ->
      Logger.debug("Performing targeted GC on process #{inspect(pid)} (#{format_bytes(memory)})")
      Process.info(pid, :garbage_collect)
    end)

    {:noreply, state}
  end

  @impl true
  def handle_info(:adaptive_gc_timer, state) do
    # Trigger adaptive GC
    adaptive_gc()

    # Schedule next adaptive GC
    schedule_adaptive_gc(state.adaptive_gc_interval)

    {:noreply, state}
  end

  # Helper Functions

  defp collect_gc_stats do
    gc_info = :erlang.statistics(:garbage_collection)
    system_info = :erlang.system_info([:heap_size, :old_heap_size, :young_heap_size])

    %GCStats{
      timestamp: DateTime.utc_now(),
      total_collections: gc_info[:number_of_gcs],
      words_reclaimed: gc_info[:words_reclaimed],
      time_spent: gc_info[:garbage_collection],
      major_collections: gc_info[:number_of_gcs] - gc_info[:minor_gcs] || 0,
      minor_collections: gc_info[:minor_gcs] || 0,
      heap_size: system_info[:heap_size],
      old_heap_size: system_info[:old_heap_size],
      young_heap_size: system_info[:young_heap_size],
      efficiency_ratio: calculate_gc_efficiency(gc_info)
    }
  end

  defp perform_aggressive_gc do
    # Full garbage collection on all processes
    :erlang.garbage_collect()

    # Also collect binaries
    :erlang.garbage_collect(:binary)

    # Force ETS table cleanup
    cleanup_ets_memory()
  end

  defp perform_standard_gc do
    # Standard garbage collection
    :erlang.garbage_collect()

    # Clean up expired cache entries
    QuintessenceElixir.CacheManager.maintenance()
  end

  defp perform_light_gc do
    # Light GC - only on processes that need it
    gc_high_memory_processes()
  end

  defp find_high_memory_processes do
    processes = :erlang.processes()

    Enum.map(processes, fn pid ->
      case Process.info(pid, :memory) do
        {:memory, memory} -> {pid, memory}
        nil -> {pid, 0}
      end
    end)
    |> Enum.filter(fn {_pid, memory} -> memory > 10_000_000 end) # > 10MB
    |> Enum.sort_by(fn {_pid, memory} -> memory end, :desc)
    |> Enum.take(10) # Top 10
  end

  defp configure_vm_for_throughput do
    # Erlang VM flags for throughput optimization
    # These would typically be set at startup, but we can try to adjust some
    try do
      # Increase minor heap size
      :erlang.system_flag(:min_heap_size, 1_000_000)
      # Reduce GC frequency
      :erlang.system_flag(:fullsweep_after, 100)
    catch
      _, _ -> Logger.warning("Could not configure VM for throughput - some flags may require startup configuration")
    end
  end

  defp configure_vm_for_latency do
    # Erlang VM flags for latency optimization
    try do
      # Smaller heap sizes for more frequent, shorter GC pauses
      :erlang.system_flag(:min_heap_size, 100_000)
      # More frequent GC
      :erlang.system_flag(:fullsweep_after, 10)
    catch
      _, _ -> Logger.warning("Could not configure VM for latency - some flags may require startup configuration")
    end
  end

  defp cleanup_ets_memory do
    # Clean up ETS table memory
    tables = :ets.all()

    Enum.each(tables, fn table ->
      try do
        # Force ETS table to release memory
        :ets.give_away(table, self(), [])
      catch
        _, _ -> :ok
      end
    end)
  end

  defp calculate_gc_efficiency(gc_info) do
    words_reclaimed = gc_info[:words_reclaimed] || 0
    collections = gc_info[:number_of_gcs] || 1

    if collections > 0 do
      words_reclaimed / collections
    else
      0
    end
  end

  defp format_bytes(bytes) do
    cond do
      bytes >= 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 2)} GB"
      bytes >= 1_000_000 -> "#{Float.round(bytes / 1_000_000, 2)} MB"
      bytes >= 1_000 -> "#{Float.round(bytes / 1_000, 2)} KB"
      true -> "#{bytes} bytes"
    end
  end

  defp schedule_adaptive_gc(interval) do
    Process.send_after(self(), :adaptive_gc_timer, interval)
  end

  @doc """
  Configure Erlang VM for optimal performance.
  Call this at application startup.
  """
  def configure_vm do
    Logger.info("Configuring Erlang VM for optimal performance")

    # Set optimal GC parameters
    configure_gc_parameters()

    # Configure scheduler settings
    configure_scheduler_settings()

    # Set memory allocation strategy
    configure_memory_strategy()
  end

  defp configure_gc_parameters do
    try do
      # Optimize GC for concurrent applications
      :erlang.system_flag(:scheduler_wall_time, true)
      :erlang.system_flag(:microstate_accounting, true)

      # Set reasonable heap sizes
      :erlang.system_flag(:min_heap_size, 500_000)  # 500KB minimum
      :erlang.system_flag(:max_heap_size, 10_000_000)  # 10MB maximum

      Logger.info("GC parameters configured for optimal performance")
    catch
      _, _ -> Logger.warning("Could not configure all GC parameters")
    end
  end

  defp configure_scheduler_settings do
    try do
      # Optimize scheduler for I/O bound applications
      schedulers = :erlang.system_info(:schedulers)
      :erlang.system_flag(:scheduler_bind_type, :processor_spread)

      Logger.info("Scheduler configured with #{schedulers} schedulers")
    catch
      _, _ -> Logger.warning("Could not configure scheduler settings")
    end
  end

  defp configure_memory_strategy do
    try do
      # Use best fit allocation strategy for reduced fragmentation
      :erlang.system_flag(:allocator, [{:sbmbcs, [strategy: :best_fit]}])

      Logger.info("Memory allocation strategy configured")
    catch
      _, _ -> Logger.warning("Could not configure memory allocation strategy")
    end
  end
end
