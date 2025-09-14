defmodule QuintessenceCLI.Application do
  @moduledoc """
  Quintessence CLI Application.

  This module defines the OTP application for the CLI interface.
  It provides a minimal application structure for the command-line interface.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # CLI Supervisor would go here if needed
    ]

    opts = [strategy: :one_for_one, name: QuintessenceCLI.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
