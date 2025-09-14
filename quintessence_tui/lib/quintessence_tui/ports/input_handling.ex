defmodule QuintessenceTUI.Ports.InputHandling do
  @moduledoc "Port for user input processing"

  @type input_event :: {:key, term()} | {:mouse, term()} | {:paste, term()}
  @type input_result :: {:ok, term()} | {:error, term()}

  @callback process_input(event :: input_event()) :: input_result()
  @callback register_handler(type :: atom(), handler :: function()) :: :ok
  @callback get_input_mode() :: atom()
  @callback set_input_mode(mode :: atom()) :: :ok
end
