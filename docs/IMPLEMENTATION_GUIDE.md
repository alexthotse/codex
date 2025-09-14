# Quintessence Implementation Guide

## Overview

This implementation guide provides technical standards and best practices for developing Quintessence components and features. It ensures consistency, performance, and maintainability across the entire codebase.

## Project Structure

### Elixir Application Structure

```
quintessence_elixir/
├── lib/
│   ├── quintessence_elixir/
│   │   ├── application.ex          # Main application supervisor
│   │   ├── components/             # Reusable UI components
│   │   │   ├── atoms/             # Basic components (buttons, inputs)
│   │   │   ├── molecules/         # Compound components (form fields)
│   │   │   ├── organisms/         # Complex components (chat widget)
│   │   │   └── templates/         # Page layouts
│   │   ├── core/                  # Core business logic
│   │   ├── ports/                 # Port interfaces
│   │   └── adapters/              # Port implementations
│   ├── quintessence_elixir.ex     # Main module
│   └── web/                       # Phoenix web interface
│       ├── controllers/
│       ├── live/
│       ├── components/
│       └── views/
├── test/
│   ├── support/                   # Test helpers and factories
│   └── quintessence_elixir_test.exs
├── config/
│   ├── config.exs
│   ├── dev.exs
│   ├── test.exs
│   └── prod.exs
└── mix.exs
```

### Component Organization

#### Atoms Directory
```
components/atoms/
├── button.ex
├── input.ex
├── icon.ex
├── badge.ex
├── label.ex
└── avatar.ex
```

#### Molecules Directory
```
components/molecules/
├── form_field.ex
├── nav_item.ex
├── status_display.ex
├── action_group.ex
└── search_input.ex
```

#### Organisms Directory
```
components/organisms/
├── chat_widget.ex
├── status_indicator.ex
├── pager.ex
├── search_interface.ex
└── modal.ex
```

## Coding Standards

### Elixir Conventions

#### Module Naming
```elixir
# Good: Descriptive module names
defmodule QuintessenceElixir.Components.Atoms.Button do
  # Implementation
end

# Avoid: Generic names
defmodule Button do
  # Implementation
end
```

#### Function Naming
```elixir
# Good: Verb-based names for actions
def handle_submit(params), do: # implementation
def validate_input(input), do: # implementation
def render_component(assigns), do: # implementation

# Good: Predicate functions end with ?
def valid?(input), do: # implementation
def empty?(list), do: # implementation
```

#### Pattern Matching
```elixir
# Good: Use pattern matching in function heads
def handle_event("save", %{"data" => data}, socket) do
  # Save logic
end

def handle_event("cancel", _params, socket) do
  # Cancel logic
end

# Avoid: Large case statements
def handle_event(event, params, socket) do
  case event do
    "save" -> # logic
    "cancel" -> # logic
    _ -> # default
  end
end
```

### Phoenix LiveView Patterns

#### Component Structure
```elixir
defmodule QuintessenceElixir.Components.Atoms.Button do
  use Phoenix.Component
  use Phoenix.HTML

  @doc """
  Renders a button component.

  ## Examples

      <.button phx-click="save">Save</.button>
      <.button variant="secondary" disabled>Cancel</.button>
  """
  attr :variant, :string, default: "primary", values: ["primary", "secondary", "ghost", "danger"]
  attr :size, :string, default: "md", values: ["sm", "md", "lg"]
  attr :disabled, :boolean, default: false
  attr :loading, :boolean, default: false
  attr :rest, :global

  def button(assigns) do
    ~H"""
    <button
      class={button_classes(assigns)}
      disabled={@disabled}
      {@rest}
    >
      <%= render_slot(@inner_block) %>
    </button>
    """
  end

  defp button_classes(assigns) do
    base_classes = "inline-flex items-center justify-center rounded-md font-medium transition-colors focus:outline-none focus:ring-2 focus:ring-offset-2"

    variant_classes = case assigns.variant do
      "primary" -> "bg-blue-600 text-white hover:bg-blue-700 focus:ring-blue-500"
      "secondary" -> "bg-gray-200 text-gray-900 hover:bg-gray-300 focus:ring-gray-500"
      "ghost" -> "text-gray-700 hover:bg-gray-100 focus:ring-gray-500"
      "danger" -> "bg-red-600 text-white hover:bg-red-700 focus:ring-red-500"
    end

    size_classes = case assigns.size do
      "sm" -> "px-3 py-1.5 text-sm"
      "md" -> "px-4 py-2 text-base"
      "lg" -> "px-6 py-3 text-lg"
    end

    [base_classes, variant_classes, size_classes]
    |> Enum.join(" ")
  end
end
```

