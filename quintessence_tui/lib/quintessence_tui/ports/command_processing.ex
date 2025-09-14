defmodule QuintessenceTUI.Ports.CommandProcessing do
  @moduledoc "Port for command interpretation and execution"

  @type command :: String.t()
  @type command_result :: {:ok, term()} | {:error, term()}

  @callback parse_command(input :: String.t()) :: {:ok, command()} | {:error, term()}
  @callback execute_command(command :: command(), context :: map()) :: command_result()
  @callback get_available_commands() :: [String.t()]
  @callback get_command_help(command :: String.t()) :: String.t()
end
