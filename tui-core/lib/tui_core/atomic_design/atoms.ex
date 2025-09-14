defmodule TUICore.AtomicDesign.Atoms do
  @moduledoc """
  Atomic design atoms - basic UI building blocks following Swiss design principles.

  Atoms are the smallest, indivisible components that serve as the foundational
  building blocks for all UI elements. They follow Swiss design principles:
  clarity, objectivity, typography, grid system, color palette, and minimalism.
  """

  use Termite.Widget

  # Swiss Design Color Palette
  @swiss_colors %{
    primary: :cyan,
    secondary: :white,
    accent: :yellow,
    success: :green,
    warning: :yellow,
    error: :red,
    info: :blue,
    muted: :gray,
    background: :black,
    surface: :blue
  }

  # Typography Scale (following Swiss typography principles)
  @typography %{
    h1: [bold: true, size: :large],
    h2: [bold: true],
    h3: [bold: true, underline: true],
    body: [],
    caption: [dim: true],
    code: [foreground: :cyan],
    emphasis: [bold: true],
    muted: [dim: true]
  }

  @doc """
  Creates a styled text atom with Swiss typography.

  ## Examples

      iex> Atoms.text("Hello World", :h1)
      # Text widget with bold, large styling

      iex> Atoms.text("Caption text", :caption)
      # Text widget with dim styling
  """
  def text(content, style_type \\ :body, opts \\ []) do
    base_style = Map.get(@typography, style_type, [])
    color = Keyword.get(opts, :color, @swiss_colors.secondary)
    background = Keyword.get(opts, :background, @swiss_colors.background)

    style = base_style ++ [foreground: color, background: background]

    %Termite.Text{
      content: content,
      x: Keyword.get(opts, :x, 0),
      y: Keyword.get(opts, :y, 0),
      width: Keyword.get(opts, :width, String.length(content)),
      style: style
    }
  end

  @doc """
  Creates a button atom - a clickable text element with clear visual feedback.

  ## Examples

      iex> Atoms.button("[OK]", :primary)
      # Button with cyan color and brackets

      iex> Atoms.button("Cancel", :secondary)
      # Button with white color
  """
  def button(label, variant \\ :primary, opts \\ []) do
    color = Map.get(@swiss_colors, variant, @swiss_colors.primary)
    brackets = if Keyword.get(opts, :brackets, true), do: ["[", "]"], else: ["", ""]

    content = "#{Enum.at(brackets, 0)}#{label}#{Enum.at(brackets, 1)}"

    text(content, :body, [color: color] ++ opts)
  end

  @doc """
  Creates an input field atom - a text input area with cursor indication.

  ## Examples

      iex> Atoms.input_field("user input", true)
      # Input field showing cursor

      iex> Atoms.input_field("password", false)
      # Input field without cursor
  """
  def input_field(value, show_cursor \\ true, opts \\ []) do
    cursor = if show_cursor, do: "_", else: ""
    prompt = Keyword.get(opts, :prompt, "> ")
    content = "#{prompt}#{value}#{cursor}"

    text(content, :body, [color: @swiss_colors.primary] ++ opts)
  end

  @doc """
  Creates an icon atom - symbolic representations using Unicode characters.

  ## Examples

      iex> Atoms.icon(:check)
      # ✓ symbol

      iex> Atoms.icon(:arrow_right)
      # → symbol
  """
  def icon(name, opts \\ []) do
    symbol = case name do
      :check -> "✓"
      :cross -> "✗"
      :arrow_right -> "→"
      :arrow_left -> "←"
      :arrow_up -> "↑"
      :arrow_down -> "↓"
      :bullet -> "•"
      :star -> "★"
      :circle -> "○"
      :square -> "□"
      :triangle -> "△"
      :diamond -> "◇"
      :heart -> "♥"
      :spade -> "♠"
      :club -> "♣"
      :diamond_suit -> "♦"
      :connection_good -> "🟢"
      :connection_bad -> "🔴"
      :connection_pending -> "🟡"
      :search -> "🔍"
      :settings -> "⚙"
      :help -> "❓"
      :info -> "ℹ"
      :warning -> "⚠"
      :error -> "✕"
      :success -> "✓"
      :loading -> "⟳"
      :menu -> "☰"
      :close -> "✕"
      :edit -> "✎"
      :save -> "💾"
      :delete -> "🗑"
      :add -> "➕"
      :remove -> "➖"
      :refresh -> "🔄"
      :home -> "⌂"
      :user -> "👤"
      :lock -> "🔒"
      :unlock -> "🔓"
      :key -> "🔑"
      :file -> "📄"
      :folder -> "📁"
      :image -> "🖼"
      :video -> "🎥"
      :audio -> "🔊"
      :code -> "💻"
      :terminal -> "🖥"
      :network -> "🌐"
      :database -> "🗄"
      :cloud -> "☁"
      :server -> "🖥"
      :mobile -> "📱"
      :desktop -> "🖥"
      :keyboard -> "⌨"
      :mouse -> "🖱"
      :printer -> "🖨"
      :clock -> "🕐"
      :calendar -> "📅"
      :mail -> "✉"
      :phone -> "📞"
      :map -> "🗺"
      :location -> "📍"
      :bookmark -> "🔖"
      :tag -> "🏷"
      :label -> "🏷"
      :filter -> "🔍"
      :sort -> "⇅"
      :grid -> "⊞"
      :list -> "☰"
      :table -> "⊞"
      :chart -> "📊"
      :graph -> "📈"
      :pie -> "🥧"
      :bar -> "📊"
      :line -> "📈"
      :area -> "📈"
      :scatter -> "📊"
      :histogram -> "📊"
      :box -> "□"
      :circle_filled -> "●"
      :square_filled -> "■"
      :triangle_filled -> "▲"
      :diamond_filled -> "◆"
      :hexagon -> "⬡"
      :hexagon_filled -> "⬢"
      :octagon -> "⬟"
      :octagon_filled -> "⬠"
      :star_filled -> "★"
      :heart_filled -> "♥"
      :spade_filled -> "♠"
      :club_filled -> "♣"
      :diamond_suit_filled -> "♦"
      _ -> "?"
    end

    color = Keyword.get(opts, :color, @swiss_colors.secondary)
    text(symbol, :body, [color: color] ++ opts)
  end

  @doc """
  Creates a border/frame atom - structural element for containing content.

  ## Examples

      iex> Atoms.border(:single, 10, 3)
      # Single line border 10x3

      iex> Atoms.border(:double, 20, 5)
      # Double line border 20x5
  """
  def border(style \\ :single, width \\ 10, height \\ 3, opts \\ []) do
    chars = case style do
      :single -> %{tl: "┌", tr: "┐", bl: "└", br: "┘", h: "─", v: "│"}
      :double -> %{tl: "╔", tr: "╗", bl: "╚", br: "╝", h: "═", v: "║"}
      :rounded -> %{tl: "╭", tr: "╮", bl: "╰", br: "╯", h: "─", v: "│"}
      :bold -> %{tl: "┏", tr: "┓", bl: "┗", br: "┛", h: "━", v: "┃"}
      :dashed -> %{tl: "┌", tr: "┐", bl: "└", br: "┘", h: "╌", v: "╎"}
      _ -> %{tl: "┌", tr: "┐", bl: "└", br: "┘", h: "─", v: "│"}
    end

    # Create border lines
    top = chars.tl <> String.duplicate(chars.h, width - 2) <> chars.tr
    bottom = chars.bl <> String.duplicate(chars.h, width - 2) <> chars.br
    middle = chars.v <> String.duplicate(" ", width - 2) <> chars.v

    lines = [top] ++ List.duplicate(middle, height - 2) ++ [bottom]

    color = Keyword.get(opts, :color, @swiss_colors.muted)
    background = Keyword.get(opts, :background, @swiss_colors.background)

    Enum.with_index(lines)
    |> Enum.map(fn {line, index} ->
      text(line, :body, [color: color, background: background, y: index] ++ opts)
    end)
  end

  @doc """
  Creates a spacer atom - invisible element for layout control.

  ## Examples

      iex> Atoms.spacer(5)
      # 5-character wide spacer

      iex> Atoms.spacer(10, 2)
      # 10x2 spacer block
  """
  def spacer(width \\ 1, height \\ 1, opts \\ []) do
    content = String.duplicate(" ", width)

    Enum.map(0..(height - 1), fn y_offset ->
      text(content, :body, [y: y_offset] ++ opts)
    end)
  end

  @doc """
  Creates a divider/line atom - visual separator element.

  ## Examples

      iex> Atoms.divider(:horizontal, 20)
      # Horizontal line 20 chars wide

      iex> Atoms.divider(:vertical, 5)
      # Vertical line 5 chars high
  """
  def divider(orientation \\ :horizontal, length \\ 10, opts \\ []) do
    char = case orientation do
      :horizontal -> "─"
      :vertical -> "│"
      _ -> "─"
    end

    content = String.duplicate(char, length)
    color = Keyword.get(opts, :color, @swiss_colors.muted)

    text(content, :body, [color: color] ++ opts)
  end

  @doc """
  Creates a color swatch atom - displays a color sample.

  ## Examples

      iex> Atoms.color_swatch(:red)
      # Red color swatch

      iex> Atoms.color_swatch(:blue, "Primary")
      # Blue swatch with label
  """
  def color_swatch(color, label \\ nil, opts \\ []) do
    swatch_char = "█"
    swatch = text(swatch_char, :body, [color: color, background: color] ++ opts)

    if label do
      [swatch, text(" #{label}", :body, opts)]
    else
      [swatch]
    end
  end

  @doc """
  Creates a progress indicator atom - shows completion percentage.

  ## Examples

      iex> Atoms.progress_bar(0.75, 20)
      # 75% progress bar, 20 chars wide

      iex> Atoms.progress_bar(0.5, 10, show_percentage: true)
      # 50% progress with percentage text
  """
  def progress_bar(percentage, width \\ 20, opts \\ []) do
    filled = round(percentage * width)
    empty = width - filled

    filled_char = Keyword.get(opts, :filled_char, "█")
    empty_char = Keyword.get(opts, :empty_char, "░")

    bar = String.duplicate(filled_char, filled) <> String.duplicate(empty_char, empty)

    if Keyword.get(opts, :show_percentage, false) do
      percentage_text = "#{round(percentage * 100)}%"
      bar <> " " <> percentage_text
    else
      bar
    end
    |> text(:body, opts)
  end

  @doc """
  Creates a badge/tag atom - small labeled element.

  ## Examples

      iex> Atoms.badge("NEW", :accent)
      # Yellow "NEW" badge

      iex> Atoms.badge("ERROR", :error)
      # Red "ERROR" badge
  """
  def badge(text_content, variant \\ :info, opts \\ []) do
    color = Map.get(@swiss_colors, variant, @swiss_colors.info)
    content = " #{text_content} "

    text(content, :caption, [color: color, background: @swiss_colors.surface] ++ opts)
  end

  @doc """
  Gets the Swiss design color palette.

  ## Examples

      iex> Atoms.colors()
      %{primary: :cyan, secondary: :white, ...}
  """
  def colors, do: @swiss_colors

  @doc """
  Gets the typography scale definitions.

  ## Examples

      iex> Atoms.typography()
      %{h1: [bold: true, size: :large], ...}
  """
  def typography, do: @typography
end
