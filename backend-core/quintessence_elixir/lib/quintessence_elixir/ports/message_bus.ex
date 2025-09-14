defmodule QuintessenceElixir.Ports.MessageBus do
  @moduledoc """
  Port for event-driven messaging - defines the interface for publishing and subscribing to messages.
  """

  @type message :: map()
  @type topic :: String.t()
  @type subscriber :: (message() -> :ok)

  @doc """
  Publishes a message to a topic.
  """
  @callback publish(topic :: topic(), message :: message()) :: :ok | {:error, term()}

  @doc """
  Subscribes to messages on a topic.
  """
  @callback subscribe(topic :: topic(), subscriber :: subscriber()) :: :ok | {:error, term()}

  @doc """
  Unsubscribes from messages on a topic.
  """
  @callback unsubscribe(topic :: topic(), subscriber :: subscriber()) :: :ok | {:error, term()}
end
