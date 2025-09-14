defmodule QuintessenceElixir.MetricsCollector do
  @moduledoc """
  Metrics Collector GenServer for performance monitoring and metrics collection.
  Tracks system performance, response times, error rates, and resource usage.
  """

  use GenServer
  require Logger

  defmodule Metric do
    @moduledoc """
    Metric data structure.
    """
    defstruct [
      :name,
      :type,
      :value,
      :timestamp,
      :tags,
      :metadata
    ]
  end

  defmodule PerformanceStats do
    @moduledoc """
    Performance statistics structure.
    """
    defstruct [
      :response_times,
      :error_rates,
      :throughput,
      :resource_usage,
      :queue_lengths
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record a metric.
  """
  def record_metric(name, type, value, tags \\ %{}, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_metric, name, type, value, tags, metadata})
  end

  @doc """
  Record response time for an operation.
  """
  def record_response_time(operation, duration_ms, tags \\ %{}) do
    record_metric("#{operation}.response_time", :histogram, duration_ms, tags)
  end

  @doc """
  Record error occurrence.
  """
  def record_error(operation, error_type, tags \\ %{}) do
    record_metric("#{operation}.error", :counter, 1, Map.put(tags, :error_type, error_type))
  end

  @doc """
  Record operation throughput.
  """
  def record_throughput(operation, count, tags \\ %{}) do
    record_metric("#{operation}.throughput", :counter, count, tags)
  end

  @doc """
  Get current performance statistics.
  """
  def get_performance_stats do
    GenServer.call(__MODULE__, :get_performance_stats)
  end

  @doc """
  Get metrics for a specific time range.
  """
  def get_metrics(time_range_seconds \\ 300) do
    GenServer.call(__MODULE__, {:get_metrics, time_range_seconds})
  end

  @doc """
  Export metrics in Prometheus format.
  """
  def export_prometheus do
    GenServer.call(__MODULE__, :export_prometheus)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Metrics Collector")

    # Initialize ETS tables for metrics storage
    :ets.new(:metrics, [:named_table, :ordered_set, :protected])
    :ets.new(:performance_stats, [:named_table, :set, :protected])

    # Initialize performance tracking
    initialize_performance_tracking()

    # Schedule metrics collection
    Process.send_after(self(), :collect_system_metrics, 10_000)  # Every 10 seconds
    Process.send_after(self(), :cleanup_old_metrics, 300_000)    # Every 5 minutes

    {:ok, %{
      metrics_count: 0,
      last_collection: DateTime.utc_now(),
      performance_stats: %PerformanceStats{}
    }}
  end

  @impl true
  def handle_cast({:record_metric, name, type, value, tags, metadata}, state) do
    metric = %Metric{
      name: name,
      type: type,
      value: value,
      timestamp: DateTime.utc_now(),
      tags: tags,
      metadata: metadata
    }

    # Store metric
    key = {metric.timestamp, make_ref()}
    :ets.insert(:metrics, {key, metric})

    # Update performance stats
    updated_stats = update_performance_stats(state.performance_stats, metric)

    new_state = %{
      state |
      metrics_count: state.metrics_count + 1,
      performance_stats: updated_stats
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_call(:get_performance_stats, _from, state) do
    # Collect current system metrics
    current_stats = collect_current_system_stats()

    # Merge with stored stats
    combined_stats = merge_performance_stats(state.performance_stats, current_stats)

    {:reply, combined_stats, state}
  end

  @impl true
  def handle_call({:get_metrics, time_range_seconds}, _from, state) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -time_range_seconds, :second)

    # Query metrics within time range
    metrics = :ets.select(:metrics, [
      {{{:"$1", :"$2"}, :"$3"}, [
        {:>, :"$1", {:const, cutoff_time}}
      ], [:"$3"]}
    ])

    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:export_prometheus, _from, state) do
    prometheus_output = generate_prometheus_output()
    {:reply, prometheus_output, state}
  end

  @impl true
  def handle_info(:collect_system_metrics, state) do
    # Collect system-level metrics
    collect_system_metrics()

    # Schedule next collection
    Process.send_after(self(), :collect_system_metrics, 10_000)

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_old_metrics, state) do
    # Remove metrics older than retention period
    retention_seconds = QuintessenceElixir.ConfigManager.get_config([:metrics, :retention_seconds]) || 3600
    cutoff_time = DateTime.add(DateTime.utc_now(), -retention_seconds, :second)

    # Delete old metrics
    deleted_count = :ets.select_delete(:metrics, [
      {{{:"$1", :"$2"}, :_}, [
        {:<, :"$1", {:const, cutoff_time}}
      ], [true]}
    ])

    if deleted_count > 0 do
      Logger.debug("Cleaned up #{deleted_count} old metrics")
    end

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_old_metrics, 300_000)

    {:noreply, state}
  end

  # Helper Functions

  defp initialize_performance_tracking do
    # Initialize performance stats structure
    initial_stats = %PerformanceStats{
      response_times: %{},
      error_rates: %{},
      throughput: %{},
      resource_usage: %{},
      queue_lengths: %{}
    }

    :ets.insert(:performance_stats, {:current, initial_stats})
  end

  defp update_performance_stats(stats, metric) do
    cond do
      String.ends_with?(metric.name, ".response_time") ->
        operation = String.replace_suffix(metric.name, ".response_time", "")
        update_response_time(stats, operation, metric.value)

      String.ends_with?(metric.name, ".error") ->
        operation = String.replace_suffix(metric.name, ".error", "")
        update_error_rate(stats, operation, metric.value)

      String.ends_with?(metric.name, ".throughput") ->
        operation = String.replace_suffix(metric.name, ".throughput", "")
        update_throughput(stats, operation, metric.value)

      true ->
        stats
    end
  end

  defp update_response_time(stats, operation, duration) do
    current_times = Map.get(stats.response_times, operation, [])
    updated_times = [duration | current_times] |> Enum.take(100)  # Keep last 100 measurements

    updated_response_times = Map.put(stats.response_times, operation, updated_times)
    %{stats | response_times: updated_response_times}
  end

  defp update_error_rate(stats, operation, count) do
    current_errors = Map.get(stats.error_rates, operation, 0)
    updated_errors = current_errors + count

    updated_error_rates = Map.put(stats.error_rates, operation, updated_errors)
    %{stats | error_rates: updated_error_rates}
  end

  defp update_throughput(stats, operation, count) do
    current_throughput = Map.get(stats.throughput, operation, 0)
    updated_throughput = current_throughput + count

    updated_throughputs = Map.put(stats.throughput, operation, updated_throughput)
    %{stats | throughput: updated_throughputs}
  end

  defp collect_current_system_stats do
    %{
      memory_usage: get_memory_usage(),
      process_count: get_process_count(),
      ets_table_sizes: get_ets_table_sizes(),
      system_load: get_system_load()
    }
  end

  defp collect_system_metrics do
    # Memory usage
    memory_kb = get_memory_usage()
    record_metric("system.memory_usage", :gauge, memory_kb, %{unit: "KB"})

    # Process count
    process_count = get_process_count()
    record_metric("system.process_count", :gauge, process_count)

    # ETS table sizes
    get_ets_table_sizes()
    |> Enum.each(fn {table, size} ->
      record_metric("ets.#{table}.size", :gauge, size)
    end)

    # Queue lengths
    get_queue_lengths()
    |> Enum.each(fn {queue, length} ->
      record_metric("queue.#{queue}.length", :gauge, length)
    end)
  end

  defp get_memory_usage do
    # Get Erlang VM memory usage in KB
    memory_info = :erlang.memory()
    total_memory = memory_info[:total] || 0
    div(total_memory, 1024)
  end

  defp get_process_count do
    length(:erlang.processes())
  end

  defp get_ets_table_sizes do
    # Get sizes of relevant ETS tables
    tables = [:sessions, :tasks, :turns, :connections, :metrics]

    Enum.map(tables, fn table ->
      try do
        size = :ets.info(table, :size) || 0
        {table, size}
      catch
        _ -> {table, 0}
      end
    end)
    |> Map.new()
  end

  defp get_queue_lengths do
    # Get lengths of task queues
    %{
      task_queue: get_task_queue_length(),
      active_tasks: get_active_task_count()
    }
  end

  defp get_task_queue_length do
    try do
      :ets.info(:task_queue, :size) || 0
    catch
      _ -> 0
    end
  end

  defp get_active_task_count do
    try do
      :ets.info(:active_executions, :size) || 0
    catch
      _ -> 0
    end
  end

  defp get_system_load do
    # Get system load average (simplified)
    try do
      {load_avg, _} = System.cmd("uptime", [])
      # Parse load average from uptime output
      case Regex.run(~r/load average: ([0-9.]+)/, load_avg) do
        [_, load] -> String.to_float(load)
        _ -> 0.0
      end
    catch
      _ -> 0.0
    end
  end

  defp merge_performance_stats(stored_stats, current_stats) do
    # Merge stored performance stats with current system stats
    %{stored_stats |
      resource_usage: current_stats,
      queue_lengths: get_queue_lengths()
    }
  end

  defp generate_prometheus_output do
    # Generate Prometheus-compatible metrics output
    metrics = :ets.tab2list(:metrics)

    # Group metrics by name
    grouped_metrics = Enum.group_by(metrics, fn {_key, metric} -> metric.name end)

    # Generate Prometheus format
    Enum.map(grouped_metrics, fn {name, metric_list} ->
      generate_prometheus_metric(name, metric_list)
    end)
    |> Enum.join("\n\n")
  end

  defp generate_prometheus_metric(name, metrics) do
    # Convert metric name to Prometheus format
    prometheus_name = String.replace(name, ~r/[^a-zA-Z0-9_]/, "_")

    # Get the most recent metric
    {_key, latest_metric} = Enum.max_by(metrics, fn {_key, m} -> m.timestamp end)

    # Generate HELP and TYPE comments
    help_comment = "# HELP #{prometheus_name} #{name}"
    type_comment = "# TYPE #{prometheus_name} #{metric_type_to_prometheus(latest_metric.type)}"

    # Generate metric line
    labels = generate_prometheus_labels(latest_metric.tags)
    metric_line = "#{prometheus_name}#{labels} #{latest_metric.value}"

    Enum.join([help_comment, type_comment, metric_line], "\n")
  end

  defp metric_type_to_prometheus(:counter), do: "counter"
  defp metric_type_to_prometheus(:gauge), do: "gauge"
  defp metric_type_to_prometheus(:histogram), do: "histogram"
  defp metric_type_to_prometheus(_), do: "gauge"

  defp generate_prometheus_labels(tags) do
    if map_size(tags) == 0 do
      ""
    else
      labels_str = Enum.map(tags, fn {key, value} ->
        "#{key}=\"#{value}\""
      end)
      |> Enum.join(",")

      "{#{labels_str}}"
    end
  end
end
