defmodule TUICore.AtomicDesign.Pages do
  @moduledoc """
  Atomic design pages - complete page implementations using the template system.

  Pages are the highest level of the atomic design hierarchy. They represent
  complete user interfaces that combine templates with application state,
  event handling, and business logic. Each page manages its own lifecycle
  and coordinates between the template, organisms, and application services.
  """

  use Termite.Widget

  alias TUICore.AtomicDesign.Templates

  defstruct [
    :type,
    :context,
    :layout,
    :event_handlers,
    :state,
    :width,
    :height
  ]

  @type t :: %__MODULE__{
    type: page_type(),
    context: map(),
    layout: map(),
    event_handlers: %{optional(atom()) => function()},
    state: map(),
    width: non_neg_integer(),
    height: non_neg_integer()
  }

  @type page_type :: :chat | :settings | :help | :dashboard | :file_browser | :modal

  @doc """
  Creates a new page instance.

  ## Examples

      iex> Pages.new(:chat, %{width: 120, height: 30})
      # Creates a new chat page

      iex> Pages.new(:settings, %{width: 100, height: 30}, initial_context: %{active_tab: :general})
      # Creates a settings page with initial context
  """
  def new(type, dimensions, opts \\ []) do
    width = dimensions.width
    height = dimensions.height
    initial_context = Keyword.get(opts, :initial_context, %{})
    initial_state = Keyword.get(opts, :initial_state, %{})

    %__MODULE__{
      type: type,
      context: default_context(type) |> Map.merge(initial_context),
      layout: default_layout(type, width, height),
      event_handlers: default_event_handlers(type),
      state: initial_state,
      width: width,
      height: height
    }
  end

  @doc """
  Renders a page based on its type and current state.

  ## Examples

      iex> page = Pages.new(:chat, %{width: 80, height: 24})
      iex> Pages.render(page, %{})
      # Renders the chat page
  """
  def render(%__MODULE__{type: type, context: context, layout: layout}, _app_context) do
    case type do
      :chat -> Templates.main_chat(context, layout)
      :settings -> Templates.settings(context, layout)
      :help -> Templates.help(context, layout)
      :dashboard -> Templates.dashboard(context, layout)
      :file_browser -> Templates.file_browser(context, layout)
      :modal -> Templates.modal_overlay(context.type, context.content, layout)
    end
  end

  @doc """
  Handles events for a page, delegating to appropriate event handlers.

  ## Examples

      iex> page = Pages.new(:chat, %{width: 80, height: 24})
      iex> Pages.handle_event(page, {:key, {:enter, []}})
      # Handles enter key press on chat page
  """
  def handle_event(%__MODULE__{event_handlers: handlers} = page, event) do
    # Find matching event handler
    handler = find_event_handler(handlers, event)

    if handler do
      case handler.(page, event) do
        {:ok, new_page} -> {new_page, :handled}
        {:transition, new_page_type, new_context} ->
          new_page = new(new_page_type, %{width: page.width, height: page.height}, initial_context: new_context)
          {new_page, :transition}
        {:modal, modal_type, modal_content} ->
          modal_page = new(:modal, %{width: page.width, height: page.height},
            initial_context: %{type: modal_type, content: modal_content})
          {modal_page, :modal}
        {:error, reason} -> {page, {:error, reason}}
      end
    else
      {page, :not_handled}
    end
  end

  @doc """
  Updates page context with new data.

  ## Examples

      iex> page = Pages.new(:chat, %{width: 80, height: 24})
      iex> Pages.update_context(page, %{messages: [{"user", "Hello"}]})
      # Updates chat page with new messages
  """
  def update_context(%__MODULE__{} = page, new_context) do
    %{page | context: Map.merge(page.context, new_context)}
  end

  @doc """
  Updates page state.

  ## Examples

      iex> page = Pages.new(:chat, %{width: 80, height: 24})
      iex> Pages.update_state(page, %{connected: true})
      # Updates page state
  """
  def update_state(%__MODULE__{} = page, new_state) do
    %{page | state: Map.merge(page.state, new_state)}
  end

  @doc """
  Gets the current page type.

  ## Examples

      iex> page = Pages.new(:chat, %{width: 80, height: 24})
      iex> Pages.type(page)
      :chat
  """
  def type(%__MODULE__{type: type}), do: type

  @doc """
  Gets the current page context.

  ## Examples

      iex> page = Pages.new(:chat, %{width: 80, height: 24})
      iex> Pages.context(page)
      %{...}
  """
  def context(%__MODULE__{context: context}), do: context

  @doc """
  Gets the current page state.

  ## Examples

      iex> page = Pages.new(:chat, %{width: 80, height: 24})
      iex> Pages.state(page)
      %{}
  """
  def state(%__MODULE__{state: state}), do: state

  # Private functions

  defp default_context(:chat) do
    %{
      active_section: :chat,
      messages: [],
      input: "",
      task_running: false,
      status: %{elapsed: 0, tokens: %{input: 0, output: 0, total: 0}, connection: :connected},
      suggestions: [],
      mode: :normal
    }
  end

  defp default_context(:settings) do
    %{
      active_tab: :general,
      settings: %{
        username: "",
        email: "",
        language: "en",
        timezone: "UTC",
        theme: "dark",
        font_size: "medium",
        color_scheme: "default",
        auto_save: true,
        notifications: true,
        shortcuts: "default",
        debug: false,
        log_level: "info",
        cache_size: 100
      }
    }
  end

  defp default_context(:help) do
    %{
      active_topic: :overview,
      search_query: nil
    }
  end

  defp default_context(:dashboard) do
    %{
      metrics: %{
        messages: 0,
        uptime: "0m",
        active_tasks: 0,
        memory: "0MB"
      }
    }
  end

  defp default_context(:file_browser) do
    %{
      current_path: "/",
      files: [],
      selected_file: nil,
      view_mode: :list
    }
  end

  defp default_context(:modal) do
    %{
      type: :info,
      content: ""
    }
  end

  defp default_layout(type, width, height) do
    case type do
      :chat -> %{width: width, height: height, sidebar_collapsed: false}
      :settings -> %{width: width, height: height, modal_open: false}
      :help -> %{width: width, height: height}
      :dashboard -> %{width: width, height: height, layout: :panels}
      :file_browser -> %{width: width, height: height, view_mode: :list}
      :modal -> %{width: width, height: height, actions: []}
    end
  end

  defp default_event_handlers(:chat) do
    %{
      enter: &handle_chat_enter/2,
      escape: &handle_chat_escape/2,
      character: &handle_chat_character/2,
      arrow_up: &handle_chat_arrow_up/2,
      arrow_down: &handle_chat_arrow_down/2,
      tab: &handle_chat_tab/2
    }
  end

  defp default_event_handlers(:settings) do
    %{
      tab: &handle_settings_tab/2,
      enter: &handle_settings_enter/2,
      escape: &handle_settings_escape/2,
      arrow_left: &handle_settings_arrow_left/2,
      arrow_right: &handle_settings_arrow_right/2
    }
  end

  defp default_event_handlers(:help) do
    %{
      character: &handle_help_character/2,
      enter: &handle_help_enter/2,
      escape: &handle_help_escape/2,
      arrow_up: &handle_help_arrow_up/2,
      arrow_down: &handle_help_arrow_down/2
    }
  end

  defp default_event_handlers(:dashboard) do
    %{
      escape: &handle_dashboard_escape/2,
      character: &handle_dashboard_character/2
    }
  end

  defp default_event_handlers(:file_browser) do
    %{
      enter: &handle_file_browser_enter/2,
      escape: &handle_file_browser_escape/2,
      arrow_up: &handle_file_browser_arrow_up/2,
      arrow_down: &handle_file_browser_arrow_down/2,
      character: &handle_file_browser_character/2
    }
  end

  defp default_event_handlers(:modal) do
    %{
      enter: &handle_modal_enter/2,
      escape: &handle_modal_escape/2,
      tab: &handle_modal_tab/2
    }
  end

  # Event handler implementations

  # Chat page handlers
  defp handle_chat_enter(page, _event) do
    # Submit message
    message = page.context.input
    if message != "" do
      new_messages = page.context.messages ++ [{"user", message}]
      new_context = %{page.context |
        messages: new_messages,
        input: "",
        task_running: true
      }
      {:ok, %{page | context: new_context}}
    else
      {:ok, page}
    end
  end

  defp handle_chat_escape(page, _event) do
    # Double escape for backtrack mode
    case page.state[:escape_count] do
      1 ->
        # Activate backtrack
        new_context = %{page.context | mode: :backtrack}
        {:ok, %{page | context: new_context, state: %{page.state | escape_count: 0}}}
      _ ->
        # First escape
        {:ok, %{page | state: %{page.state | escape_count: 1}}}
    end
  end

  defp handle_chat_character(page, {:key, {:char, char}}) do
    new_input = page.context.input <> char
    new_context = %{page.context | input: new_input}
    {:ok, %{page | context: new_context, state: %{page.state | escape_count: 0}}}
  end

  defp handle_chat_arrow_up(page, _event) do
    # Navigate suggestions or history
    {:ok, page}
  end

  defp handle_chat_arrow_down(page, _event) do
    # Navigate suggestions or history
    {:ok, page}
  end

  defp handle_chat_tab(page, _event) do
    # Auto-complete
    {:ok, page}
  end

  # Settings page handlers
  defp handle_settings_tab(page, _event) do
    # Switch tabs
    tabs = [:general, :appearance, :behavior, :advanced]
    current_index = Enum.find_index(tabs, &(&1 == page.context.active_tab))
    next_index = rem(current_index + 1, length(tabs))
    next_tab = Enum.at(tabs, next_index)

    new_context = %{page.context | active_tab: next_tab}
    {:ok, %{page | context: new_context}}
  end

  defp handle_settings_enter(page, _event) do
    # Save settings
    new_layout = %{page.layout | modal_open: true}
    new_context = %{page.context | modal: %{title: "Save Settings", content: "Save changes?", buttons: ["Yes", "No"]}}
    {:ok, %{page | layout: new_layout, context: Map.put(page.context, :modal, new_context.modal)}}
  end

  defp handle_settings_escape(page, _event) do
    # Go back to chat
    {:transition, :chat, %{}}
  end

  defp handle_settings_arrow_left(page, _event) do
    handle_settings_tab(page, :previous)
  end

  defp handle_settings_arrow_right(page, _event) do
    handle_settings_tab(page, :next)
  end

  # Help page handlers
  defp handle_help_character(page, {:key, {:char, char}}) do
    # Update search query
    current_query = page.context.search_query || ""
    new_query = current_query <> char
    new_context = %{page.context | search_query: new_query}
    {:ok, %{page | context: new_context}}
  end

  defp handle_help_enter(page, _event) do
    # Perform search
    {:ok, page}
  end

  defp handle_help_escape(page, _event) do
    # Clear search or go back
    if page.context.search_query do
      new_context = %{page.context | search_query: nil}
      {:ok, %{page | context: new_context}}
    else
      {:transition, :chat, %{}}
    end
  end

  defp handle_help_arrow_up(page, _event) do
    # Navigate topics
    topics = [:overview, :getting_started, :commands, :shortcuts, :troubleshooting, :api]
    current_index = Enum.find_index(topics, &(&1 == page.context.active_topic))
    prev_index = if current_index == 0, do: length(topics) - 1, else: current_index - 1
    prev_topic = Enum.at(topics, prev_index)

    new_context = %{page.context | active_topic: prev_topic}
    {:ok, %{page | context: new_context}}
  end

  defp handle_help_arrow_down(page, _event) do
    # Navigate topics
    topics = [:overview, :getting_started, :commands, :shortcuts, :troubleshooting, :api]
    current_index = Enum.find_index(topics, &(&1 == page.context.active_topic))
    next_index = rem(current_index + 1, length(topics))
    next_topic = Enum.at(topics, next_index)

    new_context = %{page.context | active_topic: next_topic}
    {:ok, %{page | context: new_context}}
  end

  # Dashboard page handlers
  defp handle_dashboard_escape(page, _event) do
    {:transition, :chat, %{}}
  end

  defp handle_dashboard_character(page, {:key, {:char, char}}) do
    case char do
      "g" -> # Switch to grid layout
        new_layout = %{page.layout | layout: :grid}
        {:ok, %{page | layout: new_layout}}
      "p" -> # Switch to panels layout
        new_layout = %{page.layout | layout: :panels}
        {:ok, %{page | layout: new_layout}}
      _ -> {:ok, page}
    end
  end

  # File browser page handlers
  defp handle_file_browser_enter(page, _event) do
    # Open selected file or enter directory
    {:ok, page}
  end

  defp handle_file_browser_escape(page, _event) do
    {:transition, :chat, %{}}
  end

  defp handle_file_browser_arrow_up(page, _event) do
    # Navigate files up
    {:ok, page}
  end

  defp handle_file_browser_arrow_down(page, _event) do
    # Navigate files down
    {:ok, page}
  end

  defp handle_file_browser_character(page, {:key, {:char, char}}) do
    case char do
      "l" -> # Switch to list view
        new_layout = %{page.layout | view_mode: :list}
        {:ok, %{page | layout: new_layout}}
      "d" -> # Switch to details view
        new_layout = %{page.layout | view_mode: :details}
        {:ok, %{page | layout: new_layout}}
      "i" -> # Switch to icons view
        new_layout = %{page.layout | view_mode: :icons}
        {:ok, %{page | layout: new_layout}}
      _ -> {:ok, page}
    end
  end

  # Modal page handlers
  defp handle_modal_enter(page, _event) do
    # Confirm modal action
    {:transition, :chat, %{}}  # Return to previous page
  end

  defp handle_modal_escape(page, _event) do
    # Cancel modal
    {:transition, :chat, %{}}  # Return to previous page
  end

  defp handle_modal_tab(page, _event) do
    # Navigate modal buttons
    {:ok, page}
  end

  # Helper functions

  defp find_event_handler(handlers, event) do
    case event do
      {:key, {:enter, _}} -> handlers[:enter]
      {:key, {:escape, _}} -> handlers[:escape]
      {:key, {:tab, _}} -> handlers[:tab]
      {:key, {:arrow_up, _}} -> handlers[:arrow_up]
      {:key, {:arrow_down, _}} -> handlers[:arrow_down]
      {:key, {:arrow_left, _}} -> handlers[:arrow_left]
      {:key, {:arrow_right, _}} -> handlers[:arrow_right]
      {:key, {:char, _}} -> handlers[:character]
      _ -> nil
    end
  end
end
