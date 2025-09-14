defmodule TUICore.Handlers.BacktrackHandler do
  @moduledoc """
  Handles Esc-Esc functionality for conversation editing.
  Provides transcript preview overlay and fork conversation capability.
  """

  use Termite.Widget

  alias TUICore.Renderers.MarkdownRenderer

  defstruct [
    :transcript_lines,
    :current_highlight,
    :backtrack_step,
    :is_active,
    :on_select_callback
  ]

  @type t :: %__MODULE__{
    transcript_lines: [String.t()],
    current_highlight: {non_neg_integer(), non_neg_integer()} | nil,
    backtrack_step: non_neg_integer(),
    is_active: boolean(),
    on_select_callback: (String.t() -> any()) | nil
  }

  @doc """
  Creates a new BacktrackHandler.
  """
  def new(transcript_lines, on_select_callback \\ nil) do
    %__MODULE__{
      transcript_lines: transcript_lines,
      current_highlight: nil,
      backtrack_step: 0,
      is_active: false,
      on_select_callback: on_select_callback
    }
  end

  @doc """
  Activates the backtrack handler with the given step.
  """
  def activate(%__MODULE__{} = handler, step) do
    normalized_step = normalize_backtrack_step(handler.transcript_lines, step)
    highlight_range = highlight_range_for_step(handler.transcript_lines, normalized_step)

    %{handler |
      backtrack_step: normalized_step,
      current_highlight: highlight_range,
      is_active: true
    }
  end

  @doc """
  Deactivates the backtrack handler.
  """
  def deactivate(%__MODULE__{} = handler) do
    %{handler | is_active: false, current_highlight: nil, backtrack_step: 0}
  end

  @doc """
  Gets the text of the currently highlighted message.
  """
  def get_highlighted_text(%__MODULE__{transcript_lines: lines, current_highlight: {start, end}}) do
    lines
    |> Enum.slice(start..end)
    |> Enum.join("\n")
  end

  def get_highlighted_text(_), do: nil

  @doc """
  Handles keyboard events for backtrack navigation.
  """
  def handle_event(%__MODULE__{is_active: false} = handler, _event), do: {handler, :not_handled}

  def handle_event(%__MODULE__{} = handler, {:key, {:escape, []}}) do
    # Double escape - exit backtrack mode
    {deactivate(handler), :exit_backtrack}
  end

  def handle_event(%__MODULE__{} = handler, {:key, {:enter, []}}) do
    # Select the current message
    case get_highlighted_text(handler) do
      nil -> {handler, :not_handled}
      text ->
        if handler.on_select_callback do
          handler.on_select_callback.(text)
        end
        {deactivate(handler), {:selected, text}}
    end
  end

  def handle_event(%__MODULE__{} = handler, {:key, {:up, []}}) do
    # Navigate to previous message
    new_step = handler.backtrack_step + 1
    {activate(handler, new_step), :navigated}
  end

  def handle_event(%__MODULE__{} = handler, {:key, {:down, []}}) do
    # Navigate to next message
    new_step = max(handler.backtrack_step - 1, 1)
    {activate(handler, new_step), :navigated}
  end

  def handle_event(handler, _event), do: {handler, :not_handled}

  @doc """
  Renders the backtrack overlay.
  """
  def render(%__MODULE__{is_active: false}, _context), do: []

  def render(%__MODULE__{} = handler, context) do
    width = context.width
    height = context.height

    # Create overlay background
    background = Termite.Rectangle.new(
      x: 0,
      y: 0,
      width: width,
      height: height,
      style: [background: :black, opacity: 0.8]
    )

    # Create transcript preview
    preview_lines = render_transcript_preview(handler, width - 4, height - 4)

    # Position preview in center
    preview_x = div(width - (width - 4), 2)
    preview_y = div(height - (height - 4), 2)

    preview = Termite.Text.new(
      content: preview_lines,
      x: preview_x,
      y: preview_y,
      width: width - 4,
      height: height - 4,
      style: [foreground: :white, background: :blue]
    )

    # Add instructions at bottom
    instructions = Termite.Text.new(
      content: "↑/↓ Navigate • Enter Select • Esc Exit",
      x: preview_x,
      y: preview_y + height - 6,
      width: width - 4,
      style: [foreground: :yellow, background: :blue]
    )

    [background, preview, instructions]
  end

  # Private functions

  defp normalize_backtrack_step(lines, step) do
    user_messages = count_user_messages(lines)

    cond do
      step == 0 -> 0
      user_messages == 0 -> 0
      step > user_messages -> 1  # Wrap to most recent
      true -> step
    end
  end

  defp count_user_messages(lines) do
    lines
    |> Enum.count(&String.contains?(&1, "user:"))
  end

  defp highlight_range_for_step(lines, step) do
    if step == 0 do
      nil
    else
      find_nth_user_message_range(lines, step)
    end
  end

  defp find_nth_user_message_range(lines, n) do
    lines
    |> Enum.with_index()
    |> Enum.reduce({0, nil, nil}, fn {line, index}, {count, start, _end} ->
      cond do
        String.contains?(line, "user:") ->
          new_count = count + 1
          if new_count == n do
            {new_count, index, find_message_end(lines, index)}
          else
            {new_count, start, nil}
          end
        start != nil and _end == nil and String.trim(line) == "" ->
          {count, start, index}
        true ->
          {count, start, _end}
      end
    end)
    |> case do
      {_count, start, _end} when start != nil and _end != nil -> {start, _end}
      _ -> nil
    end
  end

  defp find_message_end(lines, start_index) do
    lines
    |> Enum.drop(start_index + 1)
    |> Enum.with_index()
    |> Enum.find_value(fn {line, offset} ->
      if String.trim(line) == "" do
        start_index + offset + 1
      else
        nil
      end
    end)
    |> case do
      nil -> length(lines) - 1
      end_index -> end_index
    end
  end

  defp render_transcript_preview(handler, width, height) do
    handler.transcript_lines
    |> Enum.with_index()
    |> Enum.map(fn {line, index} ->
      style = if in_highlight_range?(index, handler.current_highlight) do
        [background: :yellow, foreground: :black, bold: true]
      else
        [foreground: :white]
      end

      String.slice(line, 0, width - 2) <> "\n"
    end)
    |> Enum.join()
  end

  defp in_highlight_range?(index, {start, end}), do: index >= start and index <= end
  defp in_highlight_range?(_index, _range), do: false
end