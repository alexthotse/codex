defmodule TUICore.AtomicDesignTest do
  @moduledoc """
  Test suite for the atomic design system.

  This test validates that all components of the atomic design system
  work correctly together and follow the established patterns.
  """

  use ExUnit.Case

  alias TUICore.AtomicDesign.{Atoms, Molecules, Organisms, Templates, Pages}

  describe "Atoms" do
    test "text atoms render correctly" do
      # Test different text styles
      h1_text = Atoms.text("Title", :h1)
      caption_text = Atoms.text("Caption", :caption)

      assert h1_text.content == "Title"
      assert caption_text.content == "Caption"
    end

    test "button atoms render correctly" do
      button = Atoms.button("OK", :primary)
      assert String.contains?(button.content, "OK")
    end

    test "icon atoms render correctly" do
      check_icon = Atoms.icon(:check)
      assert check_icon.content == "✓"

      search_icon = Atoms.icon(:search)
      assert search_icon.content == "🔍"
    end

    test "color palette is accessible" do
      colors = Atoms.colors()
      assert colors.primary == :cyan
      assert colors.secondary == :white
      assert colors.success == :green
    end
  end

  describe "Molecules" do
    test "form fields render correctly" do
      form_field = Molecules.form_field("Name", "John")
      assert length(form_field) == 2  # label and input
    end

    test "navigation items render correctly" do
      nav_item = Molecules.nav_item(:home, "Home", active: true)
      assert length(nav_item) == 2  # icon and text
    end

    test "status displays render correctly" do
      status = Molecules.status_display(:connection_good, "Connected")
      assert length(status) == 2  # icon and text
    end

    test "progress indicators render correctly" do
      progress = Molecules.progress_indicator("Upload", 0.75)
      assert length(progress) == 2  # label and progress bar
    end
  end

  describe "Organisms" do
    test "status indicator organism renders correctly" do
      status_info = %{
        elapsed: 45,
        tokens: %{input: 100, output: 50, total: 150},
        connection: :connected
      }

      status = Organisms.status_indicator(status_info, 80, 3)
      assert length(status) >= 1  # At least status line
    end

    test "pager overlay organism renders correctly" do
      content = ["Line 1", "Line 2", "Line 3"]
      context = %{width: 80, height: 24}

      pager = Organisms.pager_overlay(content, "Test", context)
      assert length(pager) >= 3  # header, content, footer
    end

    test "chat widget organism renders correctly" do
      messages = [{"user", "Hello"}, {"assistant", "Hi there!"}]
      context = %{width: 80, height: 24, task_running: false}

      chat = Organisms.chat_widget(messages, "", context)
      assert length(chat) >= 2  # transcript and input areas
    end
  end

  describe "Templates" do
    test "main chat template renders correctly" do
      context = %{
        messages: [],
        input: "",
        task_running: false,
        status: %{elapsed: 0, tokens: %{input: 0, output: 0, total: 0}, connection: :connected},
        suggestions: [],
        mode: :normal
      }

      layout = %{width: 120, height: 30, sidebar_collapsed: false}

      chat_template = Templates.main_chat(context, layout)
      assert length(chat_template) >= 3  # sidebar, separator, main content
    end

    test "settings template renders correctly" do
      context = %{active_tab: :general, settings: %{theme: "dark"}}
      layout = %{width: 100, height: 30, modal_open: false}

      settings_template = Templates.settings(context, layout)
      assert length(settings_template) >= 3  # header, tabs, content
    end

    test "help template renders correctly" do
      context = %{active_topic: :overview}
      layout = %{width: 100, height: 30}

      help_template = Templates.help(context, layout)
      assert length(help_template) >= 4  # header, search, topics, content
    end
  end

  describe "Pages" do
    test "page creation works correctly" do
      page = Pages.new(:chat, %{width: 80, height: 24})
      assert Pages.type(page) == :chat
      assert Pages.current_page_type(page) == :chat
    end

    test "page rendering works correctly" do
      page = Pages.new(:chat, %{width: 80, height: 24})
      widgets = Pages.render(page, %{})
      assert length(widgets) >= 1
    end

    test "page context updates work correctly" do
      page = Pages.new(:chat, %{width: 80, height: 24})
      updated_page = Pages.update_context(page, %{messages: [{"user", "test"}]})
      assert Pages.context(updated_page).messages == [{"user", "test"}]
    end

    test "page transitions work correctly" do
      chat_page = Pages.new(:chat, %{width: 80, height: 24})
      settings_page = Pages.transition_to(chat_page, :settings)
      assert Pages.type(settings_page) == :settings
    end
  end

  describe "Integration" do
    test "complete atomic design system works together" do
      # Create a complete system
      adapters = TUICore.AtomicDesign.default_adapters()
      system = TUICore.AtomicDesign.new(%{width: 120, height: 30}, adapters)

      # Verify system creation
      assert system.dimensions.width == 120
      assert system.dimensions.height == 30
      assert TUICore.AtomicDesign.current_page_type(system) == :chat

      # Test rendering
      widgets = TUICore.AtomicDesign.render(system)
      assert length(widgets) >= 1

      # Test event handling
      {new_system, result} = TUICore.AtomicDesign.handle_event(system, {:key, {:enter, []}})
      assert result == :handled

      # Test page transition
      transitioned_system = TUICore.AtomicDesign.transition_to(system, :settings)
      assert TUICore.AtomicDesign.current_page_type(transitioned_system) == :settings
    end

    test "hexagonal adapters can be created" do
      # Mock ports
      mock_ports = %{
        rendering: %{render_page: fn _, _ -> [] end, update_dimensions: fn _, _ -> :ok end},
        input: %{process_event: fn _, _ -> {:ok, nil} end, normalize_event: fn e -> e end},
        state_management: %{load_ui_state: fn -> {:ok, %{}} end, save_ui_state: fn _ -> :ok end, update_page_context: fn p, c -> p end},
        event_bus: %{publish: fn _ -> :ok end, subscribe: fn _, _ -> :ok end, unsubscribe: fn _ -> :ok end}
      }

      adapters = TUICore.AtomicDesign.hexagonal_adapters(mock_ports)
      assert Map.has_key?(adapters, :rendering)
      assert Map.has_key?(adapters, :input)
      assert Map.has_key?(adapters, :state_management)
      assert Map.has_key?(adapters, :event_bus)
    end
  end
end
