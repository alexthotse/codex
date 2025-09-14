defmodule TUICore.Indicators.StatusIndicator do
  @moduledoc """
  Real-time status indicator that shows the latest log line emitted by the application
  while the agent is processing a long-running task. Displays token usage, elapsed time,
  and connection status.
  """

  use Termite.Widget

  alias TUICore.AtomicDesign.{Atoms, Molecules}

  defstruct [
    :header,
    :queued_messages,
    :elapsed_seconds,
    :start_time,
    :is_paused,
    :paused_duration,
    :token_usage,
    :connection_status,
    :width,
    :height
  ]

  @type t :: %__MODULE__{
    header: String.t(),
    queued_messages: [String.t()],
    elapsed_seconds: non_neg_integer(),
    start_time: DateTime.t() | nil,
    is_paused: boolean(),
    paused_duration: non_neg_integer(),
    token_usage: %{input: non_neg_integer(), output: non_neg_integer(), total: non_neg_integer()} | nil,
    connection_status: :connected | :disconnected | :connecting,
    width: non_neg_integer(),
    height: non_neg_integer()
  }

  @doc """
  Creates a new StatusIndicator.
  """
  def new(width \\ 80, height \\ 3) do
    %__MODULE__{
      header: "Working",
      queued_messages: [],
      elapsed_seconds: 0,
      start_time: nil,
      is_paused: false,
      paused_duration: 0,
      token_usage: nil,
      connection_status: :connected,
      width: width,
      height: height
    }
  end

  @doc """
  Starts the timer for elapsed time tracking.
  """
  def start_timer(%__MODULE__{} = indicator) do
    %{indicator | start_time: DateTime.utc_now(), elapsed_seconds: 0, is_paused: false}
  end

  @doc """
  Stops the timer.
  """
  def stop_timer(%__MODULE__{} = indicator) do
    %{indicator | start_time: nil, elapsed_seconds: 0, is_paused: false, paused_duration: 0}
  end

  @doc """
  Pauses the timer.
  """
  def pause_timer(%__MODULE__{} = indicator) do
    if indicator.start_time && !indicator.is_paused do
      now = DateTime.utc_now()
      elapsed = DateTime.diff(now, indicator.start_time, :second)
      %{indicator |
        is_paused: true,
        elapsed_seconds: elapsed,
        paused_duration: elapsed
      }
    else
      indicator
    end
  end

  @doc """
  Resumes the timer.
  """
  def resume_timer(%__MODULE__{} = indicator) do
    if indicator.is_paused do
      %{indicator | is_paused: false, start_time: DateTime.utc_now()}
    else
      indicator
    end
  end

  @doc """
  Updates the animated header text.
  """
  def update_header(%__MODULE__{} = indicator, header) do
    %{indicator | header: header}
  end

  @doc """
  Updates the queued messages to display.
  """
  def update_queued_messages(%__MODULE__{} = indicator, messages) do
    %{indicator | queued_messages: messages}
  end

  @doc """
  Updates the token usage information.
  """
  def update_token_usage(%__MODULE__{} = indicator, input_tokens, output_tokens) do
    total = input_tokens + output_tokens
    %{indicator |
      token_usage: %{
        input: input_tokens,
        output: output_tokens,
        total: total
      }
    }
  end

  @doc """
  Updates the connection status.
  """
  def update_connection_status(%__MODULE__{} = indicator, status) do
    %{indicator | connection_status: status}
  end

  @doc """
  Sets the dimensions for rendering.
  """
  def set_dimensions(%__MODULE__{} = indicator, width, height) do
    %{indicator | width: width, height: height}
  end

  @doc """
  Gets the current elapsed time in seconds.
  """
  def get_elapsed_seconds(%__MODULE__{} = indicator) do
    case {indicator.start_time, indicator.is_paused} do
      {nil, _} -> indicator.elapsed_seconds
      {_, true} -> indicator.paused_duration
      {start_time, false} ->
        now = DateTime.utc_now()
        elapsed = DateTime.diff(now, start_time, :second)
        elapsed + indicator.paused_duration
    end
  end

  @doc """
  Renders the status indicator as Termite widgets using atomic design components.
  """
  def render(%__MODULE__{} = indicator, _context) do
    elapsed = get_elapsed_seconds(indicator)
    elapsed_formatted = format_elapsed_time(elapsed)

    # Main status line using molecules
    connection_icon = case indicator.connection_status do
      :connected -> :connection_good
      :connecting -> :connection_pending
      :disconnected -> :connection_bad
      _ -> :connection_bad
    end

    header_text = if indicator.is_paused, do: "Paused", else: indicator.header || "Working"
    status_line = Molecules.status_display(connection_icon, "#{header_text} (#{elapsed_formatted})", nil, width: indicator.width, x: 0, y: 0)

    # Token usage using atoms
    token_widgets = if indicator.token_usage do
      token_text = "[#{indicator.token_usage.input}↑ #{indicator.token_usage.output}↓ #{indicator.token_usage.total}∑ tokens]"
      [Atoms.text(token_text, :caption, color: :muted, x: indicator.width - String.length(token_text), y: 0)]
    else
      []
    end

    # Queued messages using atoms
    message_widgets = indicator.queued_messages
    |> Enum.take(2)
    |> Enum.with_index()
    |> Enum.map(fn {message, index} ->
      Atoms.text("  ↳ #{message}", :caption, color: :muted, x: 0, y: index + 1, width: indicator.width)
    end)

    # Interrupt hint
    hint_widget = [Atoms.text("  [Esc to interrupt]", :caption, color: :muted, x: 0, y: length(message_widgets) + 1)]

    status_line ++ token_widgets ++ message_widgets ++ hint_widget
  end

  # Private helper functions

  defp build_status_line(indicator, elapsed_formatted) do
    header = indicator.header
    connection_icon = connection_status_icon(indicator.connection_status)
    token_info = format_token_info(indicator.token_usage)

    "#{connection_icon} #{header} (#{elapsed_formatted}) #{token_info} [Esc to interrupt]"
  end

  defp build_message_lines(indicator) do
    indicator.queued_messages
    |> Enum.take(3)  # Limit to 3 messages
    |> Enum.map(&"  ↳ #{&1}")
    |> Enum.concat(if length(indicator.queued_messages) > 3 do
      ["  … and #{length(indicator.queued_messages) - 3} more"]
    else
      []
    end)
    |> Enum.concat(if indicator.queued_messages != [] do
      ["  [Alt+↑ to edit queued messages]"]
    else
      []
    end)
  end

  defp connection_status_icon(status) do
    case status do
      :connected -> "🟢"
      :connecting -> "🟡"
      :disconnected -> "🔴"
    end
  end

  defp format_elapsed_time(seconds) do
    cond do
      seconds < 60 ->
        "#{seconds}s"
      seconds < 3600 ->
        minutes = div(seconds, 60)
        secs = rem(seconds, 60)
        "#{minutes}m#{String.pad_leading(Integer.to_string(secs), 2, "0")}s"
      true ->
        hours = div(seconds, 3600)
        minutes = div(rem(seconds, 3600), 60)
        secs = rem(seconds, 60)
        "#{hours}h#{String.pad_leading(Integer.to_string(minutes), 2, "0")}m#{String.pad_leading(Integer.to_string(secs), 2, "0")}s"
    end
  end

  defp format_token_info(nil), do: ""
  defp format_token_info(%{input: input, output: output, total: total}) do
    "[#{input}↑ #{output}↓ #{total}∑ tokens]"
  end

  @doc """
  Handles keyboard events for the status indicator.
  """
  def handle_event(%__MODULE__{} = indicator, {:key, {:escape, []}}) do
    # Interrupt current operation
    {indicator, :interrupt}
  end

  def handle_event(%__MODULE__{} = indicator, {:key, {:up, [:alt]}}) do
    # Navigate queued messages
    if indicator.queued_messages != [] do
      {indicator, {:edit_queued, hd(indicator.queued_messages)}}
    else
      {indicator, :not_handled}
    end
  end

  def handle_event(indicator, _event) do
    {indicator, :not_handled}
  end

  @doc """
  Gets the desired height for the status indicator based on content.
  """
  def desired_height(%__MODULE__{} = indicator) do
    base_height = 1  # Status line

    message_height = indicator.queued_messages
                     |> Enum.take(3)
                     |> length()

    extra_height = if length(indicator.queued_messages) > 3 do 1 else 0 end
    hint_height = if indicator.queued_messages != [] do 1 else 0 end

    base_height + message_height + extra_height + hint_height
  end

  @doc """
  Creates an animated shimmer effect for the header text.
  """
  def shimmer_header(header, frame) do
    # Simple animation by cycling through different styles
    styles = [
      [bold: true],
      [bold: true, underline: true],
      [bold: true, italic: true],
      [bold: true, reverse: true]
    ]

    style_index = rem(frame, length(styles))
    style = Enum.at(styles, style_index)

    {header, style}
  end
end
