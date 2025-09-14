#!/usr/bin/env elixir
# Benchmarking script for QuintessenceElixir performance analysis

# Add the lib directory to the code path
Code.append_path("lib")

# Start the application
Application.ensure_all_started(:quintessence_elixir)

# Import required modules
import QuintessenceElixir.Benchmarking

IO.puts("🚀 Starting QuintessenceElixir Performance Benchmarks")
IO.puts("================================================")

# Parse command line arguments
{opts, _, _} = OptionParser.parse(System.argv(),
  switches: [
    iterations: :integer,
    component: :string,
    continuous: :boolean,
    output: :string
  ],
  aliases: [
    i: :iterations,
    c: :component,
    o: :output
  ]
)

iterations = Keyword.get(opts, :iterations, 1000)
component = Keyword.get(opts, :component)
continuous = Keyword.get(opts, :continuous, false)
output_file = Keyword.get(opts, :output)

if continuous do
  IO.puts("📊 Starting continuous monitoring...")
  start_continuous_monitoring(30_000) # 30 second intervals

  # Keep the script running
  Process.sleep(:infinity)
else
  case component do
    "sessions" ->
      IO.puts("🔍 Benchmarking session operations (#{iterations} iterations)...")
      result = benchmark_session_operations(iterations)
      print_result(result)

    "tasks" ->
      IO.puts("🔍 Benchmarking task operations (#{iterations} iterations)...")
      result = benchmark_task_operations(iterations)
      print_result(result)

    "messages" ->
      IO.puts("🔍 Benchmarking message processing (#{iterations} iterations)...")
      result = benchmark_message_processing(iterations)
      print_result(result)

    "ets" ->
      IO.puts("🔍 Benchmarking ETS operations (#{iterations} iterations)...")
      result = benchmark_ets_operations(iterations)
      print_result(result)

    "memory" ->
      IO.puts("🔍 Benchmarking memory usage (#{iterations} iterations)...")
      result = benchmark_memory_usage(iterations)
      print_result(result)

    "concurrency" ->
      IO.puts("🔍 Benchmarking concurrency (#{iterations} iterations)...")
      result = benchmark_concurrency(iterations)
      print_result(result)

    _ ->
      IO.puts("🔍 Running full benchmark suite (#{iterations} iterations)...")
      results = run_full_suite(iterations)

      if output_file do
        IO.puts("📄 Saving detailed report to #{output_file}")
        File.write!(output_file, generate_detailed_report(results))
      end
  end
end

defp print_result(%BenchmarkResult{} = result) do
  IO.puts("""
  📊 Benchmark Results for #{result.name}
  ========================================
  Iterations: #{result.iterations}
  Total Time: #{format_time(result.total_time)}
  Average Time: #{format_time(result.avg_time)} per operation
  Min Time: #{format_time(result.min_time || 0)}
  Max Time: #{format_time(result.max_time || 0)}
  Memory Before: #{format_memory(result.memory_before || 0)}
  Memory After: #{format_memory(result.memory_after || 0)}
  Memory Delta: #{format_memory(result.memory_delta || 0)}
  CPU Time: #{format_time(result.cpu_time || 0)}
  """)
end

defp format_time(microseconds) when is_number(microseconds) do
  cond do
    microseconds > 1_000_000 -> "#{Float.round(microseconds / 1_000_000, 3)} s"
    microseconds > 1_000 -> "#{Float.round(microseconds / 1_000, 3)} ms"
    true -> "#{microseconds} μs"
  end
end

defp format_memory(bytes) when is_number(bytes) do
  cond do
    bytes > 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 2)} GB"
    bytes > 1_000_000 -> "#{Float.round(bytes / 1_000_000, 2)} MB"
    bytes > 1_000 -> "#{Float.round(bytes / 1_000, 2)} KB"
    true -> "#{bytes} bytes"
  end
end

