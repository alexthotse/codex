defmodule QuintessenceElixir.Infrastructure.FeatureFlags do
  @moduledoc """
  Feature flags system for runtime feature toggling.
  """

  use GenServer
  require Logger

  @doc """
  Starts the feature flags system.
  """
  def start_link(opts \\ []) do
    flags = Keyword.get(opts, :flags, %{})
    GenServer.start_link(__MODULE__, flags, name: __MODULE__)
  end

  @doc """
  Checks if a feature is enabled.
  """
  def enabled?(feature) do
    GenServer.call(__MODULE__, {:enabled?, feature})
  end

  @doc """
  Enables a feature.
  """
  def enable(feature) do
    GenServer.call(__MODULE__, {:enable, feature})
  end

  @doc """
  Disables a feature.
  """
  def disable(feature) do
    GenServer.call(__MODULE__, {:disable, feature})
  end

  @doc """
  Gets all feature flags.
  """
  def get_all() do
    GenServer.call(__MODULE__, :get_all)
  end

  @doc """
  Sets multiple feature flags.
  """
  def set_flags(flags) do
    GenServer.call(__MODULE__, {:set_flags, flags})
  end

  # GenServer callbacks

  @impl GenServer
  def init(flags) do
    Logger.info("Feature flags initialized with #{map_size(flags)} flags")
    {:ok, flags}
  end

  @impl GenServer
  def handle_call({:enabled?, feature}, _from, flags) do
    enabled = Map.get(flags, feature, false)
    {:reply, enabled, flags}
  end

  @impl GenServer
  def handle_call({:enable, feature}, _from, flags) do
    new_flags = Map.put(flags, feature, true)
    Logger.info("Feature #{feature} enabled")
    {:reply, :ok, new_flags}
  end

  @impl GenServer
  def handle_call({:disable, feature}, _from, flags) do
    new_flags = Map.put(flags, feature, false)
    Logger.info("Feature #{feature} disabled")
    {:reply, :ok, new_flags}
  end

  @impl GenServer
  def handle_call(:get_all, _from, flags) do
    {:reply, flags, flags}
  end

  @impl GenServer
  def handle_call({:set_flags, new_flags}, _from, _flags) do
    Logger.info("Feature flags updated with #{map_size(new_flags)} flags")
    {:reply, :ok, new_flags}
  end
end
