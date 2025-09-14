defmodule QuintessenceElixir.Application.SessionHandler do
  @moduledoc """
  Command handler for session-related commands in CQRS pattern.
  """

  alias QuintessenceElixir.Domain.SessionManager
  alias QuintessenceElixir.Ports.EventStore

  @event_store Application.compile_env(:quintessence_elixir, :event_store, QuintessenceElixir.Infrastructure.EventStoreAdapter)

  def handle(%{type: "CreateSession", data: data}) do
    case SessionManager.create_session(data) do
      {:ok, session} ->
        # Publish domain events
        events = [
          %{
            type: "SessionCreated",
            data: session,
            aggregate_id: session.id,
            aggregate_type: "Session"
          }
        ]

        case @event_store.append_events("session-#{session.id}", events) do
          :ok -> {:ok, session}
          error -> error
        end

      error -> error
    end
  end

  def handle(%{type: "UpdateSession", data: %{id: id} = data}) do
    case SessionManager.update_session(id, data) do
      {:ok, session} ->
        events = [
          %{
            type: "SessionUpdated",
            data: session,
            aggregate_id: id,
            aggregate_type: "Session"
          }
        ]

        case @event_store.append_events("session-#{id}", events) do
          :ok -> {:ok, session}
          error -> error
        end

      error -> error
    end
  end

  def handle(%{type: "CloseSession", data: %{id: id}}) do
    case SessionManager.close_session(id) do
      :ok ->
        events = [
          %{
            type: "SessionClosed",
            data: %{id: id},
            aggregate_id: id,
            aggregate_type: "Session"
          }
        ]

        case @event_store.append_events("session-#{id}", events) do
          :ok -> :ok
          error -> error
        end

      error -> error
    end
  end
end