defp generate_detailed_report(results) do
  """
  # QuintessenceElixir Performance Benchmark Report
  Generated: #{DateTime.utc_now()}

  ## System Information
  - Elixir Version: #{System.version()}
  - OTP Version: #{:erlang.system_info(:otp_release)}
  - CPU Cores: #{:erlang.system_info(:schedulers_online)}
  - Memory: #{format_memory(:erlang.memory()[:total])}

  ## Benchmark Results

  #{Enum.map(results, fn {category, result} ->
    """
    ### #{String.capitalize(to_string(category))}
    - **Iterations**: #{result.iterations}
    - **Total Time**: #{format_time(result.total_time)}
    - **Average Time**: #{format_time(result.avg_time)} per operation
    - **Memory Usage**: #{format_memory(result.memory_delta || 0)} delta
    - **Performance Rating**: #{performance_rating(result)}
    """
  end) |> Enum.join("\n")}

  ## Performance Analysis

  #{analyze_performance(results)}

  ## Recommendations

  #{generate_recommendations(results)}
  """
end

defp performance_rating(%BenchmarkResult{avg_time: avg_time}) do
  cond do
    avg_time < 1_000 -> "⭐ Excellent (< 1ms)"
    avg_time < 10_000 -> "✅ Good (< 10ms)"
    avg_time < 100_000 -> "⚠️  Acceptable (< 100ms)"
    true -> "❌ Needs Optimization (> 100ms)"
  end
end

defp analyze_performance(results) do
  bottlenecks = []

  if session_result = results[:session_operations] do
    if session_result.avg_time > 50_000 do
      bottlenecks = ["Session operations are slow - consider caching" | bottlenecks]
    end
  end

  if task_result = results[:task_operations] do
    if task_result.avg_time > 100_000 do
      bottlenecks = ["Task operations need optimization" | bottlenecks]
    end
  end

  if memory_result = results[:memory_usage] do
    if memory_result.memory_delta && memory_result.memory_delta > 100_000_000 do
      bottlenecks = ["High memory consumption detected" | bottlenecks]
    end
  end

  if ets_result = results[:ets_operations] do
    if ets_result.avg_time > 10_000 do
      bottlenecks = ["ETS operations are inefficient" | bottlenecks]
    end
  end

  if bottlenecks == [] do
    "✅ All components are performing within acceptable ranges."
  else
    "⚠️  Performance bottlenecks identified:\n" <> Enum.join(bottlenecks, "\n")
  end
end

defp generate_recommendations(results) do
  recommendations = []

  # Session manager recommendations
  if session_result = results[:session_operations] do
    if session_result.avg_time > 20_000 do
      recommendations = ["- Optimize ETS table configuration for sessions" | recommendations]
      recommendations = ["- Implement session result caching" | recommendations]
    end
  end

  # Task manager recommendations
  if task_result = results[:task_operations] do
    if task_result.avg_time > 50_000 do
      recommendations = ["- Use connection pooling for task storage" | recommendations]
      recommendations = ["- Implement task batching for bulk operations" | recommendations]
    end
  end

  # Memory recommendations
  if memory_result = results[:memory_usage] do
    if memory_result.memory_delta && memory_result.memory_delta > 50_000_000 do
      recommendations = ["- Implement memory pooling for large data structures" | recommendations]
      recommendations = ["- Add garbage collection tuning" | recommendations]
    end
  end

  # ETS recommendations
  if ets_result = results[:ets_operations] do
    if ets_result.avg_time > 5_000 do
      recommendations = ["- Use ordered_set for range queries" | recommendations]
      recommendations = ["- Implement ETS table partitioning" | recommendations]
    end
  end

  # Concurrency recommendations
  if concurrency_result = results[:concurrency_performance] do
    if concurrency_result.avg_time > 20_000 do
      recommendations = ["- Optimize task scheduling" | recommendations]
      recommendations = ["- Implement process pooling" | recommendations]
    end
  end

  if recommendations == [] do
    "✅ No specific recommendations - system is well optimized."
  else
    Enum.join(recommendations, "\n")
  end
end
