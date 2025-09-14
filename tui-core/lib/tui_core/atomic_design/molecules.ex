defmodule TUICore.AtomicDesign.Molecules do
  @moduledoc """
  Atomic design molecules - simple combinations of atoms.

  Molecules are groups of atoms bonded together that take on distinct
  characteristics and serve as the backbone of the design system.
  They follow Swiss design principles and maintain consistency.
  """

  use Termite.Widget

  alias TUICore.AtomicDesign.Atoms

  @doc """
  Creates a form field molecule - label and input combination.

  ## Examples

      iex> Molecules.form_field("Name", "John Doe")
      # Label: Name, Input: John Doe

      iex> Molecules.form_field("Email", "", required: true)
      # Required form field with empty input
  """
  def form_field(label, value \\ "", opts \\ []) do
    required = Keyword.get(opts, :required, false)
    width = Keyword.get(opts, :width, 40)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Label with optional required indicator
    label_text = if required, do: "#{label}*", else: "#{label}:"
    label_widget = Atoms.text(label_text, :body, x: x, y: y, width: width)

    # Input field
    input_widget = Atoms.input_field(value, true, x: x, y: y + 1, width: width)

    [label_widget, input_widget]
  end

  @doc """
  Creates a navigation item molecule - icon and text combination.

  ## Examples

      iex> Molecules.nav_item(:home, "Home", active: true)
      # Home navigation item, highlighted as active

      iex> Molecules.nav_item(:settings, "Settings")
      # Settings navigation item
  """
  def nav_item(icon, text, opts \\ []) do
    active = Keyword.get(opts, :active, false)
    width = Keyword.get(opts, :width, 20)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Icon
    icon_color = if active, do: :primary, else: :secondary
    icon_widget = Atoms.icon(icon, color: icon_color, x: x, y: y)

    # Text
    text_style = if active, do: :emphasis, else: :body
    text_color = if active, do: :primary, else: :secondary
    text_widget = Atoms.text(" #{text}", text_style, color: text_color, x: x + 2, y: y, width: width - 2)

    [icon_widget, text_widget]
  end

  @doc """
  Creates a status display molecule - icon, text, and optional badge.

  ## Examples

      iex> Molecules.status_display(:connection_good, "Connected")
      # Green checkmark with "Connected" text

      iex> Molecules.status_display(:warning, "Low battery", "15%")
      # Yellow warning with text and badge
  """
  def status_display(icon, text, badge \\ nil, opts \\ []) do
    width = Keyword.get(opts, :width, 30)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Status icon
    icon_widget = Atoms.icon(icon, x: x, y: y)

    # Status text
    text_widget = Atoms.text(" #{text}", :body, x: x + 2, y: y, width: width - 2)

    # Optional badge
    widgets = [icon_widget, text_widget]

    if badge do
      badge_widget = Atoms.badge(badge, :info, x: x + String.length(text) + 3, y: y)
      widgets ++ [badge_widget]
    else
      widgets
    end
  end

  @doc """
  Creates a progress indicator molecule - label and progress bar.

  ## Examples

      iex> Molecules.progress_indicator("Upload", 0.75)
      # "Upload: [██████████████░] 75%"

      iex> Molecules.progress_indicator("Processing", 0.3, width: 30)
      # Progress indicator with custom width
  """
  def progress_indicator(label, percentage, opts \\ []) do
    width = Keyword.get(opts, :width, 20)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Label
    label_widget = Atoms.text("#{label}: ", :body, x: x, y: y)

    # Progress bar
    bar_widget = Atoms.progress_bar(percentage, width, show_percentage: true, x: x + String.length(label) + 2, y: y)

    [label_widget, bar_widget]
  end

  @doc """
  Creates a menu item molecule - selectable option with keyboard shortcut.

  ## Examples

      iex> Molecules.menu_item("Save", "Ctrl+S", 1)
      # Menu item with shortcut, position 1

      iex> Molecules.menu_item("Quit", "Ctrl+Q", 2, selected: true)
      # Selected menu item
  """
  def menu_item(text, shortcut \\ nil, position \\ nil, opts \\ []) do
    selected = Keyword.get(opts, :selected, false)
    width = Keyword.get(opts, :width, 40)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Position indicator
    position_text = if position, do: "#{position}. ", else: "  "

    # Selection indicator
    selection_indicator = if selected, do: "→ ", else: "  "

    # Main text
    display_text = "#{position_text}#{selection_indicator}#{text}"

    # Shortcut
    shortcut_text = if shortcut, do: " (#{shortcut})", else: ""

    full_text = display_text <> shortcut_text

    # Style based on selection
    style = if selected, do: :emphasis, else: :body
    color = if selected, do: :primary, else: :secondary

    Atoms.text(full_text, style, color: color, x: x, y: y, width: width)
  end

  @doc """
  Creates a breadcrumb molecule - navigation path display.

  ## Examples

      iex> Molecules.breadcrumb(["Home", "Settings", "Profile"])
      # Home > Settings > Profile

      iex> Molecules.breadcrumb(["Chat", "Room 1"], current: "Room 1")
      # Chat > Room 1 (current highlighted)
  """
  def breadcrumb(path, opts \\ []) do
    current = Keyword.get(opts, :current)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Build breadcrumb text
    {breadcrumb_text, _} = Enum.reduce(path, {"", 0}, fn segment, {acc, index} ->
      separator = if index > 0, do: " > ", else: ""
      {acc <> separator <> segment, index + 1}
    end)

    # If current is specified, highlight it
    if current && Enum.member?(path, current) do
      # Simple highlighting by making it bold (would need more complex parsing for real implementation)
      Atoms.text(breadcrumb_text, :emphasis, x: x, y: y)
    else
      Atoms.text(breadcrumb_text, :caption, x: x, y: y)
    end
  end

  @doc """
  Creates a tag list molecule - collection of tags/badges.

  ## Examples

      iex> Molecules.tag_list(["urgent", "bug", "frontend"])
      # [urgent] [bug] [frontend]

      iex> Molecules.tag_list(["feature", "enhancement"], color: :success)
      # Green colored tags
  """
  def tag_list(tags, opts \\ []) do
    color = Keyword.get(opts, :color, :info)
    max_width = Keyword.get(opts, :max_width, 80)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Create tag widgets
    {widgets, _} = Enum.reduce(tags, {[], x}, fn tag, {acc, current_x} ->
      tag_widget = Atoms.badge(tag, color, x: current_x, y: y)
      new_x = current_x + String.length(tag) + 3  # tag length + brackets + space

      # Check if we exceed max width
      if new_x > max_width do
        # Would implement wrapping in real scenario
        {acc ++ [tag_widget], new_x}
      else
        {acc ++ [tag_widget], new_x}
      end
    end)

    widgets
  end

  @doc """
  Creates a key-value pair molecule - label and value display.

  ## Examples

      iex> Molecules.key_value("Status", "Active")
      # Status: Active

      iex> Molecules.key_value("Version", "1.2.3", align: true)
      # Right-aligned key-value pair
  """
  def key_value(key, value, opts \\ []) do
    align = Keyword.get(opts, :align, false)
    width = Keyword.get(opts, :width, 40)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    if align do
      # Right-align key, left-align value
      key_width = div(width, 2)
      value_x = x + key_width + 1

      key_widget = Atoms.text(key, :caption, x: x, y: y, width: key_width)
      separator_widget = Atoms.text(":", :caption, x: x + key_width, y: y)
      value_widget = Atoms.text(value, :body, x: value_x, y: y, width: key_width)

      [key_widget, separator_widget, value_widget]
    else
      # Simple key: value format
      text_widget = Atoms.text("#{key}: #{value}", :body, x: x, y: y, width: width)
      [text_widget]
    end
  end

  @doc """
  Creates a notification molecule - temporary message display.

  ## Examples

      iex> Molecules.notification("File saved successfully", :success)
      # Green success notification

      iex> Molecules.notification("Connection lost", :error, dismissible: true)
      # Red error notification with dismiss option
  """
  def notification(message, type \\ :info, opts \\ []) do
    dismissible = Keyword.get(opts, :dismissible, false)
    width = Keyword.get(opts, :width, 60)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Type-based icon
    icon = case type do
      :success -> :check
      :error -> :cross
      :warning -> :warning
      :info -> :info
      _ -> :info
    end

    # Border style based on type
    border_color = case type do
      :success -> :success
      :error -> :error
      :warning -> :warning
      :info -> :info
      _ -> :info
    end

    # Create border
    border_widgets = Atoms.border(:single, width, 3, color: border_color, x: x, y: y)

    # Icon and message inside border
    icon_widget = Atoms.icon(icon, x: x + 1, y: y + 1)
    message_widget = Atoms.text(" #{message}", :body, x: x + 3, y: y + 1, width: width - 5)

    widgets = border_widgets ++ [icon_widget, message_widget]

    # Add dismiss button if requested
    if dismissible do
      dismiss_widget = Atoms.button("×", :muted, x: x + width - 3, y: y + 1)
      widgets ++ [dismiss_widget]
    else
      widgets
    end
  end

  @doc """
  Creates a search input molecule - input field with search icon.

  ## Examples

      iex> Molecules.search_input("readme")
      # Search input with "readme" text

      iex> Molecules.search_input("", placeholder: "Search files...")
      # Empty search input with placeholder
  """
  def search_input(query \\ "", opts \\ []) do
    placeholder = Keyword.get(opts, :placeholder, "Search...")
    width = Keyword.get(opts, :width, 30)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Search icon
    icon_widget = Atoms.icon(:search, x: x, y: y)

    # Input field
    display_text = if query == "", do: placeholder, else: query
    show_cursor = query != ""
    input_widget = Atoms.input_field(display_text, show_cursor, x: x + 2, y: y, width: width - 2)

    [icon_widget, input_widget]
  end

  @doc """
  Creates a loading spinner molecule - animated loading indicator.

  ## Examples

      iex> Molecules.loading_spinner("Loading", 0)
      # Loading spinner at frame 0

      iex> Molecules.loading_spinner("Processing", 5, style: :dots)
      # Dots style spinner
  """
  def loading_spinner(text, frame \\ 0, opts \\ []) do
    style = Keyword.get(opts, :style, :spinner)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    spinner_char = case style do
      :spinner ->
        # Simple rotating spinner
        case rem(frame, 4) do
          0 -> "|"
          1 -> "/"
          2 -> "─"
          3 -> "\\"
        end
      :dots ->
        # Animated dots
        dots = rem(frame, 4)
        String.duplicate(".", dots) <> String.duplicate(" ", 3 - dots)
      :pulse ->
        # Pulsing character
        if rem(frame, 2) == 0, do: "●", else: "○"
      _ -> "|"
    end

    spinner_widget = Atoms.text(spinner_char, :body, color: :primary, x: x, y: y)
    text_widget = Atoms.text(" #{text}", :body, x: x + 2, y: y)

    [spinner_widget, text_widget]
  end

  @doc """
  Creates a tab molecule - selectable tab header.

  ## Examples

      iex> Molecules.tab("Chat", active: true)
      # Active Chat tab

      iex> Molecules.tab("Settings", active: false)
      # Inactive Settings tab
  """
  def tab(label, opts \\ []) do
    active = Keyword.get(opts, :active, false)
    closable = Keyword.get(opts, :closable, false)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Tab style
    style = if active, do: :emphasis, else: :caption
    color = if active, do: :primary, else: :muted

    # Tab content
    content = if closable, do: "#{label} ×", else: label

    # Add padding
    padded_content = " #{content} "

    Atoms.text(padded_content, style, color: color, x: x, y: y)
  end

  @doc """
  Creates a tooltip molecule - contextual help text.

  ## Examples

      iex> Molecules.tooltip("Press Enter to send")
      # Simple tooltip

      iex> Molecules.tooltip("Ctrl+S to save", position: :top)
      # Tooltip with position hint
  """
  def tooltip(text, opts \\ []) do
    position = Keyword.get(opts, :position, :bottom)
    max_width = Keyword.get(opts, :max_width, 40)
    x = Keyword.get(opts, :x, 0)
    y = Keyword.get(opts, :y, 0)

    # Word wrap text if needed
    wrapped_text = if String.length(text) > max_width do
      # Simple wrapping (real implementation would use textwrap)
      text
    else
      text
    end

    # Border for tooltip
    border_widgets = Atoms.border(:rounded, String.length(wrapped_text) + 4, 3, x: x, y: y)

    # Text inside border
    text_widget = Atoms.text(" #{wrapped_text} ", :caption, x: x + 1, y: y + 1)

    border_widgets ++ [text_widget]
  end
end
