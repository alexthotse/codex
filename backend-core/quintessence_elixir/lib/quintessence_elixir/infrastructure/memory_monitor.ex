defmodule QuintessenceElixir.MemoryMonitor do
  @moduledoc """
  Memory monitoring and optimization system for detecting leaks,
  optimizing garbage collection, and managing memory usage.
  """

  use GenServer
  require Logger

  defmodule MemoryStats do
    @moduledoc "Memory statistics structure"
    defstruct [
      :timestamp,
      :total_memory,
      :process_memory,
      :atom_memory,
      :binary_memory,
      :code_memory,
      :ets_memory,
      :gc_runs,
      :gc_words_reclaimed,
      :process_count,
      :heap_size,
      :stack_size,
      :message_queue_length
    ]
  end

  defmodule LeakDetection do
    @moduledoc "Memory leak detection data"
    defstruct [
      :process_pid,
      :process_name,
      :memory_growth_rate,
      :last_memory,
      :current_memory,
      :growth_samples,
      :alert_threshold,
      :last_alert_time
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current memory statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Force garbage collection.
  """
  def force_gc do
    GenServer.cast(__MODULE__, :force_gc)
  end

  @doc """
  Get memory leak detection report.
  """
  def leak_report do
    GenServer.call(__MODULE__, :leak_report)
  end

  @doc """
  Optimize memory usage by cleaning up unused data.
  """
  def optimize_memory do
    GenServer.cast(__MODULE__, :optimize_memory)
  end

  @doc """
  Set memory alert thresholds.
  """
  def set_alert_thresholds(total_mb, process_mb) do
    GenServer.cast(__MODULE__, {:set_alert_thresholds, total_mb, process_mb})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Memory Monitor")

    # Initialize monitoring state
    state = %{
      stats_history: [],
      leak_detection: %{},
      alert_thresholds: %{total_memory: 500_000_000, process_memory: 50_000_000}, # 500MB, 50MB
      last_gc_time: DateTime.utc_now(),
      monitoring_enabled: true
    }

    # Schedule monitoring
    schedule_monitoring()

    # Schedule leak detection
    schedule_leak_detection()

    {:ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = collect_memory_stats()
    {:reply, stats, state}
  end

  @impl true
  def handle_call(:leak_report, _from, state) do
    report = generate_leak_report(state.leak_detection)
    {:reply, report, state}
  end

  @impl true
  def handle_cast(:force_gc, state) do
    Logger.info("Forcing garbage collection")

    # Force GC on all processes
    :erlang.garbage_collect()

    # Update last GC time
    new_state = %{state | last_gc_time: DateTime.utc_now()}

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:optimize_memory, state) do
    Logger.info("Optimizing memory usage")

    # Clear expired cache entries
    QuintessenceElixir.CacheManager.maintenance()

    # Force garbage collection
    :erlang.garbage_collect()

    # Clean up ETS tables if needed
    cleanup_ets_tables()

    # Optimize process heaps
    optimize_process_heaps()

    {:noreply, state}
  end

  @impl true
  def handle_cast({:set_alert_thresholds, total_mb, process_mb}, state) do
    new_thresholds = %{
      total_memory: total_mb * 1_000_000,
      process_memory: process_mb * 1_000_000
    }

    Logger.info("Updated memory alert thresholds - Total: #{total_mb}MB, Process: #{process_mb}MB")

    {:noreply, %{state | alert_thresholds: new_thresholds}}
  end

  @impl true
  def handle_info(:monitor_memory, state) do
    stats = collect_memory_stats()

    # Check for memory alerts
    state = check_memory_alerts(stats, state)

    # Store stats history (keep last 100 entries)
    new_history = [stats | state.stats_history] |> Enum.take(100)

    # Schedule next monitoring
    schedule_monitoring()

    {:noreply, %{state | stats_history: new_history}}
  end

  @impl true
  def handle_info(:detect_leaks, state) do
    # Update leak detection data
    new_leak_detection = update_leak_detection(state.leak_detection)

    # Check for memory leaks
    check_for_leaks(new_leak_detection)

    # Schedule next leak detection
    schedule_leak_detection()

    {:noreply, %{state | leak_detection: new_leak_detection}}
  end

  # Helper Functions

  defp collect_memory_stats do
    memory_info = :erlang.memory()
    gc_info = :erlang.statistics(:garbage_collection)

    %MemoryStats{
      timestamp: DateTime.utc_now(),
      total_memory: memory_info[:total],
      process_memory: memory_info[:processes],
      atom_memory: memory_info[:atom],
      binary_memory: memory_info[:binary],
      code_memory: memory_info[:code],
      ets_memory: memory_info[:ets],
      gc_runs: gc_info[:number_of_gcs],
      gc_words_reclaimed: gc_info[:words_reclaimed],
      process_count: :erlang.system_info(:process_count),
      heap_size: :erlang.system_info(:heap_size),
      stack_size: :erlang.system_info(:stack_size),
      message_queue_length: :erlang.statistics(:run_queue)
    }
  end

  defp check_memory_alerts(stats, state) do
    alerts = []

    # Check total memory
    if stats.total_memory > state.alert_thresholds.total_memory do
      alerts = ["Total memory usage (#{format_bytes(stats.total_memory)}) exceeds threshold (#{format_bytes(state.alert_thresholds.total_memory)})" | alerts]
    end

    # Check process memory
    if stats.process_memory > state.alert_thresholds.process_memory do
      alerts = ["Process memory usage (#{format_bytes(stats.process_memory)}) exceeds threshold (#{format_bytes(state.alert_thresholds.process_memory)})" | alerts]
    end

    # Check binary memory (potential for leaks)
    binary_threshold = 100_000_000 # 100MB
    if stats.binary_memory > binary_threshold do
      alerts = ["High binary memory usage (#{format_bytes(stats.binary_memory)}) - possible binary leak" | alerts]
    end

    # Log alerts
    Enum.each(alerts, fn alert ->
      Logger.warning("MEMORY ALERT: #{alert}")
    end)

    # Trigger optimization if alerts exist
    if alerts != [] do
      optimize_memory()
    end

    state
  end

  defp update_leak_detection(current_detection) do
    # Get all processes with memory info
    processes = :erlang.processes()

    Enum.reduce(processes, current_detection, fn pid, acc ->
      case Process.info(pid, [:memory, :registered_name, :message_queue_len]) do
        [memory: memory, registered_name: name, message_queue_len: queue_len] ->
          key = inspect(pid)
          existing = Map.get(acc, key)

          if existing do
            # Update existing detection data
            growth_rate = calculate_growth_rate(existing.growth_samples ++ [memory])
            new_samples = (existing.growth_samples ++ [memory]) |> Enum.take(10) # Keep last 10 samples

            %{existing |
              memory_growth_rate: growth_rate,
              last_memory: existing.current_memory,
              current_memory: memory,
              growth_samples: new_samples
            }
          else
            # Create new detection data
            %LeakDetection{
              process_pid: pid,
              process_name: name,
              memory_growth_rate: 0,
              last_memory: memory,
              current_memory: memory,
              growth_samples: [memory],
              alert_threshold: 10_000_000, # 10MB growth threshold
              last_alert_time: nil
            }
          end
        _ ->
          acc
      end
    end)
  end

  defp check_for_leaks(leak_detection) do
    Enum.each(leak_detection, fn {_key, detection} ->
      # Check for suspicious memory growth
      if detection.memory_growth_rate > detection.alert_threshold do
        # Only alert if we haven't alerted recently (avoid spam)
        should_alert = case detection.last_alert_time do
          nil -> true
          last_time ->
            DateTime.diff(DateTime.utc_now(), last_time, :second) > 300 # 5 minutes
        end

        if should_alert do
          Logger.warning("POTENTIAL MEMORY LEAK: Process #{inspect(detection.process_pid)} (#{detection.process_name}) " <>
                        "showing suspicious memory growth: #{format_bytes(detection.memory_growth_rate)}/sample")

          # Update alert time
          detection = %{detection | last_alert_time: DateTime.utc_now()}
        end
      end
    end)
  end

  defp generate_leak_report(leak_detection) do
    suspicious_processes = Enum.filter(leak_detection, fn {_key, detection} ->
      detection.memory_growth_rate > detection.alert_threshold
    end)

    %{
      total_processes_monitored: map_size(leak_detection),
      suspicious_processes: length(suspicious_processes),
      details: Enum.map(suspicious_processes, fn {_key, detection} ->
        %{
          pid: inspect(detection.process_pid),
          name: detection.process_name,
          current_memory: format_bytes(detection.current_memory),
          growth_rate: format_bytes(detection.memory_growth_rate),
          samples: length(detection.growth_samples)
        }
      end)
    }
  end

  defp cleanup_ets_tables do
    # Clean up any temporary ETS tables that might be leaking
    tables = :ets.all()

    Enum.each(tables, fn table ->
      case :ets.info(table, :name) do
        {:error, :not_found} -> :ok
        name ->
          # Check if table has too many entries (potential leak)
          size = :ets.info(table, :size)
          if size > 100_000 do
            Logger.warning("Large ETS table detected: #{inspect(name)} with #{size} entries")
          end
      end
    end)
  end

  defp optimize_process_heaps do
    # Get processes with large heaps
    large_processes = :erlang.processes()
    |> Enum.filter(fn pid ->
      case Process.info(pid, :heap_size) do
        {:heap_size, size} when size > 10_000 -> true
        _ -> false
      end
    end)

    # Force GC on large processes
    Enum.each(large_processes, fn pid ->
      try do
        Process.info(pid, :garbage_collect)
      catch
        _, _ -> :ok # Process might have died
      end
    end)
  end

  defp calculate_growth_rate(samples) when length(samples) < 2, do: 0
  defp calculate_growth_rate(samples) do
    # Calculate average growth rate over samples
    diffs = samples |> Enum.zip(tl(samples)) |> Enum.map(fn {a, b} -> b - a end)
    Enum.sum(diffs) / length(diffs)
  end

  defp format_bytes(bytes) do
    cond do
      bytes >= 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 2)} GB"
      bytes >= 1_000_000 -> "#{Float.round(bytes / 1_000_000, 2)} MB"
      bytes >= 1_000 -> "#{Float.round(bytes / 1_000, 2)} KB"
      true -> "#{bytes} bytes"
    end
  end

  defp schedule_monitoring do
    interval = Application.get_env(:quintessence_elixir, :memory_monitoring_interval, 30_000) # 30 seconds default
    Process.send_after(self(), :monitor_memory, interval)
  end

  defp schedule_leak_detection do
    interval = Application.get_env(:quintessence_elixir, :leak_detection_interval, 60_000) # 1 minute default
    Process.send_after(self(), :detect_leaks, interval)
  end
end
