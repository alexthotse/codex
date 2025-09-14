defmodule QuintessenceTUI.Application do
  @moduledoc """
  Quintessence TUI Application.

  This module defines the OTP application for the TUI interface.
  It implements the hexagonal architecture with clean separation of concerns.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # TUI Supervisors would go here
      # QuintessenceTUI.Supervisors.UISupervisor,
      # QuintessenceTUI.Supervisors.RenderingSupervisor,
      # QuintessenceTUI.Supervisors.FeatureSupervisor,
    ]

    opts = [strategy: :one_for_one, name: QuintessenceTUI.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
