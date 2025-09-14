defmodule QuintessenceElixir.Ports.EventStore do
  @moduledoc """
  Port for event sourcing - defines the interface for storing and retrieving domain events.
  """

  @type event :: map()
  @type stream_id :: String.t()
  @type event_id :: String.t()

  @doc """
  Appends events to a stream.
  """
  @callback append_events(stream_id :: stream_id(), events :: [event()]) :: :ok | {:error, term()}

  @doc """
  Reads events from a stream.
  """
  @callback read_events(stream_id :: stream_id()) :: {:ok, [event()]} | {:error, term()}

  @doc """
  Reads events from a stream starting from a specific version.
  """
  @callback read_events_from_version(stream_id :: stream_id(), version :: integer()) :: {:ok, [event()]} | {:error, term()}
end
