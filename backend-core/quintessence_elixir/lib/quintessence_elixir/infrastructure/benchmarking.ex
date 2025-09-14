defmodule QuintessenceElixir.Benchmarking do
  @moduledoc """
  Comprehensive benchmarking suite for performance analysis and optimization.
  Provides tools to measure response times, memory usage, CPU utilization,
  and other performance metrics across all system components.
  """

  require Logger

  defmodule BenchmarkResult do
    @moduledoc "Structure for benchmark results"
    defstruct [
      :name,
      :iterations,
      :total_time,
      :avg_time,
      :min_time,
      :max_time,
      :memory_before,
      :memory_after,
      :memory_delta,
      :cpu_time,
      :timestamp
    ]
  end

  @doc """
  Runs comprehensive benchmark suite across all components.
  """
  def run_full_suite(iterations \\ 1000) do
    Logger.info("Starting comprehensive benchmark suite with #{iterations} iterations")

    results = %{
      session_operations: benchmark_session_operations(iterations),
      task_operations: benchmark_task_operations(iterations),
      message_processing: benchmark_message_processing(iterations),
      ets_operations: benchmark_ets_operations(iterations),
      memory_usage: benchmark_memory_usage(iterations),
      concurrency_performance: benchmark_concurrency(iterations)
    }

    # Generate performance report
    generate_report(results)

    results
  end

  @doc """
  Benchmarks session manager operations.
  """
  def benchmark_session_operations(iterations) do
    Logger.info("Benchmarking session operations...")

    {time, _} = :timer.tc(fn ->
      Enum.each(1..iterations, fn i ->
        user_id = "user_#{i}"
        config = %{model: "gpt-4", temperature: 0.7}

        {:ok, session} = QuintessenceElixir.SessionManager.create_session(user_id, config)
        {:ok, _} = QuintessenceElixir.SessionManager.get_session(session.id)
        :ok = QuintessenceElixir.SessionManager.end_session(session.id)
      end)
    end)

    %BenchmarkResult{
      name: "session_operations",
      iterations: iterations,
      total_time: time,
      avg_time: time / iterations,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Benchmarks task manager operations.
  """
  def benchmark_task_operations(iterations) do
    Logger.info("Benchmarking task operations...")

    # Create a test session first
    {:ok, session} = QuintessenceElixir.SessionManager.create_session("benchmark_user")

    {time, _} = :timer.tc(fn ->
      tasks = Enum.map(1..iterations, fn i ->
        payload = %{data: "test_data_#{i}", size: i * 100}
        {:ok, task} = QuintessenceElixir.TaskManager.create_task(session.id, "benchmark_task", payload)
        task.id
      end)

      # Query tasks
      Enum.each(tasks, fn task_id ->
        {:ok, _} = QuintessenceElixir.TaskManager.get_task(task_id)
      end)
    end)

    # Cleanup
    QuintessenceElixir.SessionManager.end_session(session.id)

    %BenchmarkResult{
      name: "task_operations",
      iterations: iterations,
      total_time: time,
      avg_time: time / iterations,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Benchmarks message processing performance.
  """
  def benchmark_message_processing(iterations) do
    Logger.info("Benchmarking message processing...")

    {time, _} = :timer.tc(fn ->
      Enum.each(1..iterations, fn i ->
        message = %{
          "type" => "ping",
          "id" => i,
          "timestamp" => DateTime.utc_now()
        }

        # Simulate message processing
        spawn(fn ->
          QuintessenceElixir.MessageProcessor.process_message("bench_conn_#{i}", message)
        end)
      end)
    end)

    %BenchmarkResult{
      name: "message_processing",
      iterations: iterations,
      total_time: time,
      avg_time: time / iterations,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Benchmarks ETS table operations.
  """
  def benchmark_ets_operations(iterations) do
    Logger.info("Benchmarking ETS operations...")

    # Create a test ETS table
    table = :ets.new(:benchmark_table, [:set, :protected, read_concurrency: true])

    {time, _} = :timer.tc(fn ->
      # Insert operations
      Enum.each(1..iterations, fn i ->
        :ets.insert(table, {i, %{data: "value_#{i}", timestamp: DateTime.utc_now()}})
      end)

      # Lookup operations
      Enum.each(1..iterations, fn i ->
        :ets.lookup(table, i)
      end)

      # Update operations
      Enum.each(1..iterations, fn i ->
        :ets.update_element(table, i, {2, %{data: "updated_value_#{i}", timestamp: DateTime.utc_now()}})
      end)
    end)

    :ets.delete(table)

    %BenchmarkResult{
      name: "ets_operations",
      iterations: iterations * 3, # insert + lookup + update
      total_time: time,
      avg_time: time / (iterations * 3),
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Benchmarks memory usage patterns.
  """
  def benchmark_memory_usage(iterations) do
    Logger.info("Benchmarking memory usage...")

    memory_before = :erlang.memory()

    {time, memory_data} = :timer.tc(fn ->
      # Create memory-intensive operations
      large_data = Enum.map(1..iterations, fn i ->
        %{
          id: i,
          data: String.duplicate("large_string_data_", 100),
          nested: %{
            sub_data: Enum.map(1..10, fn j -> "nested_#{i}_#{j}" end),
            metadata: %{created: DateTime.utc_now(), size: i * 1000}
          }
        }
      end)

      # Process the data
      processed = Enum.map(large_data, fn item ->
        Map.update!(item, :data, &String.upcase/1)
      end)

      # Force garbage collection
      :erlang.garbage_collect()

      memory_after = :erlang.memory()

      {processed, memory_before, memory_after}
    end)

    {_, memory_before, memory_after} = memory_data

    %BenchmarkResult{
      name: "memory_usage",
      iterations: iterations,
      total_time: time,
      avg_time: time / iterations,
      memory_before: memory_before[:total],
      memory_after: memory_after[:total],
      memory_delta: memory_after[:total] - memory_before[:total],
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Benchmarks concurrency performance.
  """
  def benchmark_concurrency(iterations) do
    Logger.info("Benchmarking concurrency performance...")

    {time, _} = :timer.tc(fn ->
      # Create concurrent tasks
      tasks = Enum.map(1..iterations, fn i ->
        Task.async(fn ->
          # Simulate concurrent work
          Process.sleep(1)
          i * i
        end)
      end)

      # Wait for all tasks to complete
      Task.await_many(tasks, 5000)
    end)

    %BenchmarkResult{
      name: "concurrency_performance",
      iterations: iterations,
      total_time: time,
      avg_time: time / iterations,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Generates a performance report from benchmark results.
  """
  def generate_report(results) do
    Logger.info("Generating performance report...")

    report = """
    # Elixir Performance Benchmark Report
    Generated: #{DateTime.utc_now()}

    ## Summary

    #{Enum.map(results, fn {category, result} ->
      format_result(category, result)
    end) |> Enum.join("\n")}

    ## Recommendations

    #{generate_recommendations(results)}
    """

    # Write report to file
    File.write!("benchmark_report_#{DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(~r/[:.]/, "_")}.md", report)

    Logger.info("Benchmark report generated")
    report
  end

  defp format_result(category, %BenchmarkResult{} = result) do
    """
    ### #{format_category_name(category)}
    - Iterations: #{result.iterations}
    - Total Time: #{result.total_time / 1_000_000} seconds
    - Average Time: #{result.avg_time / 1_000} ms per operation
    - Memory Delta: #{format_memory(result.memory_delta)}
    """
  end

  defp format_category_name(category) do
    category
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp format_memory(bytes) when is_integer(bytes) do
    cond do
      bytes > 1_000_000 -> "#{Float.round(bytes / 1_000_000, 2)} MB"
      bytes > 1_000 -> "#{Float.round(bytes / 1_000, 2)} KB"
      true -> "#{bytes} bytes"
    end
  end

  defp format_memory(_), do: "N/A"

  defp generate_recommendations(results) do
    recommendations = []

    # Check session operations performance
    if session_result = results[:session_operations] do
      if session_result.avg_time > 10_000 do
        recommendations = ["Consider optimizing session storage with better ETS configuration" | recommendations]
      end
    end

    # Check task operations performance
    if task_result = results[:task_operations] do
      if task_result.avg_time > 15_000 do
        recommendations = ["Implement task result caching to reduce database lookups" | recommendations]
      end
    end

    # Check memory usage
    if memory_result = results[:memory_usage] do
      if memory_result.memory_delta && memory_result.memory_delta > 50_000_000 do
        recommendations = ["High memory usage detected - consider implementing memory pooling" | recommendations]
      end
    end

    # Check ETS performance
    if ets_result = results[:ets_operations] do
      if ets_result.avg_time > 5_000 do
        recommendations = ["ETS operations are slow - consider using ordered_set for range queries" | recommendations]
      end
    end

    if recommendations == [] do
      "All benchmarks are within acceptable performance ranges."
    else
      Enum.join(recommendations, "\n- ")
    end
  end

  @doc """
  Runs continuous performance monitoring.
  """
  def start_continuous_monitoring(interval_ms \\ 60_000) do
    Logger.info("Starting continuous performance monitoring (interval: #{interval_ms}ms)")

    spawn(fn ->
      monitor_loop(interval_ms)
    end)
  end

  defp monitor_loop(interval_ms) do
    # Collect system metrics
    memory = :erlang.memory()
    process_count = :erlang.system_info(:process_count)
    run_queue = :erlang.statistics(:run_queue)

    Logger.info("System Metrics - Memory: #{memory[:total]}, Processes: #{process_count}, Run Queue: #{run_queue}")

    Process.sleep(interval_ms)
    monitor_loop(interval_ms)
  end
end
