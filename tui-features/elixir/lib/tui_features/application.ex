defmodule TUIFeatures.Application do
  @moduledoc """
  Main application module for TUI Features.

  This application provides protocol communication and event handling
  capabilities for the Elixir-based TUI system.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Protocol supervisor for managing protocol-related processes
      TUIFeatures.ProtocolSupervisor,

      # Core services supervisor
      TUIFeatures.CoreSupervisor
    ]

    opts = [strategy: :one_for_one, name: TUIFeatures.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
