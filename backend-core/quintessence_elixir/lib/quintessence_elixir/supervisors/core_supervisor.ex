defmodule QuintessenceElixir.Supervisors.CoreSupervisor do
  @moduledoc """
  Core supervisor managing the main business logic components.
  This supervisor oversees the session manager, task manager, and turn processor.
  """

  use Supervisor
  require Logger

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting Core Supervisor")

    children = [
      # Configuration Manager - must start first
      {QuintessenceElixir.ConfigManager, []},

      # Cache Manager - start early for optimal performance
      {QuintessenceElixir.CacheManager, []},

      # Memory Monitor - for leak detection and GC optimization
      {QuintessenceElixir.MemoryMonitor, []},

      # GC Optimizer - for intelligent garbage collection
      {QuintessenceElixir.GCOptimizer, []},

      # Concurrency Optimizer - for advanced task scheduling and process pools
      {QuintessenceElixir.ConcurrencyOptimizer, []},

      # Optimized Persistence - for efficient database operations
      {QuintessenceElixir.OptimizedPersistence, []},

      # Network Optimizer - for efficient network operations
      {QuintessenceElixir.NetworkOptimizer, []},

      # Scalability Manager - for horizontal scaling and load balancing
      {QuintessenceElixir.ScalabilityManager, []},

      # Monitoring and Alerts - for real-time performance monitoring
      {QuintessenceElixir.MonitoringAlerts, []},

      # Task Supervisor for background task execution
      {Task.Supervisor, name: QuintessenceElixir.TaskSupervisor},

      # Security Components - start before core business logic
      {QuintessenceElixir.Security.ResourceManager, []},
      {QuintessenceElixir.Security.ExecutionSecurity, []},
      {QuintessenceElixir.Security.SecurityMonitor, []},
      {QuintessenceElixir.Security.ApprovalWorkflow, []},
      {QuintessenceElixir.Security.SecurityPolicy, []},
      {QuintessenceElixir.Security.NervesSandboxManager, []},
      {QuintessenceElixir.Security.CommandValidator, []},

      # Core business logic GenServers
      {QuintessenceElixir.SessionManager, []},
      {QuintessenceElixir.TaskManager, []},
      {QuintessenceElixir.TurnProcessor, []},
      {QuintessenceElixir.ToolExecutor, []},

      # Persistence Manager
      {QuintessenceElixir.PersistenceManager, []},

      # Metrics Collector
      {QuintessenceElixir.MetricsCollector, []},

      # Event Bus
      {QuintessenceElixir.EventBus, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
