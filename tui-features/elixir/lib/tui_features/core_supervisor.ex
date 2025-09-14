defmodule TUIFeatures.CoreSupervisor do
  @moduledoc """
  Supervisor for core services.

  This supervisor manages core services like configuration management,
  task management, and sandbox management.
  """

  use Supervisor
  require Logger

  @doc """
  Starts the core supervisor.
  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Configuration manager
      {TUIFeatures.Core.ConfigManager, []},

      # Task manager for background operations
      {TUIFeatures.Core.TaskManager, []},

      # Sandbox manager for execution environments
      {TUIFeatures.Core.SandboxManager, []}
    ]

    Logger.info("Starting CoreSupervisor with #{length(children)} children")

    Supervisor.init(children, strategy: :one_for_one)
  end
end
