defmodule QuintessenceElixir.Ports.Persistence do
  @moduledoc """
  Port for persistence - defines the interface for data persistence operations.
  """

  @type entity :: map()
  @type id :: String.t() | integer()
  @type query :: map()
  @type result :: {:ok, term()} | {:error, term()}

  @doc """
  Saves an entity.
  """
  @callback save(entity :: entity()) :: result()

  @doc """
  Finds an entity by ID.
  """
  @callback find_by_id(id :: id()) :: result()

  @doc """
  Finds entities matching a query.
  """
  @callback find(query :: query()) :: result()

  @doc """
  Updates an entity.
  """
  @callback update(id :: id(), changes :: map()) :: result()

  @doc """
  Deletes an entity by ID.
  """
  @callback delete(id :: id()) :: result()
end
