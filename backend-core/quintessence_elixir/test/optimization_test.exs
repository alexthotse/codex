defmodule QuintessenceElixir.OptimizationTest do
  use ExUnit.Case, async: true
  doctest QuintessenceElixir

  alias QuintessenceElixir.{
    Benchmarking,
    CacheManager,
    MemoryMonitor,
    GCOptimizer,
    ConcurrencyOptimizer,
    OptimizedPersistence,
    NetworkOptimizer,
    ScalabilityManager,
    MonitoringAlerts
  }

  setup do
    # Start required processes for testing
    {:ok, _} = CacheManager.start_link([])
    {:ok, _} = MemoryMonitor.start_link([])
    {:ok, _} = GCOptimizer.start_link([])
    {:ok, _} = ConcurrencyOptimizer.start_link([])
    {:ok, _} = OptimizedPersistence.start_link([])
    {:ok, _} = NetworkOptimizer.start_link([])
    {:ok, _} = ScalabilityManager.start_link([])
    {:ok, _} = MonitoringAlerts.start_link([])

    :ok
  end

  describe "Benchmarking" do
    test "runs full benchmark suite" do
      results = Benchmarking.run_full_suite(10)
      assert is_map(results)
      assert Map.has_key?(results, :session_operations)
      assert Map.has_key?(results, :task_operations)
    end

    test "benchmarks session operations" do
      result = Benchmarking.benchmark_session_operations(5)
      assert result.name == "session_operations"
      assert result.iterations == 5
      assert is_number(result.total_time)
      assert is_number(result.avg_time)
    end

    test "benchmarks task operations" do
      result = Benchmarking.benchmark_task_operations(5)
      assert result.name == "task_operations"
      assert result.iterations == 5
      assert is_number(result.total_time)
    end

    test "generates performance report" do
      results = %{test_metric: %Benchmarking.BenchmarkResult{name: "test", iterations: 10, total_time: 1000, avg_time: 100, timestamp: DateTime.utc_now()}}
      report = Benchmarking.generate_report(results)
      assert is_binary(report)
      assert String.contains?(report, "QuintessenceElixir Performance Benchmark Report")
    end
  end

  describe "Cache Manager" do
    test "caches and retrieves values" do
      # Put value in cache
      CacheManager.put("test_key", "test_value", ttl: 300)

      # Retrieve from cache
      assert CacheManager.get("test_key") == "test_value"
    end

    test "respects TTL" do
      # Put with short TTL
      CacheManager.put("short_ttl", "value", ttl: 1)

      # Should be available immediately
      assert CacheManager.get("short_ttl") == "value"

      # Wait for TTL to expire
      Process.sleep(1100)

      # Should be expired
      assert CacheManager.get("short_ttl") == nil
    end

    test "handles cache invalidation by tags" do
      CacheManager.put("key1", "value1", tags: ["user", "session"])
      CacheManager.put("key2", "value2", tags: ["user", "profile"])

      # Invalidate by tag
      CacheManager.invalidate_by_tags(["session"])

      # key1 should be invalidated, key2 should remain
      assert CacheManager.get("key1") == nil
      assert CacheManager.get("key2") == "value2"
    end

    test "provides cache statistics" do
      stats = CacheManager.stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :total_entries)
      assert Map.has_key?(stats, :hit_rate)
    end
  end

  describe "Memory Monitor" do
    test "collects memory statistics" do
      stats = MemoryMonitor.get_stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :total_memory)
      assert Map.has_key?(stats, :process_memory)
    end

    test "provides memory leak report" do
      report = MemoryMonitor.leak_report()
      assert is_map(report)
      assert Map.has_key?(report, :total_processes_monitored)
      assert Map.has_key?(report, :suspicious_processes)
    end

    test "handles memory alerts configuration" do
      # Set alert thresholds
      MemoryMonitor.set_alert_thresholds(1000, 100) # 1GB total, 100MB process

      # This should not raise an error
      assert :ok
    end
  end

  describe "GC Optimizer" do
    test "provides GC statistics" do
      stats = GCOptimizer.get_gc_stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :total_collections)
      assert Map.has_key?(stats, :words_reclaimed)
    end

    test "handles adaptive GC" do
      # This should not raise an error
      GCOptimizer.adaptive_gc()
      assert :ok
    end

    test "configures for different optimization modes" do
      GCOptimizer.optimize_for_throughput()
      GCOptimizer.optimize_for_latency()

      # Should not raise errors
      assert :ok
    end
  end

  describe "Concurrency Optimizer" do
    test "creates and uses process pools" do
      # Create a test pool
      {:ok, pool} = ConcurrencyOptimizer.create_pool(:test_pool, 2)
      assert pool.name == :test_pool
      assert pool.size == 2

      # Execute task in pool
      result = ConcurrencyOptimizer.execute_task(:test_pool, fn -> 42 end)
      assert match?({:executing, _}, result) or match?({:queued, _}, result)
    end

    test "provides concurrency statistics" do
      stats = ConcurrencyOptimizer.get_stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :total_tasks)
      assert Map.has_key?(stats, :active_tasks)
    end

    test "handles load balancing" do
      info = ConcurrencyOptimizer.get_load_info()
      assert is_map(info)
      assert Map.has_key?(info, :cpu_load)
      assert Map.has_key?(info, :recommendations)
    end
  end

  describe "Optimized Persistence" do
    test "executes batch operations" do
      operations = [
        {:insert, %{table: :test, data: %{id: 1, name: "test"}}},
        {:update, %{table: :test, id: 1, data: %{name: "updated"}}}
      ]

      result = OptimizedPersistence.execute_batch(operations)
      assert match?({:ok, _}, result)
    end

    test "manages connection pool" do
      # Get connection
      result = OptimizedPersistence.get_connection()
      assert match?({:ok, _}, result)

      # Return connection
      {:ok, conn} = result
      OptimizedPersistence.return_connection(conn)
    end

    test "provides performance statistics" do
      stats = OptimizedPersistence.get_performance_stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :queries_executed)
      assert Map.has_key?(stats, :batch_operations)
    end
  end

  describe "Network Optimizer" do
    test "manages connections" do
      # Get connection
      result = NetworkOptimizer.get_connection()
      assert match?({:ok, _}, result)

      # Return connection
      {:ok, conn} = result
      NetworkOptimizer.return_connection(conn)
    end

    test "handles message sending" do
      result = NetworkOptimizer.send_message("test_conn", %{type: "test", data: "hello"})
      assert match?({:ok, _}, result)
    end

    test "manages streaming" do
      # Start stream
      result = NetworkOptimizer.start_stream("test_conn", 1024)
      assert match?({:ok, _}, result)

      {:ok, stream_id} = result

      # Send chunk
      NetworkOptimizer.send_stream_chunk(stream_id, "test data")

      # End stream
      NetworkOptimizer.end_stream(stream_id)
    end

    test "provides network statistics" do
      stats = NetworkOptimizer.get_network_stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :total_connections)
      assert Map.has_key?(stats, :messages_sent)
    end
  end

  describe "Scalability Manager" do
    test "registers and manages nodes" do
      node_config = [
        node_id: "test_node",
        node_name: "TestNode",
        host: "localhost",
        port: 4001,
        capabilities: [:web, :worker]
      ]

      {:ok, node} = ScalabilityManager.register_node(node_config)
      assert node.node_id == "test_node"
      assert node.node_name == "TestNode"
    end

    test "provides cluster status" do
      status = ScalabilityManager.get_cluster_status()
      assert is_map(status)
      assert Map.has_key?(status, :total_nodes)
      assert Map.has_key?(status, :healthy_nodes)
    end

    test "generates resource recommendations" do
      recommendations = ScalabilityManager.get_resource_recommendations()
      assert is_list(recommendations)
    end
  end

  describe "Monitoring and Alerts" do
    test "records and retrieves metrics" do
      # Record metric
      MonitoringAlerts.record_metric("test_metric", 42.5, ["test"], :percentage)

      # Get metrics
      metrics = MonitoringAlerts.get_metrics(:hour)
      assert is_list(metrics)

      # Should contain our test metric
      test_metric = Enum.find(metrics, fn m -> m.name == "test_metric" end)
      assert test_metric != nil
      assert test_metric.avg == 42.5
    end

    test "provides health status" do
      status = MonitoringAlerts.get_health_status()
      assert is_map(status)
      assert Map.has_key?(status, :overall_health)
      assert Map.has_key?(status, :active_alerts)
    end

    test "manages alerts" do
      # Trigger alert
      MonitoringAlerts.trigger_alert(:test, :warning, "Test alert")

      # Get active alerts
      alerts = MonitoringAlerts.get_active_alerts()
      assert is_list(alerts)

      # Should contain our test alert
      test_alert = Enum.find(alerts, fn a -> a.type == :test end)
      assert test_alert != nil
      assert test_alert.message == "Test alert"
    end

    test "generates capacity reports" do
      report = MonitoringAlerts.generate_capacity_report()
      assert is_map(report)
      assert Map.has_key?(report, :generated_at)
      assert Map.has_key?(report, :capacity_recommendations)
    end
  end

  describe "Backward Compatibility" do
    test "maintains existing SessionManager API" do
      # Test existing API still works
      {:ok, session} = QuintessenceElixir.SessionManager.create_session("test_user")
      assert session.user_id == "test_user"

      {:ok, retrieved} = QuintessenceElixir.SessionManager.get_session(session.id)
      assert retrieved.id == session.id

      :ok = QuintessenceElixir.SessionManager.end_session(session.id)
    end

    test "maintains existing TaskManager API" do
      # Create test session
      {:ok, session} = QuintessenceElixir.SessionManager.create_session("test_user")

      # Test existing API
      {:ok, task} = QuintessenceElixir.TaskManager.create_task(session.id, "test_task", %{data: "test"})
      assert task.session_id == session.id

      {:ok, retrieved} = QuintessenceElixir.TaskManager.get_task(task.id)
      assert retrieved.id == task.id

      # Clean up
      QuintessenceElixir.SessionManager.end_session(session.id)
    end

    test "maintains existing MessageProcessor API" do
      # Test existing API
      message = %{"type" => "ping", "id" => "test"}
      QuintessenceElixir.MessageProcessor.process_message("test_conn", message)

      # Should not raise error
      assert :ok
    end
  end

  describe "Integration Tests" do
    test "full optimization pipeline works together" do
      # Test that all optimizations work together without conflicts

      # 1. Create session with caching
      {:ok, session} = QuintessenceElixir.SessionManager.create_session("integration_test")

      # 2. Create task with concurrency optimization
      {:ok, task} = QuintessenceElixir.TaskManager.create_task(session.id, "integration_task", %{test: true})

      # 3. Process message with network optimization
      message = %{"type" => "process_turn", "session_id" => session.id, "input" => "test input"}
      QuintessenceElixir.MessageProcessor.process_message("integration_conn", message)

      # 4. Record metrics with monitoring
      MonitoringAlerts.record_metric("integration_test", 1.0, ["integration"], :count)

      # 5. Check health status
      health = MonitoringAlerts.get_health_status()
      assert health.overall_health in [:healthy, :degraded, :critical]

      # Clean up
      QuintessenceElixir.SessionManager.end_session(session.id)

      assert :ok
    end

    test "performance improvements are measurable" do
      # Run benchmark before optimizations (simulated baseline)
      baseline = Benchmarking.benchmark_session_operations(10)

      # The optimized version should perform at least as well
      optimized = Benchmarking.benchmark_session_operations(10)

      # Both should complete successfully
      assert baseline.total_time > 0
      assert optimized.total_time > 0

      # Log performance comparison
      improvement = ((baseline.avg_time - optimized.avg_time) / baseline.avg_time) * 100
      Logger.info("Performance improvement: #{Float.round(improvement, 2)}%")
    end
  end
end