#### State Management
```elixir
defmodule MyLiveView do
  use Phoenix.LiveView

  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:loading, false)
      |> assign(:data, [])
      |> assign(:errors, [])

    {:ok, socket}
  end

  def handle_event("load_data", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> start_async(:load_data, fn -> load_data() end)

    {:noreply, socket}
  end

  def handle_async(:load_data, {:ok, data}, socket) do
    socket =
      socket
      |> assign(:loading, false)
      |> assign(:data, data)

    {:noreply, socket}
  end

  def handle_async(:load_data, {:exit, reason}, socket) do
    socket =
      socket
      |> assign(:loading, false)
      |> assign(:errors, ["Failed to load data: #{reason}"])

    {:noreply, socket}
  end
end
```

### Styling Standards

#### Tailwind CSS Classes
```elixir
# Good: Semantic class names
def button_classes(assigns) do
  [
    "inline-flex",
    "items-center",
    "justify-center",
    "rounded-md",
    "font-medium",
    "transition-colors",
    "focus:outline-none",
    "focus:ring-2",
    "focus:ring-offset-2"
  ]
end

# Avoid: Long concatenated strings
def button_classes(assigns) do
  "inline-flex items-center justify-center rounded-md font-medium transition-colors focus:outline-none focus:ring-2 focus:ring-offset-2"
end
```

#### CSS Custom Properties
```css
/* Design tokens as CSS custom properties */
:root {
  --color-quintessence-blue: #0066CC;
  --color-quintessence-gray: #4A4A4A;
  --color-success: #10B981;
  --color-warning: #F59E0B;
  --color-error: #EF4444;

  --font-family-primary: 'Inter', system-ui, sans-serif;
  --font-size-body: 1rem;
  --font-size-h1: 2.5rem;

  --space-4: 4px;
  --space-8: 8px;
  --space-16: 16px;
  --space-24: 24px;
}
```

### Accessibility Implementation

#### ARIA Attributes
```elixir
def input(assigns) do
  ~H"""
  <div class="form-field">
    <label for={@id} class="form-label">
      <%= @label %>
    </label>
    <input
      type={@type}
      id={@id}
      name={@name}
      value={@value}
      aria-invalid={@error && true}
      aria-describedby={@error && "#{@id}-error"}
      {@rest}
    />
    <%= if @error do %>
      <div id={"#{@id}-error"} class="error-message" role="alert">
        <%= @error %>
      </div>
    <% end %>
  </div>
  """
end
```

#### Keyboard Navigation
```elixir
def modal(assigns) do
  ~H"""
  <div
    id={@id}
    class="modal-overlay"
    phx-hook="Modal"
    phx-keydown={@on_escape && "close_modal"}
    phx-click-away={@on_close}
  >
    <div
      class="modal-content"
      role="dialog"
      aria-modal="true"
      aria-labelledby={"#{@id}-title"}
      tabindex="-1"
    >
      <header>
        <h2 id={"#{@id}-title"}><%= @title %></h2>
        <button
          phx-click={@on_close}
          aria-label="Close modal"
        >
          <.icon name="close" />
        </button>
      </header>
      <div class="modal-body">
        <%= render_slot(@inner_block) %>
      </div>
    </div>
  </div>
  """
end
```

### Testing Standards

#### Unit Tests
```elixir
defmodule QuintessenceElixir.Components.Atoms.ButtonTest do
  use ExUnit.Case, async: true
  use Phoenix.Component

  import Phoenix.LiveViewTest

  test "renders primary button" do
    html = render_component(&button/1, variant: "primary", id: "test-button")

    assert html =~ "bg-blue-600"
    assert html =~ "text-white"
    assert html =~ ~s(id="test-button")
  end

  test "renders disabled button" do
    html = render_component(&button/1, disabled: true)

    assert html =~ "disabled"
    assert html =~ "aria-disabled"
  end

  test "emits click event" do
    {:ok, view, _html} = live_isolated(Phoenix.Component, button/1,
      assigns: %{phx_click: "test_event"}
    )

    view
    |> element("button")
    |> render_click()

    assert_push_event(view, "test_event")
  end
end
```

#### Integration Tests
```elixir
defmodule QuintessenceElixir.ChatWidgetTest do
  use QuintessenceElixirWeb.ConnCase, async: true
  use Phoenix.LiveViewTest

  test "sends message", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/chat")

    view
    |> form("#message-form", message: %{content: "Hello"})
    |> render_submit()

    assert render(view) =~ "Hello"
  end

  test "displays typing indicator", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/chat")

    # Simulate typing event
    view |> render_hook("typing_start", %{})

    assert render(view) =~ "typing"
  end
end
```

### Performance Optimization

