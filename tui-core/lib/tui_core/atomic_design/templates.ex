defmodule TUICore.AtomicDesign.Templates do
  @moduledoc """
  Atomic design templates - page-level layouts and structure templates.

  Templates provide the high-level structure and layout for entire pages or
  major sections of the application. They define the overall framework into
  which organisms and molecules are placed, ensuring consistent page structure
  while maintaining Swiss design principles.
  """

  use Termite.Widget

  alias TUICore.AtomicDesign.{Atoms, Molecules, Organisms}

  @doc """
  Creates a main chat template - primary application layout with sidebar, main content, and status.

  ## Examples

      iex> Templates.main_chat(%{messages: [], input: "", status: %{}}, %{width: 120, height: 30})
      # Main chat layout

      iex> Templates.main_chat(context, %{width: 120, height: 30, sidebar_collapsed: true})
      # Main chat with collapsed sidebar
  """
  def main_chat(context, layout) do
    width = layout.width
    height = layout.height
    sidebar_collapsed = Map.get(layout, :sidebar_collapsed, false)

    # Layout calculations
    sidebar_width = if sidebar_collapsed, do: 3, else: 20
    main_width = width - sidebar_width - 1  # -1 for separator

    # Sidebar navigation
    nav_sections = [
      {"Chat", :chat},
      {"Files", :file},
      {"Search", :search},
      {"Settings", :settings},
      {"Help", :help}
    ]

    active_section = Map.get(context, :active_section, :chat)

    sidebar_widgets = Organisms.nav_sidebar(nav_sections, active_section, %{
      width: sidebar_width,
      height: height,
      collapsed: sidebar_collapsed
    })

    # Separator
    separator_widget = Atoms.divider(:vertical, height, x: sidebar_width, y: 0)

    # Main content area
    main_x = sidebar_width + 1
    main_context = %{
      width: main_width,
      height: height,
      task_running: Map.get(context, :task_running, false),
      status_info: Map.get(context, :status, %{}),
      suggestions: Map.get(context, :suggestions, []),
      mode: Map.get(context, :mode, :normal)
    }

    main_widgets = Organisms.chat_widget(
      Map.get(context, :messages, []),
      Map.get(context, :input, ""),
      main_context
    )

    # Position main widgets
    main_widgets = Enum.map(main_widgets, fn widget ->
      %{widget | x: widget.x + main_x}
    end)

    sidebar_widgets ++ [separator_widget] ++ main_widgets
  end

  @doc """
  Creates a settings template - organized configuration interface with sections and form fields.

  ## Examples

      iex> Templates.settings(%{active_tab: :general, settings: %{theme: "dark"}}, %{width: 100, height: 30})
      # Settings page with general tab active

      iex> Templates.settings(context, %{width: 100, height: 30, modal_open: true})
      # Settings with modal dialog open
  """
  def settings(context, layout) do
    width = layout.width
    height = layout.height
    active_tab = Map.get(context, :active_tab, :general)
    settings = Map.get(context, :settings, %{})
    modal_open = Map.get(layout, :modal_open, false)

    widgets = []

    # Header
    title_widget = Atoms.text("Settings", :h1, x: 2, y: 0, width: width - 4)
    widgets = widgets ++ [title_widget]

    # Tab navigation
    tabs = [:general, :appearance, :behavior, :advanced]
    tab_widgets = tabs
    |> Enum.with_index()
    |> Enum.map(fn {tab, index} ->
      active = tab == active_tab
      tab_x = index * 15
      Molecules.tab(Atom.to_string(tab), active: active, x: tab_x, y: 2)
    end)
    |> List.flatten()

    widgets = widgets ++ tab_widgets

    # Content area based on active tab
    content_y = 4
    content_widgets = case active_tab do
      :general ->
        render_general_settings(settings, width, height - content_y, content_y)
      :appearance ->
        render_appearance_settings(settings, width, height - content_y, content_y)
      :behavior ->
        render_behavior_settings(settings, width, height - content_y, content_y)
      :advanced ->
        render_advanced_settings(settings, width, height - content_y, content_y)
    end

    widgets = widgets ++ content_widgets

    # Modal overlay if open
    if modal_open do
      modal_context = Map.get(context, :modal, %{title: "Confirm", content: "Save changes?", buttons: ["Yes", "No"]})
      modal_widgets = Organisms.modal_dialog(
        modal_context.title,
        modal_context.content,
        modal_context.buttons,
        %{width: 50, height: 8, x: 25, y: 10}
      )
      widgets = widgets ++ modal_widgets
    end

    widgets
  end

  @doc """
  Creates a help template - documentation and assistance interface.

  ## Examples

      iex> Templates.help(%{active_topic: :getting_started}, %{width: 100, height: 30})
      # Help page showing getting started guide

      iex> Templates.help(context, %{width: 100, height: 30, search_query: "commands"})
      # Help with search active
  """
  def help(context, layout) do
    width = layout.width
    height = layout.height
    active_topic = Map.get(context, :active_topic, :overview)
    search_query = Map.get(context, :search_query)

    widgets = []

    # Header with search
    title_widget = Atoms.text("Help & Documentation", :h1, x: 2, y: 0, width: width - 4)
    widgets = widgets ++ [title_widget]

    # Search bar
    search_y = 2
    if search_query do
      search_widgets = Molecules.search_input(search_query, width: width - 4, x: 2, y: search_y)
      widgets = widgets ++ search_widgets
    else
      search_placeholder = Molecules.search_input("", placeholder: "Search help topics...", width: width - 4, x: 2, y: search_y)
      widgets = widgets ++ search_placeholder
    end

    # Topic navigation
    topics = [
      {:overview, "Overview"},
      {:getting_started, "Getting Started"},
      {:commands, "Commands"},
      {:shortcuts, "Keyboard Shortcuts"},
      {:troubleshooting, "Troubleshooting"},
      {:api, "API Reference"}
    ]

    topic_widgets = topics
    |> Enum.with_index()
    |> Enum.map(fn {{topic_id, topic_name}, index} ->
      active = topic_id == active_topic
      Molecules.nav_item(topic_id, topic_name, active: active, width: 25, x: 2, y: 5 + index * 2)
    end)
    |> List.flatten()

    widgets = widgets ++ topic_widgets

    # Content area
    content_x = 30
    content_width = width - content_x - 2
    content_y = 5
    content_height = height - content_y - 2

    content_widgets = render_help_content(active_topic, content_width, content_height, content_x, content_y)
    widgets = widgets ++ content_widgets

    widgets
  end

  @doc """
  Creates a dashboard template - overview interface with multiple panels and metrics.

  ## Examples

      iex> Templates.dashboard(%{metrics: %{messages: 150, uptime: "2h 30m"}}, %{width: 120, height: 30})
      # Dashboard with metrics

      iex> Templates.dashboard(context, %{width: 120, height: 30, layout: :grid})
      # Dashboard in grid layout
  """
  def dashboard(context, layout) do
    width = layout.width
    height = layout.height
    metrics = Map.get(context, :metrics, %{})
    layout_mode = Map.get(layout, :layout, :panels)

    widgets = []

    # Header
    title_widget = Atoms.text("Dashboard", :h1, x: 2, y: 0, width: width - 4)
    widgets = widgets ++ [title_widget]

    # Quick stats bar
    stats_y = 2
    stats = [
      {"Messages", metrics[:messages] || 0},
      {"Uptime", metrics[:uptime] || "0m"},
      {"Active Tasks", metrics[:active_tasks] || 0},
      {"Memory", metrics[:memory] || "0MB"}
    ]

    stat_widgets = stats
    |> Enum.with_index()
    |> Enum.map(fn {{label, value}, index} ->
      stat_x = index * 25 + 2
      Molecules.key_value(label, to_string(value), width: 20, x: stat_x, y: stats_y)
    end)
    |> List.flatten()

    widgets = widgets ++ stat_widgets

    # Main content area
    content_y = 5

    case layout_mode do
      :grid ->
        grid_widgets = render_dashboard_grid(metrics, width, height - content_y, 2, content_y)
        widgets ++ grid_widgets
      :panels ->
        panel_widgets = render_dashboard_panels(metrics, width, height - content_y, 2, content_y)
        widgets ++ panel_widgets
    end
  end

  @doc """
  Creates a file browser template - file system navigation and management interface.

  ## Examples

      iex> Templates.file_browser(%{current_path: "/home/user", files: [...]}, %{width: 100, height: 30})
      # File browser showing directory contents

      iex> Templates.file_browser(context, %{width: 100, height: 30, view_mode: :details})
      # File browser in detailed view
  """
  def file_browser(context, layout) do
    width = layout.width
    height = layout.height
    current_path = Map.get(context, :current_path, "/")
    files = Map.get(context, :files, [])
    selected_file = Map.get(context, :selected_file)
    view_mode = Map.get(layout, :view_mode, :list)

    widgets = []

    # Header with current path
    path_widget = Molecules.breadcrumb(String.split(current_path, "/"), x: 2, y: 0)
    widgets = widgets ++ path_widget

    # Toolbar
    toolbar_y = 2
    toolbar_buttons = ["New", "Open", "Delete", "Refresh"]
    toolbar_widgets = toolbar_buttons
    |> Enum.with_index()
    |> Enum.map(fn {label, index} ->
      Atoms.button(label, :secondary, x: index * 10 + 2, y: toolbar_y)
    end)

    widgets = widgets ++ toolbar_widgets

    # File list
    list_y = 4
    list_height = height - list_y - 2

    case view_mode do
      :list ->
        file_widgets = render_file_list(files, selected_file, width - 4, list_height, 2, list_y)
        widgets ++ file_widgets
      :details ->
        file_widgets = render_file_details(files, selected_file, width - 4, list_height, 2, list_y)
        widgets ++ file_widgets
      :icons ->
        file_widgets = render_file_icons(files, selected_file, width - 4, list_height, 2, list_y)
        widgets ++ file_widgets
    end
  end

  @doc """
  Creates a modal overlay template - full-screen overlay with centered content.

  ## Examples

      iex> Templates.modal_overlay(:loading, "Processing request...", %{width: 80, height: 24})
      # Loading modal

      iex> Templates.modal_overlay(:error, "Connection failed", %{width: 80, height: 24, actions: ["Retry", "Cancel"]})
      # Error modal with actions
  """
  def modal_overlay(type, content, layout) do
    width = layout.width
    height = layout.height
    actions = Map.get(layout, :actions, [])

    # Semi-transparent background
    background_widget = Atoms.text(String.duplicate(" ", width * height), :body,
      background: :surface, x: 0, y: 0, width: width)

    # Centered modal content
    modal_width = min(60, width - 8)
    modal_height = min(12, height - 6)
    modal_x = div(width - modal_width, 2)
    modal_y = div(height - modal_height, 2)

    modal_widgets = case type do
      :loading ->
        render_loading_modal(content, modal_width, modal_height, modal_x, modal_y)
      :error ->
        render_error_modal(content, actions, modal_width, modal_height, modal_x, modal_y)
      :success ->
        render_success_modal(content, actions, modal_width, modal_height, modal_x, modal_y)
      :info ->
        render_info_modal(content, actions, modal_width, modal_height, modal_x, modal_y)
    end

    [background_widget] ++ modal_widgets
  end

  # Private helper functions for template rendering

  defp render_general_settings(settings, width, height, y_offset) do
    fields = [
      {"Username", settings[:username] || ""},
      {"Email", settings[:email] || ""},
      {"Language", settings[:language] || "en"},
      {"Timezone", settings[:timezone] || "UTC"}
    ]

    fields
    |> Enum.with_index()
    |> Enum.map(fn {{label, value}, index} ->
      Molecules.form_field(label, value, width: width - 4, x: 2, y: y_offset + index * 3)
    end)
    |> List.flatten()
  end

  defp render_appearance_settings(settings, width, height, y_offset) do
    [
      Molecules.key_value("Theme", settings[:theme] || "dark", x: 2, y: y_offset),
      Molecules.key_value("Font Size", settings[:font_size] || "medium", x: 2, y: y_offset + 2),
      Molecules.key_value("Color Scheme", settings[:color_scheme] || "default", x: 2, y: y_offset + 4)
    ]
    |> List.flatten()
  end

  defp render_behavior_settings(settings, width, height, y_offset) do
    [
      Molecules.key_value("Auto-save", (settings[:auto_save] && "Enabled") || "Disabled", x: 2, y: y_offset),
      Molecules.key_value("Notifications", (settings[:notifications] && "Enabled") || "Disabled", x: 2, y: y_offset + 2),
      Molecules.key_value("Keyboard Shortcuts", settings[:shortcuts] || "Default", x: 2, y: y_offset + 4)
    ]
    |> List.flatten()
  end

  defp render_advanced_settings(settings, width, height, y_offset) do
    [
      Molecules.key_value("Debug Mode", (settings[:debug] && "Enabled") || "Disabled", x: 2, y: y_offset),
      Molecules.key_value("Log Level", settings[:log_level] || "info", x: 2, y: y_offset + 2),
      Molecules.key_value("Cache Size", "#{settings[:cache_size] || 100}MB", x: 2, y: y_offset + 4)
    ]
    |> List.flatten()
  end

  defp render_help_content(topic, width, height, x, y) do
    content = case topic do
      :overview -> """
      Welcome to Quintessence TUI

      A powerful terminal user interface for AI-assisted development.

      Features:
      • Natural language chat interface
      • File system integration
      • Command execution
      • Multi-modal input (text, images)
      """
      :getting_started -> """
      Getting Started

      1. Type your message in the input field
      2. Press Enter to send
      3. Use @ to search for files
      4. Use / for commands
      5. Press Esc twice for conversation history
      """
      :commands -> """
      Available Commands

      /clear - Clear conversation
      /model - Change AI model
      /help - Show this help
      /quit - Exit application

      Use Tab for auto-completion
      """
      _ -> "Content for #{topic} coming soon..."
    end

    # Simple text rendering (would use markdown in real implementation)
    content
    |> String.split("\n")
    |> Enum.with_index()
    |> Enum.map(fn {line, index} ->
      Atoms.text(line, :body, x: x, y: y + index, width: width)
    end)
  end

  defp render_dashboard_grid(metrics, width, height, x, y) do
    # Simple 2x2 grid layout
    panel_width = div(width - 6, 2)  # -6 for spacing
    panel_height = div(height - 6, 2)

    panels = [
      {"Messages", metrics[:messages] || 0, x, y},
      {"Active Tasks", metrics[:active_tasks] || 0, x + panel_width + 3, y},
      {"Memory Usage", metrics[:memory] || "0MB", x, y + panel_height + 3},
      {"Uptime", metrics[:uptime] || "0m", x + panel_width + 3, y + panel_height + 3}
    ]

    panels
    |> Enum.map(fn {title, value, px, py} ->
      # Panel border
      border = Atoms.border(:single, panel_width, panel_height, x: px, y: py)
      # Title
      title_widget = Atoms.text(title, :emphasis, x: px + 1, y: py, width: panel_width - 2)
      # Value
      value_widget = Atoms.text(to_string(value), :h2, x: px + 1, y: py + 2, width: panel_width - 2)

      border ++ [title_widget, value_widget]
    end)
    |> List.flatten()
  end

  defp render_dashboard_panels(metrics, width, height, x, y) do
    # Horizontal panel layout
    panel_height = height - 4

    [
      render_metric_panel("System Status", metrics, div(width, 2) - 2, panel_height, x, y),
      render_metric_panel("Activity", metrics, div(width, 2) - 2, panel_height, x + div(width, 2) + 2, y)
    ]
    |> List.flatten()
  end

  defp render_metric_panel(title, metrics, width, height, x, y) do
    # Panel border
    border = Atoms.border(:single, width, height, x: x, y: y)
    # Title
    title_widget = Atoms.text(" #{title} ", :emphasis, background: :surface, x: x, y: y, width: width)

    # Metrics list
    metrics_list = [
      "Messages: #{metrics[:messages] || 0}",
      "Tasks: #{metrics[:active_tasks] || 0}",
      "Memory: #{metrics[:memory] || "0MB"}",
      "Uptime: #{metrics[:uptime] || "0m"}"
    ]

    metric_widgets = metrics_list
    |> Enum.with_index()
    |> Enum.map(fn {metric, index} ->
      Atoms.text(" #{metric} ", :body, x: x + 1, y: y + 2 + index, width: width - 2)
    end)

    border ++ [title_widget] ++ metric_widgets
  end

  defp render_file_list(files, selected_file, width, height, x, y) do
    files
    |> Enum.take(height)
    |> Enum.with_index()
    |> Enum.map(fn {file, index} ->
      is_selected = file == selected_file
      style = if is_selected, do: :emphasis, else: :body
      color = if is_selected, do: :primary, else: :secondary

      icon = if file.type == :directory, do: :folder, else: :file
      icon_widget = Atoms.icon(icon, x: x, y: y + index)
      name_widget = Atoms.text(" #{file.name}", style, color: color, x: x + 2, y: y + index, width: width - 2)

      [icon_widget, name_widget]
    end)
    |> List.flatten()
  end

  defp render_file_details(files, selected_file, width, height, x, y) do
    headers = ["Name", "Size", "Modified"]
    header_widgets = Organisms.data_table(headers, [], %{width: width, x: x, y: y})

    # File rows
    file_rows = files
    |> Enum.take(height - 2)  # -2 for headers
    |> Enum.map(fn file ->
      [file.name, format_file_size(file.size), file.modified]
    end)

    row_widgets = Organisms.data_table([], file_rows, %{width: width, x: x, y: y + 2, selectable: true, selected_row: 0})

    header_widgets ++ row_widgets
  end

  defp render_file_icons(files, selected_file, width, height, x, y) do
    # Simple icon grid layout
    icons_per_row = div(width, 12)  # 10 chars per icon + 2 spacing

    files
    |> Enum.with_index()
    |> Enum.map(fn {file, index} ->
      row = div(index, icons_per_row)
      col = rem(index, icons_per_row)

      icon_x = x + col * 12
      icon_y = y + row * 3

      is_selected = file == selected_file
      color = if is_selected, do: :primary, else: :secondary

      icon = if file.type == :directory, do: :folder, else: :file
      icon_widget = Atoms.icon(icon, color: color, x: icon_x, y: icon_y)
      name_widget = Atoms.text(file.name, :caption, color: color, x: icon_x, y: icon_y + 1, width: 10)

      [icon_widget, name_widget]
    end)
    |> List.flatten()
  end

  defp render_loading_modal(content, width, height, x, y) do
    border = Atoms.border(:single, width, height, x: x, y: y)
    title = Atoms.text(" Loading ", :emphasis, x: x + 1, y: y, width: width - 2)
    spinner = Molecules.loading_spinner(content, 0, x: x + 2, y: y + 2)

    border ++ [title] ++ spinner
  end

  defp render_error_modal(content, actions, width, height, x, y) do
    border = Atoms.border(:single, width, height, color: :error, x: x, y: y)
    title = Atoms.text(" Error ", :emphasis, color: :error, x: x + 1, y: y, width: width - 2)
    message = Atoms.text(" #{content} ", :body, x: x + 1, y: y + 2, width: width - 2)

    button_widgets = actions
    |> Enum.with_index()
    |> Enum.map(fn {action, index} ->
      Atoms.button(action, :primary, x: x + 2 + index * 12, y: y + height - 2)
    end)

    border ++ [title, message] ++ button_widgets
  end

  defp render_success_modal(content, actions, width, height, x, y) do
    border = Atoms.border(:single, width, height, color: :success, x: x, y: y)
    title = Atoms.text(" Success ", :emphasis, color: :success, x: x + 1, y: y, width: width - 2)
    message = Atoms.text(" #{content} ", :body, x: x + 1, y: y + 2, width: width - 2)

    button_widgets = actions
    |> Enum.with_index()
    |> Enum.map(fn {action, index} ->
      Atoms.button(action, :primary, x: x + 2 + index * 12, y: y + height - 2)
    end)

    border ++ [title, message] ++ button_widgets
  end

  defp render_info_modal(content, actions, width, height, x, y) do
    border = Atoms.border(:single, width, height, color: :info, x: x, y: y)
    title = Atoms.text(" Information ", :emphasis, color: :info, x: x + 1, y: y, width: width - 2)
    message = Atoms.text(" #{content} ", :body, x: x + 1, y: y + 2, width: width - 2)

    button_widgets = actions
    |> Enum.with_index()
    |> Enum.map(fn {action, index} ->
      Atoms.button(action, :primary, x: x + 2 + index * 12, y: y + height - 2)
    end)

    border ++ [title, message] ++ button_widgets
  end

  defp format_file_size(size) when is_integer(size) do
    cond do
      size < 1024 -> "#{size} B"
      size < 1024 * 1024 -> "#{div(size, 1024)} KB"
      size < 1024 * 1024 * 1024 -> "#{div(size, 1024 * 1024)} MB"
      true -> "#{div(size, 1024 * 1024 * 1024)} GB"
    end
  end

  defp format_file_size(_), do: "?"
end
