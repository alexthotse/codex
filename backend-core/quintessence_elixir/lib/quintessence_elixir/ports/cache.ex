defmodule QuintessenceElixir.Ports.Cache do
  @moduledoc """
  Port for caching - defines the interface for caching operations.
  """

  @type key :: String.t() | atom()
  @type value :: term()
  @type ttl :: integer() | :infinity

  @doc """
  Gets a value from cache.
  """
  @callback get(key :: key()) :: {:ok, value()} | {:error, :not_found} | {:error, term()}

  @doc """
  Puts a value in cache.
  """
  @callback put(key :: key(), value :: value()) :: :ok | {:error, term()}

  @doc """
  Puts a value in cache with TTL.
  """
  @callback put(key :: key(), value :: value(), ttl :: ttl()) :: :ok | {:error, term()}

  @doc """
  Deletes a value from cache.
  """
  @callback delete(key :: key()) :: :ok | {:error, term()}

  @doc """
  Clears all cache entries.
  """
  @callback clear() :: :ok | {:error, term()}
end
