defmodule QuintessenceElixir.AI.ML.OpenSWE.Supervisor do
  @moduledoc """
  Supervisor for OpenSWE framework components.

  Manages the lifecycle of all OpenSWE subsystems including:
  - SWE Agent
  - Code Analysis Engine
  - Refactoring Tools
  - Project Understanding
  - Code Generation
  - Advanced Editing
  - SWE Capabilities
  """

  use Supervisor
  require Logger

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    Logger.info("Starting OpenSWE Supervisor")

    children = [
      # Core SWE Agent
      {QuintessenceElixir.AI.ML.OpenSWE.Agent, opts},

      # Code Analysis Engine
      {QuintessenceElixir.AI.ML.OpenSWE.CodeAnalysis, opts},

      # Refactoring Tools
      {QuintessenceElixir.AI.ML.OpenSWE.Refactoring, opts},

      # Project Understanding
      {QuintessenceElixir.AI.ML.OpenSWE.ProjectUnderstanding, opts},

      # Code Generation
      {QuintessenceElixir.AI.ML.OpenSWE.CodeGeneration, opts},

      # Advanced Editing
      {QuintessenceElixir.AI.ML.OpenSWE.Editing, opts},

      # SWE Capabilities
      {QuintessenceElixir.AI.ML.OpenSWE.SWECapabilities, opts},

      # Task Manager for OpenSWE operations
      {QuintessenceElixir.AI.ML.OpenSWE.TaskManager, opts}
    ]

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 3, max_seconds: 5)
  end

  @doc """
  Get status of all supervised processes.
  """
  def get_status do
    Supervisor.which_children(__MODULE__)
    |> Enum.map(fn {id, pid, type, modules} ->
      %{
        id: id,
        pid: pid,
        type: type,
        modules: modules,
        status: if Process.alive?(pid), do: :running, else: :stopped
      }
    end)
  end

  @doc """
  Restart a specific child process.
  """
  def restart_child(child_id) do
    case Supervisor.restart_child(__MODULE__, child_id) do
      {:ok, _pid} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Stop the supervisor and all children.
  """
  def stop do
    Supervisor.stop(__MODULE__)
  end
end
