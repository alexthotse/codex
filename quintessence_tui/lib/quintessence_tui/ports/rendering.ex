defmodule QuintessenceTUI.Ports.Rendering do
  @moduledoc "Port for UI rendering operations"

  @type render_context :: map()
  @type render_result :: {:ok, term()} | {:error, term()}

  @callback render_component(component :: atom(), context :: render_context()) :: render_result()
  @callback update_display(area :: atom(), content :: term()) :: render_result()
  @callback handle_resize(width :: integer(), height :: integer()) :: render_result()
  @callback get_display_info() :: map()
end
