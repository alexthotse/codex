defmodule TUIFeatures.ViewModels.BaseViewModel do
  @moduledoc """
  Base view model for MVVM pattern providing common functionality for all view models.
  """

  defmacro __using__(_opts) do
    quote do
      use GenServer
      require Logger

      # View model state
      defstruct model_pid: nil, view_pid: nil, commands: [], state: %{}

      @doc """
      Starts a new view model instance.
      """
      def start_link(opts \\ []) do
        model_pid = Keyword.get(opts, :model_pid, nil)
        view_pid = Keyword.get(opts, :view_pid, nil)

        GenServer.start_link(__MODULE__, %{model_pid: model_pid, view_pid: view_pid})
      end

      @doc """
      Executes a command.
      """
      def execute_command(view_model_pid, command, params \\ []) do
        GenServer.call(view_model_pid, {:execute_command, command, params})
      end

      @doc """
      Updates the view model state.
      """
      def update_state(view_model_pid, new_state) do
        GenServer.call(view_model_pid, {:update_state, new_state})
      end

      @doc """
      Gets the current state.
      """
      def get_state(view_model_pid) do
        GenServer.call(view_model_pid, :get_state)
      end

      # GenServer callbacks
      @impl GenServer
      def init(%{model_pid: model_pid, view_pid: view_pid} = args) do
        Logger.info("ViewModel initialized")

        # Subscribe to model changes if model exists
        if model_pid do
          TUIFeatures.Models.BaseModel.subscribe(model_pid, self())
        end

        state = %__MODULE__{
          model_pid: model_pid,
          view_pid: view_pid,
          commands: [],
          state: %{}
        }

        {:ok, state}
      end

      @impl GenServer
      def handle_call({:execute_command, command, params}, _from, view_model) do
        result = handle_command(command, params, view_model)
        {:reply, result, view_model}
      end

      @impl GenServer
      def handle_call({:update_state, new_state}, _from, view_model) do
        updated_state = %{view_model | state: Map.merge(view_model.state, new_state)}
        notify_view(updated_state)
        {:reply, :ok, updated_state}
      end

      @impl GenServer
      def handle_call(:get_state, _from, view_model) do
        {:reply, view_model.state, view_model}
      end

      @impl GenServer
      def handle_info({:model_updated, model_id, model_data}, view_model) do
        # Handle model updates
        updated_state = handle_model_update(model_id, model_data, view_model)
        notify_view(updated_state)
        {:noreply, updated_state}
      end

      # Private functions
      defp notify_view(view_model) do
        if view_model.view_pid do
          send(view_model.view_pid, {:view_model_updated, self(), view_model.state})
        end
      end

      # Override in concrete view models
      def handle_command(_command, _params, _view_model), do: {:error, :unknown_command}
      def handle_model_update(_model_id, _model_data, view_model), do: view_model

      defoverridable handle_command: 3, handle_model_update: 3
    end
  end
end
