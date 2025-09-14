defmodule TUIFeatures.ProtocolSupervisor do
  @moduledoc """
  Supervisor for protocol-related processes.

  This supervisor manages the lifecycle of protocol communication processes
  including the ProtocolClient, EventHandler, MessageRouter, and MCPIntegration.
  """

  use Supervisor
  require Logger

  @doc """
  Starts the protocol supervisor.
  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Message router - handles message routing and prioritization
      {TUIFeatures.Protocol.MessageRouter, []},

      # Protocol client - manages bidirectional communication
      {TUIFeatures.Protocol.ProtocolClient, []},

      # Event handler - processes protocol events
      {TUIFeatures.Protocol.EventHandler, []},

      # MCP integration - handles MCP client functionality
      {TUIFeatures.Protocol.MCPIntegration, []},

      # Session manager - manages session lifecycle
      {TUIFeatures.Protocol.SessionManager, []}
    ]

    Logger.info("Starting ProtocolSupervisor with #{length(children)} children")

    Supervisor.init(children, strategy: :one_for_one)
  end
end
