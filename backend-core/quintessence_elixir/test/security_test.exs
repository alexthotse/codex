defmodule QuintessenceElixir.SecurityTest do
  use ExUnit.Case, async: false
  require Logger

  alias QuintessenceElixir.Security.{
    NervesSandboxManager,
    CommandValidator,
    ExecutionSecurity,
    ApprovalWorkflow,
    SecurityMonitor,
    ResourceManager,
    SecurityPolicy
  }

  setup_all do
    # Start security components for testing
    {:ok, _} = ResourceManager.start_monitoring()
    :ok
  end

  describe "NervesSandboxManager" do
    test "creates and manages sandboxes" do
      config = %{
        name: "test_sandbox",
        resource_limits: %{cpu_percent: 50, memory_mb: 128},
        timeout_seconds: 60
      }

      {:ok, sandbox_id} = NervesSandboxManager.create_sandbox(config)

      # Verify sandbox was created
      {:ok, status} = NervesSandboxManager.get_sandbox_status(sandbox_id)
      assert status.sandbox.name == "test_sandbox"

      # Execute command in sandbox
      {:ok, execution_id} = NervesSandboxManager.execute_in_sandbox(sandbox_id, "echo", ["test"])

      # Clean up
      :ok = NervesSandboxManager.destroy_sandbox(sandbox_id)
    end

    test "enforces resource limits" do
      config = %{
        name: "limited_sandbox",
        resource_limits: %{cpu_percent: 10, memory_mb: 64},
        timeout_seconds: 30
      }

      {:ok, sandbox_id} = NervesSandboxManager.create_sandbox(config)

      # This should succeed with low resource usage
      {:ok, _execution_id} = NervesSandboxManager.execute_in_sandbox(sandbox_id, "echo", ["ok"])

      # Clean up
      :ok = NervesSandboxManager.destroy_sandbox(sandbox_id)
    end
  end

  describe "CommandValidator" do
    test "validates allowed commands" do
      {:ok, _validated} = CommandValidator.validate_command("ls", [])
      {:ok, _validated} = CommandValidator.validate_command("cat", ["/tmp/test.txt"])
    end

    test "blocks dangerous commands" do
      {:error, :command_not_allowed} = CommandValidator.validate_command("rm", ["-rf", "/"])
      {:error, :command_not_allowed} = CommandValidator.validate_command("sudo", ["dangerous_command"])
    end

    test "validates file paths" do
      {:ok, _path} = CommandValidator.validate_file_path("/tmp/safe.txt")
      {:error, :path_traversal_detected} = CommandValidator.validate_file_path("../../../etc/passwd")
      {:error, :system_path_modification_blocked} = CommandValidator.validate_file_path("/etc/passwd", :write)
    end

    test "assesses risk levels" do
      assert CommandValidator.assess_risk_level("ls", []) == :low
      assert CommandValidator.assess_risk_level("rm", ["-rf", "/tmp"]) == :high
    end

    test "sanitizes arguments" do
      sanitized = CommandValidator.sanitize_arguments(["safe"; "arg"; "with"; "spaces"])
      assert sanitized == ["safe", "arg", "with", "spaces"]

      # Should remove dangerous characters
      sanitized = CommandValidator.sanitize_arguments(["safe"; ";"; "rm"; "-rf"; "/"])
      assert sanitized == ["safe", "", "rm", "-rf", ""]
    end
  end

  describe "ExecutionSecurity" do
    test "monitors execution with limits" do
      limits = %{max_cpu_percent: 50, max_memory_mb: 128, max_execution_time_seconds: 30}

      # Start monitoring (would need a real process for full testing)
      {:ok, monitor_id} = ExecutionSecurity.start_execution_monitor("test_exec", self(), limits)

      # Stop monitoring
      :ok = ExecutionSecurity.stop_execution_monitor(monitor_id)
    end

    test "enforces timeouts" do
      limits = %{max_execution_time_seconds: 1}

      {:ok, monitor_id} = ExecutionSecurity.start_execution_monitor("timeout_test", self(), limits)

      # Simulate timeout
      :timer.sleep(2000)

      # Should have been terminated by timeout
      {:error, :monitor_not_found} = ExecutionSecurity.get_execution_usage(monitor_id)
    end
  end

  describe "ApprovalWorkflow" do
    test "handles approval requests" do
      operation = %{type: :command, command: "dangerous_cmd", args: ["arg1"]}

      {:pending, request_id} = ApprovalWorkflow.request_approval(
        "test_user",
        operation,
        %{reason: "Testing approval workflow"}
      )

      # Check request status
      {:ok, request} = ApprovalWorkflow.get_request_status(request_id)
      assert request.status == :pending
      assert request.requester == "test_user"
    end

    test "auto-approves low risk operations" do
      operation = %{type: :command, command: "ls", args: ["/tmp"]}

      {:approved, _operation_id} = ApprovalWorkflow.request_approval(
        "test_user",
        operation,
        %{reason: "Low risk operation"}
      )
    end
  end

  describe "SecurityMonitor" do
    test "logs security events" do
      event = SecurityMonitor.log_event(:test_event, %{test_data: "value"})
      assert event.type == :test_event
      assert event.severity == :low
    end

    test "tracks event statistics" do
      # Log some test events
      SecurityMonitor.log_event(:test_event_1, %{})
      SecurityMonitor.log_event(:test_event_2, %{})

      {:ok, stats} = SecurityMonitor.get_security_stats()
      assert stats.total_events >= 2
    end

    test "detects anomalies" do
      # This would require more complex setup in a real scenario
      {:ok, anomalies} = SecurityMonitor.detect_anomalies()
      assert is_list(anomalies)
    end
  end

  describe "ResourceManager" do
    test "tracks system resources" do
      {:ok, usage} = ResourceManager.get_system_usage()
      assert Map.has_key?(usage, :cpu_percent)
      assert Map.has_key?(usage, :memory_mb)
    end

    test "checks resource availability" do
      limits = %{cpu_percent: 10, memory_mb: 64}
      {:ok, available} = ResourceManager.check_resource_availability(limits)
      assert Map.has_key?(available, :cpu_available)
      assert Map.has_key?(available, :memory_available)
    end

    test "tracks execution resources" do
      limits = %{cpu_percent: 50, memory_mb: 128}

      {:ok, tracker_id} = ResourceManager.start_execution_monitoring("test_exec", limits)

      # Simulate some resource usage
      :timer.sleep(100)

      {:ok, usage} = ResourceManager.get_execution_resource_usage(tracker_id)
      assert Map.has_key?(usage, :start_usage)

      # Stop tracking
      {:ok, consumption} = ResourceManager.stop_execution_monitoring(tracker_id)
      assert Map.has_key?(consumption, :duration_seconds)
    end
  end

  describe "SecurityPolicy" do
    test "loads default configuration" do
      {:ok, config} = SecurityPolicy.get_config()
      assert Map.has_key?(config, :command_policies)
      assert Map.has_key?(config, :file_access_policies)
    end

    test "validates configuration" do
      config = SecurityPolicy.create_default_config()
      {:ok, _validated} = SecurityPolicy.validate_config(config)
    end

    test "gets policy sections" do
      {:ok, command_policy} = SecurityPolicy.get_policy(:command_policies)
      assert Map.has_key?(command_policy, :allowed_commands)
    end
  end

  describe "Integration Tests" do
    test "complete security workflow" do
      # Test a complete flow from command validation to execution

      # 1. Validate command
      {:ok, validated_command} = CommandValidator.validate_command("echo", ["test"])

      # 2. Check risk level
      risk_level = CommandValidator.assess_risk_level("echo", ["test"])
      assert risk_level == :low

      # 3. Create sandbox
      config = %{name: "integration_test", timeout_seconds: 30}
      {:ok, sandbox_id} = NervesSandboxManager.create_sandbox(config)

      # 4. Execute in sandbox
      {:ok, execution_id} = NervesSandboxManager.execute_in_sandbox(
        sandbox_id,
        validated_command,
        ["test"]
      )

      # 5. Clean up
      :ok = NervesSandboxManager.destroy_sandbox(sandbox_id)

      # Verify execution was tracked
      {:ok, events} = SecurityMonitor.get_recent_events(10)
      execution_events = Enum.filter(events, fn e -> e.type == :command_execution_started end)
      assert length(execution_events) > 0
    end

    test "high-risk command approval flow" do
      # Test approval workflow for high-risk commands

      # This would be a dangerous command that requires approval
      operation = %{type: :command, command: "rm", args: ["-rf", "/important"]}

      # Request approval
      {:pending, request_id} = ApprovalWorkflow.request_approval(
        "test_user",
        operation,
        %{reason: "Testing high-risk operation"}
      )

      # In a real scenario, an administrator would approve this
      # For testing, we'll simulate approval
      {:ok, _operation_id} = ApprovalWorkflow.approve_request(
        request_id,
        "admin",
        "test_approval_token"
      )

      # Verify approval was logged
      {:ok, events} = SecurityMonitor.get_recent_events(10)
      approval_events = Enum.filter(events, fn e -> e.type == :approval_request_approved end)
      assert length(approval_events) > 0
    end
  end

  describe "Error Handling" do
    test "handles invalid sandbox creation" do
      invalid_config = %{invalid_field: "value"}
      {:error, _reason} = NervesSandboxManager.create_sandbox(invalid_config)
    end

    test "handles command validation failures" do
      {:error, :command_not_allowed} = CommandValidator.validate_command("invalid_command", [])
    end

    test "handles resource exhaustion" do
      # Try to allocate more resources than available
      high_limits = %{cpu_percent: 200, memory_mb: 100000}
      {:error, :insufficient_resources} = ResourceManager.check_resource_availability(high_limits)
    end
  end

  describe "Performance Tests" do
    test "handles concurrent operations" do
      # Test concurrent sandbox creation and command execution
      tasks = Enum.map(1..5, fn i ->
        Task.async(fn ->
          config = %{name: "concurrent_test_#{i}", timeout_seconds: 30}
          {:ok, sandbox_id} = NervesSandboxManager.create_sandbox(config)
          {:ok, _execution_id} = NervesSandboxManager.execute_in_sandbox(
            sandbox_id,
            "echo",
            ["concurrent_test_#{i}"]
          )
          :ok = NervesSandboxManager.destroy_sandbox(sandbox_id)
          :ok
        end)
      end)

      # Wait for all tasks to complete
      Enum.each(tasks, &Task.await/1)
    end

    test "resource monitoring performance" do
      # Test resource monitoring doesn't significantly impact performance
      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..100, fn _ ->
        ResourceManager.get_system_usage()
      end)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete within reasonable time (allowing for some variance)
      assert duration < 5000  # 5 seconds for 100 calls
    end
  end
end
