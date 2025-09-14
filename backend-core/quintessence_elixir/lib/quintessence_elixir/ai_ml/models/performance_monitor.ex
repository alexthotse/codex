defmodule QuintessenceElixir.AI.ML.Models.PerformanceMonitor do
  @moduledoc """
  Performance monitoring system for local models.
  Tracks response times, resource usage, throughput, and provides optimization recommendations.
  """

  use GenServer
  require Logger

  defmodule Metrics do
    @moduledoc "Performance metrics structure"
    defstruct [
      :provider_type,
      :model_name,
      :request_count,
      :success_count,
      :error_count,
      :average_response_time,
      :min_response_time,
      :max_response_time,
      :p95_response_time,
      :p99_response_time,
      :throughput_rps,
      :memory_usage_mb,
      :cpu_usage_percent,
      :gpu_memory_usage_mb,
      :gpu_utilization_percent,
      :tokens_per_second,
      :cost_per_request,
      :uptime_percentage,
      :last_updated
    ]
  end

  defmodule SystemMetrics do
    @moduledoc "System-level performance metrics"
    defstruct [
      :total_memory_mb,
      :used_memory_mb,
      :available_memory_mb,
      :cpu_cores,
      :cpu_usage_percent,
      :gpu_count,
      :gpu_memory_total_mb,
      :gpu_memory_used_mb,
      :disk_usage_percent,
      :network_bandwidth_mbps,
      :timestamp
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record a request completion
  """
  def record_request(provider_type, model_name, response_time_ms, success, tokens_used \\ nil) do
    GenServer.cast(__MODULE__, {:record_request, provider_type, model_name, response_time_ms, success, tokens_used})
  end

  @doc """
  Record system metrics
  """
  def record_system_metrics(metrics) do
    GenServer.cast(__MODULE__, {:record_system_metrics, metrics})
  end

  @doc """
  Get performance metrics for a specific provider/model
  """
  def get_metrics(provider_type, model_name \\ nil) do
    GenServer.call(__MODULE__, {:get_metrics, provider_type, model_name})
  end

  @doc """
  Get all performance metrics
  """
  def get_all_metrics do
    GenServer.call(__MODULE__, :get_all_metrics)
  end

  @doc """
  Get system performance metrics
  """
  def get_system_metrics do
    GenServer.call(__MODULE__, :get_system_metrics)
  end

  @doc """
  Generate performance report
  """
  def generate_report do
    GenServer.call(__MODULE__, :generate_report)
  end

  @doc """
  Get optimization recommendations
  """
  def get_recommendations do
    GenServer.call(__MODULE__, :get_recommendations)
  end

  @doc """
  Reset all metrics
  """
  def reset_metrics do
    GenServer.call(__MODULE__, :reset_metrics)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting Performance Monitor")

    collection_interval = Keyword.get(opts, :collection_interval, 30_000)  # 30 seconds
    retention_period = Keyword.get(opts, :retention_period, 86_400_000)   # 24 hours

    state = %{
      metrics: %{},
      system_metrics: [],
      response_times: %{},
      collection_interval: collection_interval,
      retention_period: retention_period,
      start_time: DateTime.utc_now()
    }

    # Start metric collection timer
    Process.send_after(self(), :collect_system_metrics, collection_interval)

    # Start cleanup timer
    Process.send_after(self(), :cleanup_old_data, 3600_000)  # 1 hour

    {:ok, state}
  end

  @impl true
  def handle_cast({:record_request, provider_type, model_name, response_time_ms, success, tokens_used}, state) do
    key = {provider_type, model_name}

    # Update metrics
    current_metrics = Map.get(state.metrics, key, %Metrics{
      provider_type: provider_type,
      model_name: model_name,
      request_count: 0,
      success_count: 0,
      error_count: 0,
      average_response_time: 0,
      min_response_time: nil,
      max_response_time: nil,
      p95_response_time: nil,
      p99_response_time: nil,
      throughput_rps: 0,
      tokens_per_second: nil,
      last_updated: DateTime.utc_now()
    })

    # Update counters
    updated_metrics = %{
      current_metrics |
      request_count: current_metrics.request_count + 1,
      success_count: if(success, do: current_metrics.success_count + 1, else: current_metrics.success_count),
      error_count: if(!success, do: current_metrics.error_count + 1, else: current_metrics.error_count),
      last_updated: DateTime.utc_now()
    }

    # Update response time statistics
    updated_metrics = update_response_time_stats(updated_metrics, response_time_ms)

    # Update tokens per second if available
    updated_metrics = if tokens_used do
      tokens_per_sec = tokens_used / (response_time_ms / 1000)
      %{updated_metrics | tokens_per_second: tokens_per_sec}
    else
      updated_metrics
    end

    # Calculate throughput (requests per second over last minute)
    updated_metrics = calculate_throughput(updated_metrics)

    # Store response time for percentile calculations
    response_times_key = "#{provider_type}:#{model_name}"
    current_times = Map.get(state.response_times, response_times_key, [])
    updated_times = [response_time_ms | Enum.take(current_times, 999)]  # Keep last 1000

    # Update percentiles
    updated_metrics = if length(updated_times) >= 10 do
      %{updated_metrics |
        p95_response_time: calculate_percentile(updated_times, 95),
        p99_response_time: calculate_percentile(updated_times, 99)
      }
    else
      updated_metrics
    end

    new_state = %{
      state |
      metrics: Map.put(state.metrics, key, updated_metrics),
      response_times: Map.put(state.response_times, response_times_key, updated_times)
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_system_metrics, metrics}, state) do
    system_metric = struct(SystemMetrics, Map.put(metrics, :timestamp, DateTime.utc_now()))
    updated_system_metrics = [system_metric | Enum.take(state.system_metrics, 99)]  # Keep last 100

    {:noreply, %{state | system_metrics: updated_system_metrics}}
  end

  @impl true
  def handle_call({:get_metrics, provider_type, model_name}, _from, state) do
    if model_name do
      key = {provider_type, model_name}
      metrics = Map.get(state.metrics, key)
      {:reply, metrics, state}
    else
      # Get all metrics for provider
      provider_metrics = Enum.filter(state.metrics, fn {{type, _}, _} -> type == provider_type end)
      |> Enum.map(fn {_, metrics} -> metrics end)
      {:reply, provider_metrics, state}
    end
  end

  @impl true
  def handle_call(:get_all_metrics, _from, state) do
    metrics_list = Map.values(state.metrics)
    {:reply, metrics_list, state}
  end

  @impl true
  def handle_call(:get_system_metrics, _from, state) do
    latest_metrics = List.first(state.system_metrics)
    {:reply, latest_metrics, state}
  end

  @impl true
  def handle_call(:generate_report, _from, state) do
    report = %{
      summary: generate_summary_report(state),
      top_performers: get_top_performers(state),
      bottlenecks: identify_bottlenecks(state),
      recommendations: generate_recommendations(state),
      generated_at: DateTime.utc_now()
    }
    {:reply, report, state}
  end

  @impl true
  def handle_call(:get_recommendations, _from, state) do
    recommendations = generate_recommendations(state)
    {:reply, recommendations, state}
  end

  @impl true
  def handle_call(:reset_metrics, _from, state) do
    Logger.info("Resetting all performance metrics")
    {:reply, :ok, %{
      state |
      metrics: %{},
      system_metrics: [],
      response_times: %{}
    }}
  end

  @impl true
  def handle_info(:collect_system_metrics, state) do
    # Collect current system metrics
    system_metrics = collect_current_system_metrics()

    # Record them
    record_system_metrics(system_metrics)

    # Schedule next collection
    Process.send_after(self(), :collect_system_metrics, state.collection_interval)

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_old_data, state) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -state.retention_period, :millisecond)

    # Clean up old system metrics
    updated_system_metrics = Enum.filter(state.system_metrics, fn metric ->
      DateTime.compare(metric.timestamp, cutoff_time) == :gt
    end)

    # Clean up old response times (keep only recent data)
    updated_response_times = Enum.map(state.response_times, fn {key, times} ->
      {key, Enum.take(times, 100)}  # Keep only last 100 response times
    end)
    |> Enum.into(%{})

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_old_data, 3600_000)

    {:noreply, %{state |
      system_metrics: updated_system_metrics,
      response_times: updated_response_times
    }}
  end

  # Private functions

  defp update_response_time_stats(metrics, response_time) do
    %{
      metrics |
      average_response_time: calculate_average_response_time(metrics.average_response_time, response_time, metrics.request_count),
      min_response_time: min(metrics.min_response_time || response_time, response_time),
      max_response_time: max(metrics.max_response_time || 0, response_time)
    }
  end

  defp calculate_average_response_time(current_avg, new_time, request_count) do
    if request_count <= 1 do
      new_time
    else
      (current_avg * (request_count - 1) + new_time) / request_count
    end
  end

  defp calculate_percentile(times, percentile) do
    sorted_times = Enum.sort(times)
    index = round(length(sorted_times) * percentile / 100) - 1
    index = max(0, min(index, length(sorted_times) - 1))
    Enum.at(sorted_times, index)
  end

  defp calculate_throughput(metrics) do
    # Simple throughput calculation based on recent requests
    # In a real implementation, you'd track timestamps for accurate RPS
    if metrics.request_count > 0 do
      # Assume measurements over last minute for demo
      rps = metrics.request_count / 60.0
      %{metrics | throughput_rps: rps}
    else
      metrics
    end
  end

  defp collect_current_system_metrics do
    # Collect actual system metrics
    # This is a simplified version - in production you'd use system monitoring libraries

    # Memory info (simplified)
    memory_info = :erlang.memory()
    total_memory = memory_info[:total] || 0
    used_memory = total_memory - (memory_info[:free] || 0)

    # CPU info
    cpu_info = :cpu_sup.util()
    cpu_usage = case cpu_info do
      {:ok, usage} -> usage
      _ -> 0.0
    end

    # System info
    system_info = :erlang.system_info(:logical_processors_available)

    %{
      total_memory_mb: round(total_memory / 1024 / 1024),
      used_memory_mb: round(used_memory / 1024 / 1024),
      available_memory_mb: round((memory_info[:free] || 0) / 1024 / 1024),
      cpu_cores: system_info,
      cpu_usage_percent: cpu_usage,
      gpu_count: 0,  # Would need GPU monitoring library
      gpu_memory_total_mb: 0,
      gpu_memory_used_mb: 0,
      disk_usage_percent: 0.0,  # Would need disk monitoring
      network_bandwidth_mbps: 0.0  # Would need network monitoring
    }
  end

  defp generate_summary_report(state) do
    total_requests = Enum.reduce(state.metrics, 0, fn {_, metrics}, acc ->
      acc + metrics.request_count
    end)

    total_success = Enum.reduce(state.metrics, 0, fn {_, metrics}, acc ->
      acc + metrics.success_count
    end)

    avg_response_time = if total_requests > 0 do
      Enum.reduce(state.metrics, 0, fn {_, metrics}, acc ->
        acc + (metrics.average_response_time * metrics.request_count)
      end) / total_requests
    else
      0
    end

    %{
      total_requests: total_requests,
      success_rate: if(total_requests > 0, do: total_success / total_requests * 100, else: 0.0),
      average_response_time: avg_response_time,
      active_providers: map_size(state.metrics),
      uptime: DateTime.diff(DateTime.utc_now(), state.start_time, :second)
    }
  end

  defp get_top_performers(state) do
    state.metrics
    |> Map.values()
    |> Enum.sort_by(& &1.average_response_time)
    |> Enum.take(5)
    |> Enum.map(&%{
      provider: &1.provider_type,
      model: &1.model_name,
      avg_response_time: &1.average_response_time,
      throughput: &1.throughput_rps
    })
  end

  defp identify_bottlenecks(state) do
    bottlenecks = []

    # Check for high response times
    high_latency = state.metrics
    |> Map.values()
    |> Enum.filter(& &1.average_response_time > 5000)
    |> Enum.map(&%{
      type: :high_latency,
      provider: &1.provider_type,
      model: &1.model_name,
      value: &1.average_response_time
    })

    # Check for high error rates
    high_errors = state.metrics
    |> Map.values()
    |> Enum.filter(fn m -> m.request_count > 10 && (m.error_count / m.request_count) > 0.1 end)
    |> Enum.map(&%{
      type: :high_error_rate,
      provider: &1.provider_type,
      model: &1.model_name,
      value: (m.error_count / m.request_count) * 100
    })

    bottlenecks ++ high_latency ++ high_errors
  end

  defp generate_recommendations(state) do
    recommendations = []

    # Memory optimization
    latest_system = List.first(state.system_metrics)
    if latest_system && latest_system.used_memory_mb / latest_system.total_memory_mb > 0.8 do
      recommendations = ["High memory usage detected. Consider reducing model context size or using smaller models." | recommendations]
    end

    # Performance recommendations
    slow_models = state.metrics
    |> Map.values()
    |> Enum.filter(& &1.average_response_time > 10000)

    if length(slow_models) > 0 do
      recommendations = ["#{length(slow_models)} models have slow response times. Consider using GPU acceleration or smaller models." | recommendations]
    end

    # Error rate recommendations
    error_prone = state.metrics
    |> Map.values()
    |> Enum.filter(fn m -> m.request_count > 10 && (m.error_count / m.request_count) > 0.2 end)

    if length(error_prone) > 0 do
      recommendations = ["#{length(error_prone)} models have high error rates. Check provider connectivity and configuration." | recommendations]
    end

    recommendations
  end
end
