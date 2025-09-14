defmodule TUICore.Widgets.ChatWidget do
  @moduledoc """
  Main chat widget that integrates all TUI components.
  Handles message display, input, streaming responses, and conversation management.
  """

  use Termite.Widget

  alias TUICore.Handlers.BacktrackHandler
  alias TUICore.Renderers.MarkdownRenderer
  alias TUICore.Indicators.StatusIndicator
  alias TUICore.Overlays.PagerOverlay
  alias TUIFeatures.Input.InputHandler

  defstruct [
    :markdown_renderer,
    :status_indicator,
    :backtrack_handler,
    :pager_overlay,
    :input_handler,
    :transcript_lines,
    :current_mode,
    :width,
    :height,
    :input_buffer,
    :message_history,
    :is_task_running,
    :on_message_callback,
    :on_command_callback
  ]

  @type t :: %__MODULE__{
    markdown_renderer: MarkdownRenderer.t(),
    status_indicator: StatusIndicator.t(),
    backtrack_handler: BacktrackHandler.t(),
    pager_overlay: PagerOverlay.t(),
    input_handler: InputHandler.t(),
    transcript_lines: [String.t()],
    current_mode: :normal | :backtrack | :pager,
    width: non_neg_integer(),
    height: non_neg_integer(),
    input_buffer: String.t(),
    message_history: [String.t()],
    is_task_running: boolean(),
    on_message_callback: (String.t() -> any()) | nil,
    on_command_callback: (String.t() -> any()) | nil
  }

  @type mode :: :normal | :backtrack | :pager

  @doc """
  Creates a new ChatWidget with default settings.
  """
  def new(width \\ 80, height \\ 24) do
    %__MODULE__{
      markdown_renderer: MarkdownRenderer.new("", width, height),
      status_indicator: StatusIndicator.new(width, 3),
      backtrack_handler: BacktrackHandler.new([]),
      pager_overlay: PagerOverlay.new([], "TRANSCRIPT"),
      input_handler: InputHandler.new(),
      transcript_lines: [],
      current_mode: :normal,
      width: width,
      height: height,
      input_buffer: "",
      message_history: [],
      is_task_running: false,
      on_message_callback: nil,
      on_command_callback: nil
    }
  end

  @doc """
  Sets callback functions for handling messages and commands.
  """
  def set_callbacks(%__MODULE__{} = widget, on_message, on_command) do
    %{widget |
      on_message_callback: on_message,
      on_command_callback: on_command
    }
  end

  @doc """
  Sets the dimensions for the widget and all sub-components.
  """
  def set_dimensions(%__MODULE__{} = widget, width, height) do
    %{widget |
      width: width,
      height: height,
      markdown_renderer: MarkdownRenderer.set_dimensions(widget.markdown_renderer, width, height - 6),
      status_indicator: StatusIndicator.set_dimensions(widget.status_indicator, width, 3),
      pager_overlay: PagerOverlay.set_dimensions(widget.pager_overlay, width, height)
    }
  end

  @doc """
  Updates the input buffer (user typing).
  """
  def update_input(%__MODULE__{} = widget, input) do
    %{widget | input_buffer: input}
  end

  @doc """
  Submits the current input as a message.
  """
  def submit_message(%__MODULE__{} = widget) do
    if widget.input_buffer != "" do
      message = widget.input_buffer

      # Add to transcript
      new_lines = widget.transcript_lines ++ ["user: #{message}", ""]
      new_history = [message | widget.message_history]

      # Call callback if set
      if widget.on_message_callback do
        widget.on_message_callback.(message)
      end

      %{widget |
        input_buffer: "",
        transcript_lines: new_lines,
        message_history: new_history
      }
    else
      widget
    end
  end

  @doc """
  Adds a response message to the transcript.
  """
  def add_response(%__MODULE__{} = widget, response) do
    # Parse markdown and add to transcript
    markdown_lines = MarkdownRenderer.new(response, widget.width, widget.height)
                     |> MarkdownRenderer.render_to_lines()

    new_lines = widget.transcript_lines ++ ["assistant:"] ++ markdown_lines ++ [""]

    %{widget | transcript_lines: new_lines}
  end

  @doc """
  Starts a task (shows status indicator).
  """
  def start_task(%__MODULE__{} = widget, header \\ "Working") do
    %{widget |
      is_task_running: true,
      status_indicator: widget.status_indicator
                        |> StatusIndicator.start_timer()
                        |> StatusIndicator.update_header(header)
    }
  end

  @doc """
  Stops the current task.
  """
  def stop_task(%__MODULE__{} = widget) do
    %{widget |
      is_task_running: false,
      status_indicator: StatusIndicator.stop_timer(widget.status_indicator)
    }
  end

  @doc """
  Updates the status indicator with token usage.
  """
  def update_token_usage(%__MODULE__{} = widget, input_tokens, output_tokens) do
    %{widget |
      status_indicator: StatusIndicator.update_token_usage(
        widget.status_indicator,
        input_tokens,
        output_tokens
      )
    }
  end

  @doc """
  Activates backtrack mode for conversation editing.
  """
  def activate_backtrack(%__MODULE__{} = widget) do
    backtrack_handler = BacktrackHandler.activate(widget.backtrack_handler, 1)
    %{widget |
      current_mode: :backtrack,
      backtrack_handler: backtrack_handler
    }
  end

  @doc """
  Activates pager mode for full-screen content viewing.
  """
  def activate_pager(%__MODULE__{} = widget, title \\ "CONTENT") do
    pager_overlay = widget.pager_overlay
                   |> PagerOverlay.set_content(widget.transcript_lines, title)
                   |> PagerOverlay.activate()

    %{widget |
      current_mode: :pager,
      pager_overlay: pager_overlay
    }
  end

  @doc """
  Handles keyboard events based on current mode.
  """
  def handle_event(%__MODULE__{current_mode: :normal} = widget, event) do
    handle_normal_mode(widget, event)
  end

  def handle_event(%__MODULE__{current_mode: :backtrack} = widget, event) do
    handle_backtrack_mode(widget, event)
  end

  def handle_event(%__MODULE__{current_mode: :pager} = widget, event) do
    handle_pager_mode(widget, event)
  end

  # Normal mode event handling
  defp handle_normal_mode(widget, event) do
    # Convert Termite event to input string
    input = case event do
      {:key, {:escape, []}} -> "\e"
      {:key, {:enter, []}} -> "\r"
      {:key, {:char, char}} -> char
      {:key, {:backspace, []}} -> "\b"
      {:key, {:arrow_up, []}} -> "\e[A"
      {:key, {:arrow_down, []}} -> "\e[B"
      {:key, {:arrow_left, []}} -> "\e[D"
      {:key, {:arrow_right, []}} -> "\e[C"
      {:key, {:tab, []}} -> "\t"
      _ -> nil
    end

    if input do
      new_input_handler = InputHandler.handle_input(widget.input_handler, input)
      new_widget = %{widget | input_handler: new_input_handler}

      # Sync input buffer
      new_widget = %{new_widget | input_buffer: InputHandler.get_buffer(new_input_handler)}

      # Handle special cases
      case input do
        "\e" ->
          # Check for double escape
          {activate_backtrack(new_widget), :mode_changed}
        "\r" ->
          {submit_message(new_widget), :message_submitted}
        _ ->
          {new_widget, :input_updated}
      end
    else
      {widget, :not_handled}
    end
  end

  # Backtrack mode event handling
  defp handle_backtrack_mode(widget, event) do
    {backtrack_handler, result} = BacktrackHandler.handle_event(widget.backtrack_handler, event)

    case result do
      :exit_backtrack ->
        {%{widget | current_mode: :normal, backtrack_handler: backtrack_handler}, :mode_changed}

      {:selected, text} ->
        new_widget = %{widget |
          current_mode: :normal,
          backtrack_handler: backtrack_handler,
          input_buffer: text
        }
        {new_widget, {:text_selected, text}}

      _ ->
        {%{widget | backtrack_handler: backtrack_handler}, result}
    end
  end

  # Pager mode event handling
  defp handle_pager_mode(widget, event) do
    {pager_overlay, result} = PagerOverlay.handle_event(widget.pager_overlay, event)

    case result do
      :exit ->
        {%{widget | current_mode: :normal, pager_overlay: pager_overlay}, :mode_changed}

      _ ->
        {%{widget | pager_overlay: pager_overlay}, result}
    end
  end

  @doc """
  Renders the chat widget based on current mode.
  """
  def render(%__MODULE__{current_mode: :normal} = widget, context) do
    render_normal_mode(widget, context)
  end

  def render(%__MODULE__{current_mode: :backtrack} = widget, context) do
    render_backtrack_mode(widget, context)
  end

  def render(%__MODULE__{current_mode: :pager} = widget, context) do
    render_pager_mode(widget, context)
  end

  # Normal mode rendering
  defp render_normal_mode(widget, _context) do
    # Calculate layout
    status_height = StatusIndicator.desired_height(widget.status_indicator)
    transcript_height = widget.height - status_height - 3  # 3 for input area

    # Render transcript
    transcript_content = Enum.join(widget.transcript_lines, "\n")
    transcript_renderer = MarkdownRenderer.update_text(widget.markdown_renderer, transcript_content)
    transcript_widgets = MarkdownRenderer.render(transcript_renderer, %{width: widget.width, height: transcript_height})

    # Position transcript
    transcript_widgets = Enum.map(transcript_widgets, fn widget ->
      %{widget | y: widget.y}
    end)

    # Render status indicator
    status_widgets = StatusIndicator.render(widget.status_indicator, %{width: widget.width, height: status_height})
    status_widgets = Enum.map(status_widgets, fn widget ->
      %{widget | y: widget.y + transcript_height}
    end)

    # Render input area
    input_y = transcript_height + status_height

    # Get suggestions and metadata
    suggestions = InputHandler.get_suggestions(widget.input_handler)
    metadata = InputHandler.get_metadata(widget.input_handler)
    mode = InputHandler.get_mode(widget.input_handler)

    # Build input display
    input_display = case mode do
      :file_search ->
        "> #{widget.input_buffer}_ [FILE SEARCH]"
      :command_completion ->
        "> #{widget.input_buffer}_ [COMMAND]"
      _ ->
        "> #{widget.input_buffer}_"
    end

    input_widgets = [
      Termite.Text.new(
        content: input_display,
        x: 0,
        y: input_y,
        width: widget.width,
        style: [foreground: :green, background: :black, bold: true]
      )
    ]

    # Add suggestions if any
    {input_widgets, next_y} = if suggestions != [] and length(suggestions) > 0 do
      suggestion_text = "Suggestions: " <> Enum.join(Enum.take(suggestions, 5), " | ")
      suggestion_widget = Termite.Text.new(
        content: suggestion_text,
        x: 0,
        y: input_y + 1,
        width: widget.width,
        style: [foreground: :yellow, background: :black, dim: true]
      )
      {input_widgets ++ [suggestion_widget], input_y + 2}
    else
      {input_widgets, input_y + 1}
    end

    # Add help text
    help_text = case mode do
      :file_search ->
        "Tab/Enter: select • Esc: cancel • ↑↓: navigate"
      :command_completion ->
        "Tab: complete • Esc: cancel"
      _ ->
        "Enter: send • Esc Esc: backtrack • /: command • @: file search"
    end

    help_widget = Termite.Text.new(
      content: help_text,
      x: 0,
      y: next_y,
      width: widget.width,
      style: [foreground: :white, background: :blue, dim: true]
    )

    input_widgets = input_widgets ++ [help_widget]

    transcript_widgets ++ status_widgets ++ input_widgets
  end

  # Backtrack mode rendering
  defp render_backtrack_mode(widget, context) do
    # Render normal content first
    normal_widgets = render_normal_mode(%{widget | current_mode: :normal}, context)

    # Add backtrack overlay
    backtrack_widgets = BacktrackHandler.render(widget.backtrack_handler, context)

    normal_widgets ++ backtrack_widgets
  end

  # Pager mode rendering
  defp render_pager_mode(widget, context) do
    PagerOverlay.render(widget.pager_overlay, context)
  end

  @doc """
  Gets the current mode.
  """
  def current_mode(%__MODULE__{} = widget) do
    widget.current_mode
  end

  @doc """
  Gets the current input buffer.
  """
  def input_buffer(%__MODULE__{} = widget) do
    widget.input_buffer
  end

  @doc """
  Gets the transcript lines.
  """
  def transcript_lines(%__MODULE__{} = widget) do
    widget.transcript_lines
  end

  @doc """
  Checks if a task is currently running.
  """
  def task_running?(%__MODULE__{} = widget) do
    widget.is_task_running
  end

  @doc """
  Gets the message history.
  """
  def message_history(%__MODULE__{} = widget) do
    widget.message_history
  end

  @doc """
  Attaches an image file to the input.
  """
  def attach_image(%__MODULE__{} = widget, image_path) do
    new_input_handler = InputHandler.attach_image(widget.input_handler, image_path)
    %{widget | input_handler: new_input_handler}
  end

  @doc """
  Processes CLI arguments for images.
  """
  def process_cli_images(%__MODULE__{} = widget, args) do
    new_input_handler = InputHandler.process_cli_images(widget.input_handler, args)
    %{widget | input_handler: new_input_handler}
  end

  @doc """
  Gets attached images' base64 data.
  """
  def get_attached_images(%__MODULE__{} = widget) do
    InputHandler.get_attached_images(widget.input_handler)
  end

  @doc """
  Gets the current input handler state.
  """
  def get_input_handler(%__MODULE__{} = widget) do
    widget.input_handler
  end
end
