defmodule QuintessenceElixir.Application.Config do
  @moduledoc """
  Configuration module for dependency injection and hexagonal architecture wiring.
  """

  @doc """
  Returns the configured event store adapter.
  """
  def event_store do
    Application.get_env(:quintessence_elixir, :event_store, QuintessenceElixir.Infrastructure.EventStoreAdapter)
  end

  @doc """
  Returns the configured command bus adapter.
  """
  def command_bus do
    Application.get_env(:quintessence_elixir, :command_bus, QuintessenceElixir.Infrastructure.CommandBusAdapter)
  end

  @doc """
  Returns the configured message bus adapter.
  """
  def message_bus do
    Application.get_env(:quintessence_elixir, :message_bus, QuintessenceElixir.Infrastructure.MessageBusAdapter)
  end

  @doc """
  Returns the configured cache adapter.
  """
  def cache do
    Application.get_env(:quintessence_elixir, :cache, QuintessenceElixir.Infrastructure.CacheAdapter)
  end

  @doc """
  Returns the configured persistence adapter.
  """
  def persistence do
    Application.get_env(:quintessence_elixir, :persistence, QuintessenceElixir.Infrastructure.PersistenceAdapter)
  end

  @doc """
  Returns the configured feature flags.
  """
  def feature_flags do
    Application.get_env(:quintessence_elixir, :feature_flags, %{})
  end

  @doc """
  Checks if a feature flag is enabled.
  """
  def feature_enabled?(feature) do
    feature_flags()[feature] == true
  end
end
