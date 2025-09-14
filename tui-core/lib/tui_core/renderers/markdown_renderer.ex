defmodule TUICore.Renderers.MarkdownRenderer do
  @moduledoc """
  Parses and renders markdown text with support for code blocks, lists, links.
  Provides syntax highlighting for code and proper text wrapping and formatting.
  """

  use Termite.Widget

  defstruct [
    :markdown_text,
    :parsed_elements,
    :render_cache,
    :width,
    :height
  ]

  @type t :: %__MODULE__{
    markdown_text: String.t(),
    parsed_elements: [markdown_element()],
    render_cache: %{width: non_neg_integer(), height: non_neg_integer(), lines: [String.t()]} | nil,
    width: non_neg_integer(),
    height: non_neg_integer()
  }

  @type markdown_element ::
    {:heading, level :: 1..6, content :: String.t()}
    | {:paragraph, content :: String.t()}
    | {:code_block, language :: String.t() | nil, content :: String.t()}
    | {:list_item, content :: String.t()}
    | {:link, text :: String.t(), url :: String.t()}
    | {:bold, content :: String.t()}
    | {:italic, content :: String.t()}
    | {:code_inline, content :: String.t()}

  @doc """
  Creates a new MarkdownRenderer with the given markdown text.
  """
  def new(markdown_text, width \\ 80, height \\ 24) do
    parsed = parse_markdown(markdown_text)

    %__MODULE__{
      markdown_text: markdown_text,
      parsed_elements: parsed,
      render_cache: nil,
      width: width,
      height: height
    }
  end

  @doc """
  Updates the markdown text and re-parses it.
  """
  def update_text(%__MODULE__{} = renderer, new_text) do
    parsed = parse_markdown(new_text)

    %{renderer |
      markdown_text: new_text,
      parsed_elements: parsed,
      render_cache: nil
    }
  end

  @doc """
  Sets the rendering dimensions.
  """
  def set_dimensions(%__MODULE__{} = renderer, width, height) do
    %{renderer | width: width, height: height, render_cache: nil}
  end

  @doc """
  Renders the markdown content to a list of styled lines.
  """
  def render_to_lines(%__MODULE__{} = renderer) do
    cache_key = {renderer.width, renderer.height}

    case renderer.render_cache do
      %{width: ^renderer.width, height: ^renderer.height, lines: lines} ->
        lines

      _ ->
        lines = do_render(renderer.parsed_elements, renderer.width)
        cache = %{width: renderer.width, height: renderer.height, lines: lines}
        %{renderer | render_cache: cache}
        lines
    end
  end

  @doc """
  Renders the markdown as Termite widgets.
  """
  def render(%__MODULE__{} = renderer, context) do
    lines = render_to_lines(renderer)

    # Convert lines to Termite text widgets
    lines
    |> Enum.with_index()
    |> Enum.map(fn {line, index} ->
      Termite.Text.new(
        content: line,
        x: 0,
        y: index,
        width: renderer.width,
        style: [foreground: :white]
      )
    end)
  end

  # Private parsing functions

  @spec parse_markdown(String.t()) :: [markdown_element()]
  defp parse_markdown(text) do
    text
    |> String.split("\n")
    |> Enum.reduce({[], nil, []}, &parse_line/2)
    |> finalize_parsing()
    |> Enum.reverse()
  end

  defp parse_line(line, {elements, current_block, list_items}) do
    line = String.trim_trailing(line)

    cond do
      # Code block start/end
      String.starts_with?(line, "```") ->
        handle_code_block(line, {elements, current_block, list_items})

      # Currently in code block
      current_block == :code_block ->
        {elements, :code_block, [line | list_items]}

      # Heading
      String.starts_with?(line, "#") ->
        handle_heading(line, {elements, current_block, list_items})

      # List item
      String.match?(~r/^\s*[-*+]\s/, line) ->
        handle_list_item(line, {elements, current_block, list_items})

      # Empty line
      line == "" ->
        handle_empty_line({elements, current_block, list_items})

      # Regular paragraph
      true ->
        handle_paragraph_line(line, {elements, current_block, list_items})
    end
  end

  defp handle_code_block(line, {elements, _current_block, list_items}) do
    case String.split(line, "```", parts: 2) do
      ["", language] ->
        # Start of code block
        {elements, :code_block, [language]}

      ["", ""] ->
        # End of code block with no language
        {elements, :code_block, [""]}

      _ ->
        # End of code block
        content = Enum.reverse(list_items) |> Enum.join("\n")
        language = if length(list_items) > 0, do: hd(list_items), else: nil
        new_elements = [{:code_block, language, content} | elements]
        {new_elements, nil, []}
    end
  end

  defp handle_heading(line, {elements, _current_block, _list_items}) do
    {level, content} = parse_heading(line)
    new_elements = [{:heading, level, content} | elements]
    {new_elements, nil, []}
  end

  defp handle_list_item(line, {elements, _current_block, _list_items}) do
    content = String.replace(line, ~r/^\s*[-*+]\s/, "")
    new_elements = [{:list_item, content} | elements]
    {new_elements, nil, []}
  end

  defp handle_empty_line({elements, current_block, list_items}) do
    case current_block do
      :paragraph ->
        # End paragraph
        content = Enum.reverse(list_items) |> Enum.join("\n")
        new_elements = [{:paragraph, content} | elements]
        {new_elements, nil, []}

      _ ->
        {elements, current_block, list_items}
    end
  end

  defp handle_paragraph_line(line, {elements, current_block, list_items}) do
    case current_block do
      :paragraph ->
        {elements, :paragraph, [line | list_items]}

      _ ->
        {elements, :paragraph, [line]}
    end
  end

  defp finalize_parsing({elements, current_block, list_items}) do
    case current_block do
      :paragraph ->
        content = Enum.reverse(list_items) |> Enum.join("\n")
        [{:paragraph, content} | elements]

      :code_block ->
        content = Enum.reverse(list_items) |> Enum.join("\n")
        language = if length(list_items) > 1, do: hd(list_items), else: nil
        [{:code_block, language, content} | elements]

      _ ->
        elements
    end
  end

  defp parse_heading(line) do
    # Count leading # characters
    level = line
           |> String.graphemes()
           |> Enum.take_while(&(&1 == "#"))
           |> length()
           |> min(6)

    content = line
             |> String.replace_prefix(String.duplicate("#", level), "")
             |> String.trim()

    {level, content}
  end

  # Rendering functions

  @spec do_render([markdown_element()], non_neg_integer()) :: [String.t()]
  defp do_render(elements, width) do
    elements
    |> Enum.flat_map(&render_element(&1, width))
    |> Enum.flat_map(&wrap_text(&1, width))
  end

  @spec render_element(markdown_element(), non_neg_integer()) :: [String.t()]
  defp render_element(element, _width) do
    case element do
      {:heading, level, content} ->
        prefix = String.duplicate("#", level)
        ["#{prefix} #{content}", ""]

      {:paragraph, content} ->
        [content, ""]

      {:code_block, language, content} ->
        header = if language, do: "```#{language}", else: "```"
        footer = "```"
        [header, content, footer, ""]

      {:list_item, content} ->
        ["• #{content}", ""]

      _ ->
        [""]
    end
  end

  @spec wrap_text(String.t(), non_neg_integer()) :: [String.t()]
  defp wrap_text(text, width) do
    if String.length(text) <= width do
      [text]
    else
      # Simple word wrapping
      words = String.split(text, " ")
      {lines, _} = Enum.reduce(words, {[], 0}, fn word, {lines, current_length} ->
        word_length = String.length(word)

        if current_length + word_length + 1 <= width do
          # Add to current line
          case lines do
            [] -> {["#{word}"], word_length}
            [current | rest] -> {["#{current} #{word}" | rest], current_length + word_length + 1}
          end
        else
          # Start new line
          {[word | lines], word_length}
        end
      end)

      Enum.reverse(lines)
    end
  end

  # Helper functions for inline formatting

  @doc """
  Parses inline markdown elements like **bold**, *italic*, `code`, [links](url).
  """
  def parse_inline_markdown(text) do
    text
    # Bold
    |> String.replace(~r/\*\*(.*?)\*\*/, fn _, content -> "**#{content}**" end)
    # Italic
    |> String.replace(~r/\*(.*?)\*/, fn _, content -> "*#{content}*" end)
    # Code
    |> String.replace(~r/`([^`]+)`/, fn _, content -> "`#{content}`" end)
    # Links
    |> String.replace(~r/\[([^\]]+)\]\(([^)]+)\)/, fn _, text, url -> "[#{text}](#{url})" end)
  end

  @doc """
  Applies syntax highlighting to code blocks.
  This is a simplified version - in a real implementation you'd use a proper syntax highlighter.
  """
  def highlight_code(code, language) do
    # Simple syntax highlighting for common languages
    case language do
      "elixir" -> highlight_elixir(code)
      "rust" -> highlight_rust(code)
      _ -> code
    end
  end

  defp highlight_elixir(code) do
    code
    |> String.replace(~r/\b(def|defp|defmodule|defstruct|use|alias|import)\b/, "**\\1**")
    |> String.replace(~r/\b(do|end|fn|->)\b/, "*\\1*")
  end

  defp highlight_rust(code) do
    code
    |> String.replace(~r/\b(fn|let|mut|struct|impl|use|mod|pub)\b/, "**\\1**")
    |> String.replace(~r/\b(\{|\}|\(|\)|;)\b/, "*\\1*")
  end
end