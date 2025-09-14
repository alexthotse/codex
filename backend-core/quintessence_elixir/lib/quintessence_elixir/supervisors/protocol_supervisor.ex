defmodule QuintessenceElixir.Supervisors.ProtocolSupervisor do
  @moduledoc """
  Protocol supervisor managing communication components.
  Handles TUI protocol server and message processing.
  """

  use Supervisor
  require Logger

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting Protocol Supervisor")

    children = [
      # Protocol Server for TUI communication
      {QuintessenceElixir.ProtocolServer, []},

      # Message Processor
      {QuintessenceElixir.MessageProcessor, []},

      # Connection Manager
      {QuintessenceElixir.ConnectionManager, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
