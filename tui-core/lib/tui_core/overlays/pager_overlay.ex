defmodule TUICore.Overlays.PagerOverlay do
  @moduledoc """
  Full-screen content viewing overlay with keyboard navigation (arrow keys, page up/down).
  Supports search functionality and exit handling.
  """

  use Termite.Widget

  alias TUICore.AtomicDesign.{Atoms, Molecules}

  defstruct [
    :content_lines,
    :scroll_offset,
    :title,
    :is_active,
    :search_query,
    :search_results,
    :current_search_index,
    :width,
    :height,
    :on_exit_callback
  ]

  @type t :: %__MODULE__{
    content_lines: [String.t()],
    scroll_offset: non_neg_integer(),
    title: String.t(),
    is_active: boolean(),
    search_query: String.t() | nil,
    search_results: [non_neg_integer()],
    current_search_index: non_neg_integer(),
    width: non_neg_integer(),
    height: non_neg_integer(),
    on_exit_callback: (() -> any()) | nil
  }

  @doc """
  Creates a new PagerOverlay with the given content and title.
  """
  def new(content_lines, title \\ "CONTENT", on_exit_callback \\ nil) do
    %__MODULE__{
      content_lines: content_lines,
      scroll_offset: 0,
      title: title,
      is_active: false,
      search_query: nil,
      search_results: [],
      current_search_index: 0,
      width: 80,
      height: 24,
      on_exit_callback: on_exit_callback
    }
  end

  @doc """
  Activates the pager overlay.
  """
  def activate(%__MODULE__{} = overlay) do
    %{overlay | is_active: true}
  end

  @doc """
  Deactivates the pager overlay.
  """
  def deactivate(%__MODULE__{} = overlay) do
    if overlay.on_exit_callback do
      overlay.on_exit_callback.()
    end
    %{overlay | is_active: false, search_query: nil, search_results: []}
  end

  @doc """
  Sets the content to display.
  """
  def set_content(%__MODULE__{} = overlay, content_lines, title \\ nil) do
    title = title || overlay.title
    %{overlay |
      content_lines: content_lines,
      title: title,
      scroll_offset: 0,
      search_query: nil,
      search_results: []
    }
  end

  @doc """
  Sets the dimensions for rendering.
  """
  def set_dimensions(%__MODULE__{} = overlay, width, height) do
    %{overlay | width: width, height: height}
  end

  @doc """
  Starts a search with the given query.
  """
  def start_search(%__MODULE__{} = overlay, query) do
    results = find_search_results(overlay.content_lines, query)
    %{overlay |
      search_query: query,
      search_results: results,
      current_search_index: if(results != [], do: 0, else: 0)
    }
  end

  @doc """
  Navigates to the next search result.
  """
  def next_search_result(%__MODULE__{} = overlay) do
    if overlay.search_results != [] do
      next_index = rem(overlay.current_search_index + 1, length(overlay.search_results))
      line_index = Enum.at(overlay.search_results, next_index)
      %{overlay |
        current_search_index: next_index,
        scroll_offset: max(0, line_index - div(overlay.height - 4, 2))
      }
    else
      overlay
    end
  end

  @doc """
  Navigates to the previous search result.
  """
  def previous_search_result(%__MODULE__{} = overlay) do
    if overlay.search_results != [] do
      prev_index = if overlay.current_search_index == 0 do
        length(overlay.search_results) - 1
      else
        overlay.current_search_index - 1
      end
      line_index = Enum.at(overlay.search_results, prev_index)
      %{overlay |
        current_search_index: prev_index,
        scroll_offset: max(0, line_index - div(overlay.height - 4, 2))
      }
    else
      overlay
    end
  end

  @doc """
  Handles keyboard events for the pager overlay.
  """
  def handle_event(%__MODULE__{is_active: false} = overlay, _event), do: {overlay, :not_handled}

  def handle_event(%__MODULE__{} = overlay, {:key, {:escape, []}}) do
    {deactivate(overlay), :exit}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:char, 'q'}}) do
    {deactivate(overlay), :exit}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:char, '/'}}) do
    # Start search mode
    {overlay, :start_search}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:char, 'n'}}) do
    {next_search_result(overlay), :search_next}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:char, 'N'}}) do
    {previous_search_result(overlay), :search_prev}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:up, []}}) do
    new_offset = max(0, overlay.scroll_offset - 1)
    {%{overlay | scroll_offset: new_offset}, :scrolled}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:down, []}}) do
    max_offset = max(0, length(overlay.content_lines) - (overlay.height - 4))
    new_offset = min(max_offset, overlay.scroll_offset + 1)
    {%{overlay | scroll_offset: new_offset}, :scrolled}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:page_up, []}}) do
    page_size = overlay.height - 4
    new_offset = max(0, overlay.scroll_offset - page_size)
    {%{overlay | scroll_offset: new_offset}, :scrolled}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:page_down, []}}) do
    page_size = overlay.height - 4
    max_offset = max(0, length(overlay.content_lines) - page_size)
    new_offset = min(max_offset, overlay.scroll_offset + page_size)
    {%{overlay | scroll_offset: new_offset}, :scrolled}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:home, []}}) do
    {%{overlay | scroll_offset: 0}, :scrolled}
  end

  def handle_event(%__MODULE__{} = overlay, {:key, {:end, []}}) do
    max_offset = max(0, length(overlay.content_lines) - (overlay.height - 4))
    {%{overlay | scroll_offset: max_offset}, :scrolled}
  end

  def handle_event(overlay, _event), do: {overlay, :not_handled}

  @doc """
  Renders the pager overlay as Termite widgets using atomic design components.
  """
  def render(%__MODULE__{is_active: false}, _context), do: []

  def render(%__MODULE__{} = overlay, _context) do
    # Calculate content area
    content_height = overlay.height - 4  # Header + footer + padding
    visible_lines = get_visible_lines(overlay, content_height)

    # Header using atoms
    header_text = " / #{overlay.title} / "
    header_padding = div(overlay.width - String.length(header_text), 2)
    header_full = String.duplicate(" ", header_padding) <> header_text <> String.duplicate(" ", overlay.width - header_padding - String.length(header_text))
    header = Atoms.text(header_full, :emphasis, color: :primary, background: :surface, x: 0, y: 0, width: overlay.width)

    # Content area using atoms
    content_widgets = visible_lines
    |> Enum.with_index()
    |> Enum.map(fn {line, index} ->
      if search_match?(overlay, overlay.scroll_offset + index) do
        Atoms.text(line, :body, color: :primary, background: :warning, x: 0, y: index + 1, width: overlay.width)
      else
        Atoms.text(line, :body, x: 0, y: index + 1, width: overlay.width)
      end
    end)

    # Footer using atoms
    footer = build_footer(overlay)

    [header] ++ content_widgets ++ [footer]
  end

  # Private helper functions

  defp get_visible_lines(overlay, content_height) do
    start_idx = overlay.scroll_offset
    end_idx = min(start_idx + content_height, length(overlay.content_lines))

    overlay.content_lines
    |> Enum.slice(start_idx..end_idx)
    |> Enum.map(&String.slice(&1, 0..overlay.width))
    |> pad_lines(content_height)
  end

  defp pad_lines(lines, target_height) do
    padding_needed = target_height - length(lines)
    if padding_needed > 0 do
      padding = List.duplicate("~", padding_needed)
      lines ++ padding
    else
      lines
    end
  end

  defp build_footer(overlay) do
    hints = [
      "↑↓ scroll",
      "PgUp/PgDn page",
      "Home/End jump",
      "/ search",
      "q quit"
    ]

    search_info = if overlay.search_query do
      results_count = length(overlay.search_results)
      current = overlay.current_search_index + 1
      " [#{current}/#{results_count} matches for '#{overlay.search_query}']"
    else
      ""
    end

    # Calculate scroll percentage
    total_lines = length(overlay.content_lines)
    visible_height = overlay.height - 4
    percentage = if total_lines > 0 do
      min(100, round((overlay.scroll_offset + visible_height) * 100 / total_lines))
    else
      100
    end

    footer_text = "#{Enum.join(hints, " • ")}#{search_info} [#{percentage}%]"

    Atoms.text(footer_text, :caption, color: :secondary, background: :surface, x: 0, y: overlay.height - 1, width: overlay.width)
  end

  defp find_search_results(lines, query) do
    lines
    |> Enum.with_index()
    |> Enum.filter(fn {line, _index} ->
      String.contains?(String.downcase(line), String.downcase(query))
    end)
    |> Enum.map(fn {_line, index} -> index end)
  end

  defp search_match?(overlay, line_index) do
    overlay.search_query &&
    overlay.search_results != [] &&
    Enum.at(overlay.search_results, overlay.current_search_index) == line_index
  end

  @doc """
  Gets the total number of lines in the content.
  """
  def total_lines(%__MODULE__{} = overlay) do
    length(overlay.content_lines)
  end

  @doc """
  Gets the current scroll position.
  """
  def scroll_position(%__MODULE__{} = overlay) do
    overlay.scroll_offset
  end

  @doc """
  Checks if the pager is currently active.
  """
  def active?(%__MODULE__{} = overlay) do
    overlay.is_active
  end

  @doc """
  Gets the current search query.
  """
  def search_query(%__MODULE__{} = overlay) do
    overlay.search_query
  end
end
