defmodule TUIFeatures.Views.BaseView do
  @moduledoc """
  Base view for MVVM pattern providing common functionality for all views.
  """

  defmacro __using__(_opts) do
    quote do
      use GenServer
      require Logger

      # View state
      defstruct view_model_pid: nil, state: %{}, renderer: nil

      @doc """
      Starts a new view instance.
      """
      def start_link(opts \\ []) do
        view_model_pid = Keyword.get(opts, :view_model_pid, nil)
        renderer = Keyword.get(opts, :renderer, &default_renderer/1)

        GenServer.start_link(__MODULE__, %{view_model_pid: view_model_pid, renderer: renderer})
      end

      @doc """
      Renders the view.
      """
      def render(view_pid) do
        GenServer.call(view_pid, :render)
      end

      @doc """
      Handles user input.
      """
      def handle_input(view_pid, input) do
        GenServer.call(view_pid, {:handle_input, input})
      end

      @doc """
      Updates the view state.
      """
      def update_view(view_pid, new_state) do
        GenServer.call(view_pid, {:update_view, new_state})
      end

      # GenServer callbacks
      @impl GenServer
      def init(%{view_model_pid: view_model_pid, renderer: renderer} = args) do
        Logger.info("View initialized")

        # Subscribe to view model changes if view model exists
        if view_model_pid do
          # Note: This assumes view models can notify views
          # In a real implementation, you might use a different mechanism
        end

        state = %__MODULE__{
          view_model_pid: view_model_pid,
          state: %{},
          renderer: renderer
        }

        {:ok, state}
      end

      @impl GenServer
      def handle_call(:render, _from, view) do
        rendered = view.renderer.(view.state)
        {:reply, rendered, view}
      end

      @impl GenServer
      def handle_call({:handle_input, input}, _from, view) do
        result = handle_user_input(input, view)
        {:reply, result, view}
      end

      @impl GenServer
      def handle_call({:update_view, new_state}, _from, view) do
        updated_state = %{view | state: Map.merge(view.state, new_state)}
        {:reply, :ok, updated_state}
      end

      @impl GenServer
      def handle_info({:view_model_updated, view_model_pid, view_model_state}, view) do
        # Handle view model updates
        updated_state = handle_view_model_update(view_model_pid, view_model_state, view)
        {:noreply, updated_state}
      end

      # Private functions
      defp default_renderer(state) do
        inspect(state, pretty: true)
      end

      # Override in concrete views
      def handle_user_input(_input, _view), do: :ok
      def handle_view_model_update(_view_model_pid, _view_model_state, view), do: view

      defoverridable handle_user_input: 2, handle_view_model_update: 3
    end
  end
end
