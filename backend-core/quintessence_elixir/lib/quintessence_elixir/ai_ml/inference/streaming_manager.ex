defmodule QuintessenceElixir.AI.ML.Inference.StreamingManager do
  @moduledoc """
  Streaming Manager for handling real-time streaming inference responses.
  Manages WebSocket connections, SSE streams, and chunked responses.
  """

  use GenServer
  require Logger

  defmodule StreamSession do
    @moduledoc "Stream session structure"
    defstruct [
      :id,
      :request_id,
      :client_pid,
      :format,
      :buffer,
      :chunks_sent,
      :started_at,
      :last_activity,
      :status
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start a new streaming session.
  """
  def start_stream(request_id, client_pid, format \\ :sse) do
    session_id = generate_session_id()

    session = %StreamSession{
      id: session_id,
      request_id: request_id,
      client_pid: client_pid,
      format: format,
      buffer: [],
      chunks_sent: 0,
      started_at: DateTime.utc_now(),
      last_activity: DateTime.utc_now(),
      status: :active
    }

    GenServer.call(__MODULE__, {:start_session, session})
  end

  @doc """
  Send a chunk to a streaming session.
  """
  def send_chunk(session_id, chunk, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:send_chunk, session_id, chunk, metadata})
  end

  @doc """
  End a streaming session.
  """
  def end_stream(session_id, final_result \\ nil) do
    GenServer.call(__MODULE__, {:end_session, session_id, final_result})
  end

  @doc """
  Get streaming session status.
  """
  def get_session_status(session_id) do
    GenServer.call(__MODULE__, {:get_session_status, session_id})
  end

  @doc """
  List active streaming sessions.
  """
  def list_active_sessions do
    GenServer.call(__MODULE__, :list_active_sessions)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Streaming Manager")

    # Initialize sessions storage
    sessions = %{}

    # Schedule cleanup of inactive sessions
    schedule_cleanup()

    {:ok, %{sessions: sessions, stats: %{total_sessions: 0, active_sessions: 0}}}
  end

  @impl true
  def handle_call({:start_session, session}, _from, state) do
    new_sessions = Map.put(state.sessions, session.id, session)

    new_stats = state.stats
    |> update_in([:total_sessions], &(&1 + 1))
    |> update_in([:active_sessions], &(&1 + 1))

    Logger.info("Started streaming session: #{session.id}")

    {:reply, {:ok, session.id}, %{state | sessions: new_sessions, stats: new_stats}}
  end

  @impl true
  def handle_call({:end_session, session_id, final_result}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        # Send final result if provided
        if final_result do
          send_formatted_chunk(session, final_result, %{type: :final})
        end

        # Send end-of-stream marker
        send_formatted_chunk(session, "", %{type: :end})

        # Update session status
        updated_session = %{session | status: :completed}
        new_sessions = Map.put(state.sessions, session_id, updated_session)

        new_stats = update_in(state.stats.active_sessions, &max(0, &1 - 1))

        Logger.info("Ended streaming session: #{session_id}")

        {:reply, :ok, %{state | sessions: new_sessions, stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:get_session_status, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        status = %{
          id: session.id,
          status: session.status,
          chunks_sent: session.chunks_sent,
          started_at: session.started_at,
          last_activity: session.last_activity,
          format: session.format
        }
        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call(:list_active_sessions, _from, state) do
    active_sessions = state.sessions
    |> Enum.filter(fn {_id, session} -> session.status == :active end)
    |> Enum.map(fn {id, session} ->
      %{
        id: id,
        request_id: session.request_id,
        format: session.format,
        chunks_sent: session.chunks_sent,
        started_at: session.started_at
      }
    end)

    {:reply, active_sessions, state}
  end

  @impl true
  def handle_cast({:send_chunk, session_id, chunk, metadata}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        Logger.warning("Attempted to send chunk to unknown session: #{session_id}")
        {:noreply, state}

      session ->
        # Send chunk to client
        send_formatted_chunk(session, chunk, metadata)

        # Update session
        updated_session = session
        |> update_in([:chunks_sent], &(&1 + 1))
        |> Map.put(:last_activity, DateTime.utc_now())
        |> update_in([:buffer], &[chunk | &1])

        new_sessions = Map.put(state.sessions, session_id, updated_session)

        {:noreply, %{state | sessions: new_sessions}}
    end
  end

  @impl true
  def handle_info(:cleanup, state) do
    {new_sessions, cleaned_count} = cleanup_inactive_sessions(state.sessions)

    if cleaned_count > 0 do
      Logger.info("Cleaned up #{cleaned_count} inactive streaming sessions")
    end

    new_stats = update_in(state.stats.active_sessions, &max(0, &1 - cleaned_count))

    schedule_cleanup()
    {:noreply, %{state | sessions: new_sessions, stats: new_stats}}
  end

  # Private functions

  defp send_formatted_chunk(session, chunk, metadata) do
    formatted_chunk = case session.format do
      :sse ->
        format_sse_chunk(chunk, metadata)

      :websocket ->
        format_websocket_chunk(chunk, metadata)

      :raw ->
        chunk

      _ ->
        chunk
    end

    # Send to client process
    if is_pid(session.client_pid) and Process.alive?(session.client_pid) do
      send(session.client_pid, {:stream_chunk, session.id, formatted_chunk})
    else
      Logger.warning("Client process not alive for session: #{session.id}")
    end
  end

  defp format_sse_chunk(chunk, metadata) do
    event_type = Map.get(metadata, :type, :chunk)

    """
    event: #{event_type}
    data: #{Jason.encode!(%{chunk: chunk, metadata: metadata})}

    """
  end

  defp format_websocket_chunk(chunk, metadata) do
    %{
      type: :chunk,
      data: chunk,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }
  end

  defp cleanup_inactive_sessions(sessions) do
    now = DateTime.utc_now()
    timeout_seconds = 300  # 5 minutes

    {active_sessions, inactive_count} =
      Enum.reduce(sessions, {%{}, 0}, fn {id, session}, {acc, count} ->
        time_since_activity = DateTime.diff(now, session.last_activity, :second)

        if time_since_activity > timeout_seconds do
          # Session is inactive
          {acc, count + 1}
        else
          {Map.put(acc, id, session), count}
        end
      end)

    {active_sessions, inactive_count}
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 60_000)  # 1 minute
  end
end
