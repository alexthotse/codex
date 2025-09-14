defmodule QuintessenceTUI.Ports.UIStateManagement do
  @moduledoc "Port for UI state persistence and retrieval"

  @type state :: map()
  @type state_result :: {:ok, state()} | {:error, term()}

  @callback save_state(key :: String.t(), state :: state()) :: state_result()
  @callback load_state(key :: String.t()) :: state_result()
  @callback delete_state(key :: String.t()) :: state_result()
  @callback list_states() :: [String.t()]
end