#### Component Memoization
```elixir
defmodule OptimizedComponent do
  use Phoenix.Component

  def render(assigns) do
    # Use assigns to memoize expensive computations
    assigns = assign_new(assigns, :computed_data, fn ->
      expensive_computation(assigns.data)
    end)

    ~H"""
    <div>
      <%= @computed_data %>
    </div>
    """
  end

  defp expensive_computation(data) do
    # Cache result or use memoization
    Process.get({__MODULE__, data}) || begin
      result = # expensive operation
      Process.put({__MODULE__, data}, result)
      result
    end
  end
end
```

#### Lazy Loading
```elixir
defmodule LazyLoadedComponent do
  use Phoenix.Component
  use Phoenix.LiveComponent

  def mount(socket) do
    {:ok, assign(socket, :loaded, false, :data, nil)}
  end

  def handle_event("load", _params, socket) do
    # Load data asynchronously
    {:noreply, start_async(socket, :load_data, fn -> load_data() end)}
  end

  def handle_async(:load_data, {:ok, data}, socket) do
    {:noreply, assign(socket, :loaded, true, :data, data)}
  end

  def render(assigns) do
    ~H"""
    <div>
      <%= if @loaded do %>
        <%= render_loaded(@data) %>
      <% else %>
        <button phx-click="load" phx-target={@myself}>
          Load Content
        </button>
      <% end %>
    </div>
    """
  end
end
```

### Error Handling

#### Graceful Degradation
```elixir
def safe_render(assigns) do
  try do
    render_component(assigns)
  rescue
    e ->
      Logger.error("Component render failed: #{inspect(e)}")
      render_fallback(assigns)
  end
end

defp render_fallback(assigns) do
  ~H"""
  <div class="error-state">
    <p>Something went wrong. Please try again.</p>
    <button phx-click="retry">Retry</button>
  </div>
  """
end
```

### Code Quality Tools

#### Mix Tasks
```elixir
# mix.exs
defp aliases do
  [
    "quality": ["format", "credo", "sobelow", "dialyzer"],
    "test.ci": ["test", "coveralls.html"]
  ]
end
```

#### Pre-commit Hooks
```bash
#!/bin/bash
# .git/hooks/pre-commit

mix format --check-formatted
mix credo --strict
mix test
```

### Deployment Standards

#### Environment Configuration
```elixir
# config/runtime.exs
import Config

config :quintessence_elixir,
  environment: System.get_env("MIX_ENV", "dev"),
  secret_key_base: System.fetch_env!("SECRET_KEY_BASE"),
  database_url: System.fetch_env!("DATABASE_URL")

# Environment-specific configs
if config_env() == :prod do
  config :quintessence_elixir,
    force_ssl: true,
    cache_static_manifest: true
end
```

#### Health Checks
```elixir
defmodule HealthCheck do
  def check do
    %{
      database: check_database(),
      external_services: check_external_services(),
      system_resources: check_system_resources()
    }
  end

  defp check_database do
    # Database connectivity check
  end

  defp check_external_services do
    # External API checks
  end

  defp check_system_resources do
    # Memory, CPU, disk checks
  end
end
```

### Monitoring and Logging

#### Structured Logging
```elixir
defmodule LoggerHelper do
  require Logger

  def log_user_action(user_id, action, metadata \\ %{}) do
    Logger.info("User action",
      user_id: user_id,
      action: action,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    )
  end

  def log_error(error, context \\ %{}) do
    Logger.error("Application error",
      error: inspect(error),
      context: context,
      stacktrace: __STACKTRACE__
    )
  end
end
```

#### Metrics Collection
```elixir
defmodule Metrics do
  def increment_counter(name, tags \\ %{}) do
    # Send to metrics backend (Prometheus, etc.)
  end

  def measure_duration(name, fun, tags \\ %{}) do
    start_time = System.monotonic_time(:millisecond)
    result = fun.()
    duration = System.monotonic_time(:millisecond) - start_time

    # Record duration metric
    increment_counter("#{name}_duration", Map.put(tags, :duration, duration))

    result
  end
end
```

### Security Best Practices

#### Input Validation
```elixir
defmodule Validation do
  def validate_email(email) when is_binary(email) do
    case Regex.match?(~r/^[^\s]+@[^\s]+\.[^\s]+$/, email) do
      true -> {:ok, String.downcase(email)}
      false -> {:error, "Invalid email format"}
    end
  end

  def validate_required(value, field_name) do
    case value do
      nil -> {:error, "#{field_name} is required"}
      "" -> {:error, "#{field_name} cannot be empty"}
      _ -> {:ok, value}
    end
  end
end
```

#### CSRF Protection
```elixir
# router.ex
pipeline :browser do
  plug :accepts, ["html"]
  plug :fetch_session
  plug :fetch_live_flash
  plug :put_root_layout, html: {QuintessenceElixir.Layouts, :root}
  plug :protect_from_forgery
  plug :put_secure_browser_headers
end
```

---

This implementation guide ensures that all Quintessence development follows consistent, high-quality standards. Regular reviews and updates keep these practices current with evolving best practices.