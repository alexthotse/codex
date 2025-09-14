defmodule TUIFeatures.Controllers.BaseController do
  @moduledoc """
  Base controller for MVVM pattern providing common functionality for all controllers.
  """

  defmacro __using__(_opts) do
    quote do
      use GenServer
      require Logger

      # Controller state
      defstruct view_model_pid: nil, view_pid: nil, model_pid: nil, state: %{}

      @doc """
      Starts a new controller instance.
      """
      def start_link(opts \\ []) do
        view_model_pid = Keyword.get(opts, :view_model_pid, nil)
        view_pid = Keyword.get(opts, :view_pid, nil)
        model_pid = Keyword.get(opts, :model_pid, nil)

        GenServer.start_link(__MODULE__, %{
          view_model_pid: view_model_pid,
          view_pid: view_pid,
          model_pid: model_pid
        })
      end

      @doc """
      Handles user actions.
      """
      def handle_action(controller_pid, action, params \\ []) do
        GenServer.call(controller_pid, {:handle_action, action, params})
      end

      @doc """
      Updates the controller state.
      """
      def update_controller_state(controller_pid, new_state) do
        GenServer.call(controller_pid, {:update_state, new_state})
      end

      # GenServer callbacks
      @impl GenServer
      def init(%{view_model_pid: view_model_pid, view_pid: view_pid, model_pid: model_pid} = args) do
        Logger.info("Controller initialized")

        state = %__MODULE__{
          view_model_pid: view_model_pid,
          view_pid: view_pid,
          model_pid: model_pid,
          state: %{}
        }

        {:ok, state}
      end

      @impl GenServer
      def handle_call({:handle_action, action, params}, _from, controller) do
        result = handle_user_action(action, params, controller)
        {:reply, result, controller}
      end

      @impl GenServer
      def handle_call({:update_state, new_state}, _from, controller) do
        updated_state = %{controller | state: Map.merge(controller.state, new_state)}
        {:reply, :ok, updated_state}
      end

      @impl GenServer
      def handle_info({:view_updated, view_pid, view_state}, controller) do
        # Handle view updates
        updated_controller = handle_view_update(view_pid, view_state, controller)
        {:noreply, updated_controller}
      end

      @impl GenServer
      def handle_info({:view_model_updated, view_model_pid, view_model_state}, controller) do
        # Handle view model updates
        updated_controller = handle_view_model_update(view_model_pid, view_model_state, controller)
        {:noreply, updated_controller}
      end

      # Private functions - override in concrete controllers
      def handle_user_action(_action, _params, _controller), do: :ok
      def handle_view_update(_view_pid, _view_state, controller), do: controller
      def handle_view_model_update(_view_model_pid, _view_model_state, controller), do: controller

      defoverridable handle_user_action: 3, handle_view_update: 3, handle_view_model_update: 3
    end
  end
end
