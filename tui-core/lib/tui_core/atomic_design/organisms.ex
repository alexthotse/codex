defmodule TUICore.AtomicDesign.Organisms do
  @moduledoc """
  Atomic design organisms - complex UI components combining molecules and atoms.

  Organisms are complex UI components that form distinct sections of an interface.
  They combine molecules and atoms to create reusable, functional components
  that serve specific interaction patterns.
  """

  use Termite.Widget

  alias TUICore.AtomicDesign.{Atoms, Molecules}

  @doc """
  Creates an enhanced chat widget organism - main chat interface with transcript, input, and status.

  ## Examples

      iex> Organisms.chat_widget([], "Hello", %{width: 80, height: 24})
      # Basic chat widget

      iex> Organisms.chat_widget([{"user", "Hi"}, {"assistant", "Hello!"}], "", %{width: 80, height: 24, task_running: true})
      # Chat widget with messages and active task
  """
  def chat_widget(messages, input_buffer, context) do
    width = context.width
    height = context.height
    task_running = Map.get(context, :task_running, false)
    status_info = Map.get(context, :status_info, %{})
    suggestions = Map.get(context, :suggestions, [])
    mode = Map.get(context, :mode, :normal)

    # Calculate layout
    status_height = if task_running, do: 3, else: 0
    input_height = 2
    transcript_height = height - status_height - input_height

    widgets = []

    # Transcript area (top)
    transcript_widgets = render_transcript(messages, width, transcript_height, 0)
    widgets = widgets ++ transcript_widgets

    # Status indicator (middle, if active)
    if task_running do
      status_widgets = render_status_indicator(status_info, width, status_height, transcript_height)
      widgets = widgets ++ status_widgets
    end

    # Input area (bottom)
    input_y = if task_running, do: transcript_height + status_height, else: transcript_height
    input_widgets = render_input_area(input_buffer, suggestions, mode, width, input_height, input_y)
    widgets = widgets ++ input_widgets

    widgets
  end

  @doc """
  Creates an advanced status indicator organism - shows real-time status with multiple metrics.

  ## Examples

      iex> Organisms.status_indicator(%{elapsed: 45, tokens: %{input: 100, output: 50}, connection: :connected})
      # Status indicator with time, tokens, and connection

      iex> Organisms.status_indicator(%{elapsed: 120, paused: true, messages: ["Processing...", "Almost done"]})
      # Paused status with queued messages
  """
  def status_indicator(status_info, width \\ 80, height \\ 3, y_offset \\ 0) do
    elapsed = Map.get(status_info, :elapsed, 0)
    tokens = Map.get(status_info, :tokens, %{input: 0, output: 0, total: 0})
    connection = Map.get(status_info, :connection, :connected)
    paused = Map.get(status_info, :paused, false)
    messages = Map.get(status_info, :messages, [])

    # Header with connection status and elapsed time
    connection_icon = case connection do
      :connected -> :connection_good
      :connecting -> :connection_pending
      :disconnected -> :connection_bad
      _ -> :connection_bad
    end

    header_text = if paused, do: "Paused", else: "Working"
    elapsed_formatted = format_elapsed_time(elapsed)

    header_widget = Molecules.status_display(connection_icon, "#{header_text} (#{elapsed_formatted})", nil, width: width, x: 0, y: y_offset)

    # Token usage
    token_text = "[#{tokens.input}↑ #{tokens.output}↓ #{tokens.total}∑ tokens]"
    token_widget = Atoms.text(token_text, :caption, color: :muted, x: width - String.length(token_text), y: y_offset)

    # Queued messages (if any)
    message_widgets = if messages != [] do
      Enum.with_index(messages)
      |> Enum.take(2)  # Limit to 2 messages
      |> Enum.map(fn {message, index} ->
        Atoms.text("  ↳ #{message}", :caption, color: :muted, x: 0, y: y_offset + index + 1, width: width)
      end)
    else
      []
    end

    # Interrupt hint
    hint_widget = Atoms.text("  [Esc to interrupt]", :caption, color: :muted, x: 0, y: y_offset + length(message_widgets) + 1)

    header_widget ++ [token_widget] ++ message_widgets ++ [hint_widget]
  end

  @doc """
  Creates a sophisticated pager overlay organism - full-screen content viewer with advanced features.

  ## Examples

      iex> Organisms.pager_overlay(["Line 1", "Line 2"], "README", %{width: 80, height: 24, search_query: "example"})
      # Pager with search active

      iex> Organisms.pager_overlay(content_lines, "LOG", %{width: 80, height: 24, scroll_offset: 50})
      # Pager scrolled to line 50
  """
  def pager_overlay(content_lines, title, context) do
    width = context.width
    height = context.height
    scroll_offset = Map.get(context, :scroll_offset, 0)
    search_query = Map.get(context, :search_query)
    current_search_index = Map.get(context, :current_search_index, 0)

    # Header
    header_text = " / #{title} / "
    header_padding = div(width - String.length(header_text), 2)
    header_full = String.duplicate(" ", header_padding) <> header_text <> String.duplicate(" ", width - header_padding - String.length(header_text))
    header_widget = Atoms.text(header_full, :emphasis, color: :primary, background: :surface, x: 0, y: 0, width: width)

    # Content area
    content_height = height - 4  # Header + footer + padding
    visible_lines = get_visible_content(content_lines, scroll_offset, content_height)

    content_widgets = visible_lines
    |> Enum.with_index()
    |> Enum.map(fn {line, index} ->
      # Highlight search matches
      if search_query && String.contains?(String.downcase(line), String.downcase(search_query)) do
        Atoms.text(line, :body, color: :primary, background: :warning, x: 0, y: index + 1, width: width)
      else
        Atoms.text(line, :body, x: 0, y: index + 1, width: width)
      end
    end)

    # Fill remaining space
    empty_lines = max(0, content_height - length(visible_lines))
    empty_widgets = if empty_lines > 0 do
      Enum.map(0..(empty_lines - 1), fn index ->
        Atoms.text("~", :caption, color: :muted, x: 0, y: length(content_widgets) + index + 1)
      end)
    else
      []
    end

    # Footer with controls and info
    footer_widgets = render_pager_footer(width, height, scroll_offset, length(content_lines), search_query, current_search_index)

    [header_widget] ++ content_widgets ++ empty_widgets ++ footer_widgets
  end

  @doc """
  Creates an enhanced input handler organism - multi-modal input with suggestions and validation.

  ## Examples

      iex> Organisms.input_handler("user input", %{mode: :normal, suggestions: ["hello", "help"]})
      # Normal input with suggestions

      iex> Organisms.input_handler("@readme", %{mode: :file_search, search_results: ["README.md", "readme.txt"]})
      # File search mode with results
  """
  def input_handler(buffer, context) do
    mode = Map.get(context, :mode, :normal)
    suggestions = Map.get(context, :suggestions, [])
    search_results = Map.get(context, :search_results, [])
    width = Map.get(context, :width, 80)
    y = Map.get(context, :y, 0)

    # Input field
    prompt = case mode do
      :file_search -> "@"
      :command_completion -> "/"
      _ -> "> "
    end

    mode_indicator = case mode do
      :file_search -> " [FILE SEARCH]"
      :command_completion -> " [COMMAND]"
      _ -> ""
    end

    input_display = "#{prompt}#{buffer}_#{mode_indicator}"
    input_widget = Atoms.text(input_display, :body, color: :primary, x: 0, y: y, width: width)

    widgets = [input_widget]

    # Suggestions or search results
    if suggestions != [] || search_results != [] do
      items = if mode == :file_search, do: search_results, else: suggestions
      items = Enum.take(items, 5)  # Limit to 5

      suggestion_widgets = Enum.with_index(items)
      |> Enum.map(fn {item, index} ->
        marker = if mode == :file_search, do: "  ", else: " • "
        Atoms.text("#{marker}#{item}", :caption, color: :accent, x: 0, y: y + index + 1, width: width)
      end)

      widgets = widgets ++ suggestion_widgets
    end

    # Help text
    help_text = case mode do
      :file_search -> "↑↓ navigate • Tab/Enter select • Esc cancel"
      :command_completion -> "↑↓ navigate • Tab complete • Esc cancel"
      _ -> "Enter send • Esc×2 backtrack • / command • @ file search"
    end

    help_widget = Atoms.text(help_text, :caption, color: :muted, background: :surface, x: 0, y: y + 1 + length(suggestions) + length(search_results), width: width)

    widgets ++ [help_widget]
  end

  @doc """
  Creates a navigation sidebar organism - organized menu system with sections.

  ## Examples

      iex> Organisms.nav_sidebar([{"Chat", :chat}, {"Settings", :settings}], :chat, %{width: 20, height: 24})
      # Navigation sidebar with Chat active

      iex> Organisms.nav_sidebar(sections, :files, %{width: 25, height: 24, collapsed: false})
      # Expanded navigation sidebar
  """
  def nav_sidebar(sections, active_section, context) do
    width = context.width
    height = context.height
    collapsed = Map.get(context, :collapsed, false)

    if collapsed do
      # Show only icons
      sections
      |> Enum.with_index()
      |> Enum.map(fn {{_label, icon}, index} ->
        active = icon == active_section
        color = if active, do: :primary, else: :muted
        Atoms.icon(icon, color: color, x: 0, y: index * 2)
      end)
    else
      # Show full navigation
      sections
      |> Enum.with_index()
      |> Enum.map(fn {{label, icon}, index} ->
        active = icon == active_section
        Molecules.nav_item(icon, label, active: active, width: width, x: 0, y: index * 2)
      end)
      |> List.flatten()
    end
  end

  @doc """
  Creates a modal dialog organism - overlay dialog with title, content, and actions.

  ## Examples

      iex> Organisms.modal_dialog("Confirm", "Delete file?", ["Yes", "No"], %{width: 60, height: 10})
      # Confirmation dialog

      iex> Organisms.modal_dialog("Error", "Connection failed", ["Retry", "Cancel"], %{width: 50, height: 8, type: :error})
      # Error dialog
  """
  def modal_dialog(title, content, buttons, context) do
    width = context.width
    height = context.height
    type = Map.get(context, :type, :info)
    x = Map.get(context, :x, 0)
    y = Map.get(context, :y, 0)

    # Border
    border_color = case type do
      :error -> :error
      :warning -> :warning
      :success -> :success
      _ -> :info
    end

    border_widgets = Atoms.border(:double, width, height, color: border_color, x: x, y: y)

    # Title
    title_widget = Atoms.text(" #{title} ", :emphasis, color: :primary, x: x + 1, y: y, width: width - 2)

    # Content (simple single line for now)
    content_widget = Atoms.text(" #{content} ", :body, x: x + 1, y: y + 2, width: width - 2)

    # Buttons
    button_widgets = buttons
    |> Enum.with_index()
    |> Enum.map(fn {button_text, index} ->
      button_x = x + 2 + index * (String.length(button_text) + 4)
      Atoms.button(button_text, :primary, x: button_x, y: y + height - 2)
    end)

    border_widgets ++ [title_widget, content_widget] ++ button_widgets
  end

  @doc """
  Creates a data table organism - structured data display with headers and rows.

  ## Examples

      iex> Organisms.data_table(["Name", "Status", "Size"], [["file1.txt", "Ready", "1.2MB"]], %{width: 60})
      # Simple table with headers and one row

      iex> Organisms.data_table(headers, rows, %{width: 80, selectable: true, selected_row: 1})
      # Selectable table with row 1 selected
  """
  def data_table(headers, rows, context) do
    width = context.width
    selectable = Map.get(context, :selectable, false)
    selected_row = Map.get(context, :selected_row)
    x = Map.get(context, :x, 0)
    y = Map.get(context, :y, 0)

    widgets = []

    # Calculate column widths
    num_columns = length(headers)
    col_width = div(width, num_columns)

    # Headers
    header_widgets = headers
    |> Enum.with_index()
    |> Enum.map(fn {header, index} ->
      Atoms.text(header, :emphasis, x: x + index * col_width, y: y, width: col_width)
    end)

    widgets = widgets ++ header_widgets

    # Separator
    separator_widget = Atoms.divider(:horizontal, width, x: x, y: y + 1)
    widgets = widgets ++ [separator_widget]

    # Rows
    row_widgets = rows
    |> Enum.with_index()
    |> Enum.map(fn {row, row_index} ->
      row_y = y + row_index + 2
      is_selected = selectable && selected_row == row_index

      row
      |> Enum.with_index()
      |> Enum.map(fn {cell, col_index} ->
        style = if is_selected, do: :emphasis, else: :body
        color = if is_selected, do: :primary, else: :secondary
        Atoms.text(cell, style, color: color, x: x + col_index * col_width, y: row_y, width: col_width)
      end)
    end)
    |> List.flatten()

    widgets ++ row_widgets
  end

  # Private helper functions

  defp render_transcript(messages, width, height, y_offset) do
    # Simple message rendering (would integrate with markdown renderer in real implementation)
    messages
    |> Enum.take(height)  # Simple truncation
    |> Enum.with_index()
    |> Enum.map(fn {{role, content}, index} ->
      prefix = case role do
        "user" -> ">"
        "assistant" -> "<"
        _ -> "•"
      end

      # Truncate long messages
      display_content = if String.length(content) > width - 4 do
        String.slice(content, 0..width - 8) <> "..."
      else
        content
      end

      Atoms.text("#{prefix} #{display_content}", :body, x: 0, y: y_offset + index, width: width)
    end)
  end

  defp render_status_indicator(status_info, width, height, y_offset) do
    status_indicator(status_info, width, height, y_offset)
  end

  defp render_input_area(buffer, suggestions, mode, width, height, y_offset) do
    input_handler(buffer, %{mode: mode, suggestions: suggestions, width: width, y: y_offset})
  end

  defp render_pager_footer(width, height, scroll_offset, total_lines, search_query, current_search_index) do
    # Navigation hints
    hints = ["↑↓ scroll", "PgUp/PgDn page", "Home/End jump", "/ search", "q quit"]

    # Search info
    search_info = if search_query do
      "[#{current_search_index + 1} matches for '#{search_query}']"
    else
      ""
    end

    # Scroll percentage
    percentage = if total_lines > 0 do
      min(100, round((scroll_offset + (height - 4)) * 100 / total_lines))
    else
      100
    end

    footer_text = "#{Enum.join(hints, " • ")} #{search_info} [#{percentage}%]"
    footer_widget = Atoms.text(footer_text, :caption, color: :secondary, background: :surface, x: 0, y: height - 1, width: width)

    [footer_widget]
  end

  defp get_visible_content(lines, offset, height) do
    start_idx = offset
    end_idx = min(start_idx + height, length(lines))

    lines
    |> Enum.slice(start_idx..end_idx)
    |> Enum.map(&String.slice(&1, 0..79))  # Simple width limit
  end

  defp format_elapsed_time(seconds) do
    cond do
      seconds < 60 -> "#{seconds}s"
      seconds < 3600 ->
        minutes = div(seconds, 60)
        secs = rem(seconds, 60)
        "#{minutes}m#{String.pad_leading(Integer.to_string(secs), 2, "0")}s"
      true ->
        hours = div(seconds, 3600)
        minutes = div(rem(seconds, 3600), 60)
        "#{hours}h#{String.pad_leading(Integer.to_string(minutes), 2, "0")}m"
    end
  end
end
