defmodule QuintessenceElixir.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting Quintessence Elixir Application")

    # Configure Erlang VM for optimal performance
    configure_vm()

    children = [
      # Infrastructure layer - adapters
      {QuintessenceElixir.Infrastructure.EventStoreAdapter, []},
      {QuintessenceElixir.Infrastructure.CommandBusAdapter, []},
      {QuintessenceElixir.Infrastructure.CircuitBreaker, []},
      {QuintessenceElixir.Infrastructure.FeatureFlags, [flags: %{"event_sourcing" => true, "cqrs" => true, "circuit_breaker" => true}]},
      {QuintessenceElixir.Infrastructure.HealthCheck, []},

      # Livebook GUI Integration
      {QuintessenceElixir.LivebookIntegration, []},

      # Core business logic supervisor
      {QuintessenceElixir.Supervisors.CoreSupervisor, []},

      # Protocol and communication supervisor
      {QuintessenceElixir.Supervisors.ProtocolSupervisor, []},

      # OpenSWE framework supervisor
      {QuintessenceElixir.AI.ML.OpenSWE.Supervisor, []}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: QuintessenceElixir.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp configure_vm do
    Logger.info("Configuring Erlang VM for optimal performance")

    try do
      # Configure GC for better performance
      QuintessenceElixir.GCOptimizer.configure_vm()

      # Set optimal process flags
      Process.flag(:trap_exit, true)
      Process.flag(:error_handler, &QuintessenceElixir.ErrorHandler.handle_error/2)

      # Configure system limits
      :erlang.system_flag(:max_heap_size, 50_000_000)  # 50MB max heap
      :erlang.system_flag(:min_heap_size, 1_000_000)   # 1MB min heap

      Logger.info("VM configuration completed successfully")
    catch
      kind, reason ->
        Logger.warning("Failed to configure VM: #{inspect({kind, reason})}")
    end
  end
end
