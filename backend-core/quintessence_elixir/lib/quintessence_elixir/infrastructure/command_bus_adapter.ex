defmodule QuintessenceElixir.Infrastructure.CommandBusAdapter do
  @moduledoc """
  Command bus adapter implementing the CommandBus port for CQRS pattern.
  Routes commands to their appropriate handlers.
  """

  @behaviour QuintessenceElixir.Ports.CommandBus

  use GenServer

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl QuintessenceElixir.Ports.CommandBus
  def dispatch(command) do
    GenServer.call(__MODULE__, {:dispatch, command})
  end

  # Server callbacks

  @impl GenServer
  def init(_opts) do
    # Initialize command handler registry
    handlers = %{
      "CreateSession" => QuintessenceElixir.Application.SessionHandler,
      "ExecuteTool" => QuintessenceElixir.Application.ToolHandler,
      "ProcessMessage" => QuintessenceElixir.Application.MessageHandler,
      "UpdateTask" => QuintessenceElixir.Application.TaskHandler
    }

    {:ok, %{handlers: handlers}}
  end

  @impl GenServer
  def handle_call({:dispatch, command}, _from, %{handlers: handlers} = state) do
    result = do_dispatch_command(command, handlers)
    {:reply, result, state}
  end

  # Private functions

  defp do_dispatch_command(%{type: command_type} = command, handlers) do
    case Map.get(handlers, command_type) do
      nil ->
        {:error, {:unknown_command_type, command_type}}

      handler_module ->
        try do
          apply(handler_module, :handle, [command])
        rescue
          e -> {:error, {:command_handler_error, e}}
        end
    end
  end

  defp do_dispatch_command(command, _handlers) do
    {:error, {:invalid_command_format, command}}
  end
end
