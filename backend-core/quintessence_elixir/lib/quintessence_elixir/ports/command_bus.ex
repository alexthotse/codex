defmodule QuintessenceElixir.Ports.CommandBus do
  @moduledoc """
  Port for CQRS command bus - defines the interface for dispatching commands.
  """

  @type command :: map()
  @type command_result :: {:ok, term()} | {:error, term()}

  @doc """
  Dispatches a command to its handler.
  """
  @callback dispatch(command :: command()) :: command_result()
end
