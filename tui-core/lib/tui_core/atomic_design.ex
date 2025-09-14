defmodule TUICore.AtomicDesign do
  @moduledoc """
  Main atomic design system for Quintessence TUI.

  This module provides the complete atomic design system implementation,
  integrating all levels of the hierarchy (atoms, molecules, organisms,
  templates, pages) with hexagonal architecture principles.

  The system follows Swiss design principles and provides a clean separation
  between UI components and business logic through ports and adapters.
  """

  use Termite.Widget

  alias TUICore.AtomicDesign.{Atoms, Molecules, Organisms, Templates, Pages}

  defstruct [
    :current_page,
    :dimensions,
    :adapters,
    :state,
    :event_queue
  ]

  @type t :: %__MODULE__{
    current_page: Pages.t(),
    dimensions: %{width: non_neg_integer(), height: non_neg_integer()},
    adapters: adapters(),
    state: map(),
    event_queue: [Termite.event()]
  }

  @type adapters :: %{
    rendering: rendering_adapter(),
    input: input_adapter(),
    state_management: state_adapter(),
    event_bus: event_bus_adapter()
  }

  @type rendering_adapter :: %{
    render: (Pages.t(), map() -> [Termite.Widget.t()]),
    update_dimensions: (t(), non_neg_integer(), non_neg_integer() -> t())
  }

  @type input_adapter :: %{
    process_event: (Termite.event(), t() -> {t(), any()}),
    normalize_event: (any() -> Termite.event())
  }

  @type state_adapter :: %{
    load_state: (-> map()),
    save_state: (map() -> :ok),
    update_context: (Pages.t(), map() -> Pages.t())
  }

  @type event_bus_adapter :: %{
    publish: (any() -> :ok),
    subscribe: (atom(), function() -> :ok),
    unsubscribe: (atom() -> :ok)
  }

  @doc """
  Creates a new atomic design system instance.

  ## Examples

      iex> AtomicDesign.new(%{width: 120, height: 30}, adapters)
      # Creates a new atomic design system with default chat page
  """
  def new(dimensions, adapters) do
    %__MODULE__{
      current_page: Pages.new(:chat, dimensions),
      dimensions: dimensions,
      adapters: adapters,
      state: %{},
      event_queue: []
    }
  end

  @doc """
  Renders the current page using the rendering adapter.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.render(system)
      # Returns list of Termite widgets for current page
  """
  def render(%__MODULE__{current_page: page, adapters: %{rendering: rendering}}) do
    rendering.render.(page, %{})
  end

  @doc """
  Processes an input event through the atomic design system.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.handle_event(system, {:key, {:enter, []}})
      # Processes enter key event
  """
  def handle_event(%__MODULE__{} = system, event) do
    # Normalize event through input adapter
    normalized_event = system.adapters.input.normalize_event.(event)

    # Handle event through current page
    {new_page, result} = Pages.handle_event(system.current_page, normalized_event)

    # Update system with new page
    new_system = %{system | current_page: new_page}

    # Handle special results
    case result do
      :transition ->
        # Page transition occurred, system updated
        {new_system, :transition}
      :modal ->
        # Modal opened, system updated
        {new_system, :modal}
      {:error, reason} ->
        # Handle error through event bus
        system.adapters.event_bus.publish.({:ui_error, reason})
        {new_system, {:error, reason}}
      _ ->
        {new_system, result}
    end
  end

  @doc """
  Updates the system dimensions and propagates to current page.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.update_dimensions(system, 120, 30)
      # Updates system dimensions
  """
  def update_dimensions(%__MODULE__{} = system, width, height) do
    new_dimensions = %{width: width, height: height}

    # Update rendering adapter
    new_adapters = put_in(system.adapters.rendering,
      system.adapters.rendering.update_dimensions.(system, width, height))

    # Update current page dimensions
    new_page = Pages.new(Pages.type(system.current_page), new_dimensions,
      initial_context: Pages.context(system.current_page),
      initial_state: Pages.state(system.current_page))

    %{system |
      dimensions: new_dimensions,
      adapters: new_adapters,
      current_page: new_page
    }
  end

  @doc """
  Updates the current page context with new data.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.update_page_context(system, %{messages: [{"user", "Hello"}]})
      # Updates page context with new messages
  """
  def update_page_context(%__MODULE__{} = system, new_context) do
    new_page = system.adapters.state_management.update_context.(system.current_page, new_context)
    %{system | current_page: new_page}
  end

  @doc """
  Transitions to a different page type.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.transition_to(system, :settings)
      # Transitions to settings page
  """
  def transition_to(%__MODULE__{} = system, page_type, context \\ %{}) do
    new_page = Pages.new(page_type, system.dimensions, initial_context: context)
    %{system | current_page: new_page}
  end

  @doc """
  Gets the current page type.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.current_page_type(system)
      :chat
  """
  def current_page_type(%__MODULE__{current_page: page}) do
    Pages.type(page)
  end

  @doc """
  Gets the current page context.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.current_page_context(system)
      %{...}
  """
  def current_page_context(%__MODULE__{current_page: page}) do
    Pages.context(page)
  end

  @doc """
  Queues an event for later processing.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.queue_event(system, {:custom_event, data})
      # Queues event for later processing
  """
  def queue_event(%__MODULE__{} = system, event) do
    %{system | event_queue: system.event_queue ++ [event]}
  end

  @doc """
  Processes all queued events.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> system = AtomicDesign.queue_event(system, event1)
      iex> system = AtomicDesign.queue_event(system, event2)
      iex> AtomicDesign.process_event_queue(system)
      # Processes all queued events
  """
  def process_event_queue(%__MODULE__{} = system) do
    Enum.reduce(system.event_queue, {system, []}, fn event, {current_system, results} ->
      {new_system, result} = handle_event(current_system, event)
      {new_system, results ++ [result]}
    end)
    |> case do
      {final_system, results} ->
        {%{final_system | event_queue: []}, results}
    end
  end

  @doc """
  Saves the current system state using the state adapter.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.save_state(system)
      # Saves current state
  """
  def save_state(%__MODULE__{} = system) do
    state_to_save = %{
      current_page_type: Pages.type(system.current_page),
      page_context: Pages.context(system.current_page),
      page_state: Pages.state(system.current_page),
      dimensions: system.dimensions,
      system_state: system.state
    }

    system.adapters.state_management.save_state.(state_to_save)
    system
  end

  @doc """
  Loads system state using the state adapter.

  ## Examples

      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      iex> AtomicDesign.load_state(system)
      # Loads and applies saved state
  """
  def load_state(%__MODULE__{} = system) do
    case system.adapters.state_management.load_state.() do
      {:ok, saved_state} ->
        # Restore page
        page_type = Map.get(saved_state, :current_page_type, :chat)
        page_context = Map.get(saved_state, :page_context, %{})
        page_state = Map.get(saved_state, :page_state, %{})
        dimensions = Map.get(saved_state, :dimensions, system.dimensions)

        new_page = Pages.new(page_type, dimensions,
          initial_context: page_context,
          initial_state: page_state)

        # Restore system state
        system_state = Map.get(saved_state, :system_state, %{})

        %{system |
          current_page: new_page,
          dimensions: dimensions,
          state: system_state
        }
      :error ->
        system
    end
  end

  @doc """
  Creates default adapters for the atomic design system.

  This provides basic implementations that can be overridden with custom adapters.

  ## Examples

      iex> adapters = AtomicDesign.default_adapters()
      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      # Creates system with default adapters
  """
  def default_adapters do
    %{
      rendering: %{
        render: &Pages.render/2,
        update_dimensions: fn system, width, height ->
          %{system | dimensions: %{width: width, height: height}}
        end
      },
      input: %{
        process_event: &handle_event/2,
        normalize_event: &normalize_termite_event/1
      },
      state_management: %{
        load_state: fn -> {:ok, %{}} end,
        save_state: fn _state -> :ok end,
        update_context: &Pages.update_context/2
      },
      event_bus: %{
        publish: fn _event -> :ok end,
        subscribe: fn _topic, _handler -> :ok end,
        unsubscribe: fn _topic -> :ok end
      }
    }
  end

  @doc """
  Creates adapters for hexagonal architecture integration.

  This provides adapters that integrate with the ports defined in the
  hexagonal architecture (rendering, input, state management, event bus).

  ## Examples

      iex> ports = %{rendering: rendering_port, input: input_port, ...}
      iex> adapters = AtomicDesign.hexagonal_adapters(ports)
      iex> system = AtomicDesign.new(%{width: 80, height: 24}, adapters)
      # Creates system with hexagonal architecture adapters
  """
  def hexagonal_adapters(ports) do
    %{
      rendering: %{
        render: fn page, context ->
          ports.rendering.render_page(page, context)
        end,
        update_dimensions: fn system, width, height ->
          ports.rendering.update_dimensions(width, height)
          %{system | dimensions: %{width: width, height: height}}
        end
      },
      input: %{
        process_event: fn event, system ->
          ports.input.process_event(event, system)
        end,
        normalize_event: fn event ->
          ports.input.normalize_event(event)
        end
      },
      state_management: %{
        load_state: fn ->
          ports.state_management.load_ui_state()
        end,
        save_state: fn state ->
          ports.state_management.save_ui_state(state)
        end,
        update_context: fn page, context ->
          ports.state_management.update_page_context(page, context)
        end
      },
      event_bus: %{
        publish: fn event ->
          ports.event_bus.publish(:ui_events, event)
        end,
        subscribe: fn topic, handler ->
          ports.event_bus.subscribe(topic, handler)
        end,
        unsubscribe: fn topic ->
          ports.event_bus.unsubscribe(topic)
        end
      }
    }
  end

  # Private helper functions

  defp normalize_termite_event(event) do
    # Basic event normalization - in real implementation this would
    # handle various input formats and normalize to Termite events
    event
  end

  @doc """
  Gets all available atomic design components for external access.

  ## Examples

      iex> components = AtomicDesign.components()
      iex> components.atoms.text("Hello", :h1)
      # Access to all atomic design components
  """
  def components do
    %{
      atoms: Atoms,
      molecules: Molecules,
      organisms: Organisms,
      templates: Templates,
      pages: Pages
    }
  end

  @doc """
  Validates that all required adapters are present and properly configured.

  ## Examples

      iex> adapters = AtomicDesign.default_adapters()
      iex> AtomicDesign.validate_adapters(adapters)
      :ok
  """
  def validate_adapters(adapters) do
    required_keys = [:rendering, :input, :state_management, :event_bus]

    case Enum.all?(required_keys, &Map.has_key?(adapters, &1)) do
      true -> :ok
      false -> {:error, :missing_adapters}
    end
  end
end
