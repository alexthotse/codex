defmodule TUIFeatures.Models.BaseModel do
  @moduledoc """
  Base model for MVVM pattern providing common functionality for all models.
  """

  defmacro __using__(_opts) do
    quote do
      use GenServer
      require Logger

      # Model state management
      defstruct id: nil, data: %{}, observers: [], last_updated: nil

      @doc """
      Starts a new model instance.
      """
      def start_link(opts \\ []) do
        id = Keyword.get(opts, :id, generate_id())
        GenServer.start_link(__MODULE__, %{id: id}, name: via_tuple(id))
      end

      @doc """
      Gets the model data.
      """
      def get_data(model_pid) do
        GenServer.call(model_pid, :get_data)
      end

      @doc """
      Updates the model data.
      """
      def update_data(model_pid, new_data) do
        GenServer.call(model_pid, {:update_data, new_data})
      end

      @doc """
      Subscribes to model changes.
      """
      def subscribe(model_pid, observer_pid) do
        GenServer.call(model_pid, {:subscribe, observer_pid})
      end

      @doc """
      Unsubscribes from model changes.
      """
      def unsubscribe(model_pid, observer_pid) do
        GenServer.call(model_pid, {:unsubscribe, observer_pid})
      end

      # GenServer callbacks
      @impl GenServer
      def init(state) do
        Logger.info("Model #{state.id} initialized")
        {:ok, struct(__MODULE__, Map.put(state, :last_updated, DateTime.utc_now()))}
      end

      @impl GenServer
      def handle_call(:get_data, _from, model) do
        {:reply, model.data, model}
      end

      @impl GenServer
      def handle_call({:update_data, new_data}, _from, model) do
        updated_model = %{
          model |
          data: Map.merge(model.data, new_data),
          last_updated: DateTime.utc_now()
        }

        # Notify observers
        notify_observers(updated_model.observers, updated_model)

        {:reply, :ok, updated_model}
      end

      @impl GenServer
      def handle_call({:subscribe, observer_pid}, _from, model) do
        updated_observers = [observer_pid | model.observers]
        {:reply, :ok, %{model | observers: updated_observers}}
      end

      @impl GenServer
      def handle_call({:unsubscribe, observer_pid}, _from, model) do
        updated_observers = List.delete(model.observers, observer_pid)
        {:reply, :ok, %{model | observers: updated_observers}}
      end

      # Private functions
      defp via_tuple(id) do
        {:via, Registry, {TUIFeatures.Registry, {__MODULE__, id}}}
      end

      defp generate_id do
        :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
      end

      defp notify_observers(observers, model) do
        Enum.each(observers, fn observer ->
          send(observer, {:model_updated, model.id, model.data})
        end)
      end

      # Override in concrete models
      defoverridable init: 1
    end
  end
end
