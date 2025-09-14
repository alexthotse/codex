defmodule QuintessenceElixir.SessionManager do
  @moduledoc """
  Session Manager GenServer for managing user sessions.
  Handles session lifecycle, configuration loading, and concurrent session handling.
  """

  use GenServer
  require Logger

  defmodule Session do
    @moduledoc """
    Session data structure.
    """
    defstruct [
      :id,
      :user_id,
      :config,
      :state,
      :created_at,
      :last_activity,
      :tasks,
      :metadata
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new session with the given configuration.
  """
  def create_session(user_id, config \\ %{}) do
    GenServer.call(__MODULE__, {:create_session, user_id, config})
  end

  @doc """
  Get session by ID.
  """
  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id})
  end

  @doc """
  Update session configuration.
  """
  def update_session_config(session_id, config) do
    GenServer.call(__MODULE__, {:update_session_config, session_id, config})
  end

  @doc """
  End a session.
  """
  def end_session(session_id) do
    GenServer.call(__MODULE__, {:end_session, session_id})
  end

  @doc """
  List all active sessions.
  """
  def list_sessions do
    GenServer.call(__MODULE__, :list_sessions)
  end

  @doc """
  Update session activity timestamp.
  """
  def touch_session(session_id) do
    GenServer.cast(__MODULE__, {:touch_session, session_id})
  end

  @doc """
  Clean up expired sessions.
  """
  def cleanup_expired_sessions do
    GenServer.cast(__MODULE__, :cleanup_expired_sessions)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Session Manager")

    # Initialize optimized ETS table for session storage
    :ets.new(:sessions, [
      :named_table,
      :set,
      :protected,
      read_concurrency: true,
      write_concurrency: :auto,
      decentralized_counters: true
    ])

    # Initialize session index for faster lookups
    :ets.new(:session_user_index, [
      :named_table,
      :bag,
      :protected,
      read_concurrency: true
    ])

    # Initialize session activity index for cleanup
    :ets.new(:session_activity_index, [
      :named_table,
      :ordered_set,
      :protected,
      read_concurrency: true
    ])

    # Schedule cleanup task
    schedule_cleanup()

    {:ok, %{sessions: %{}, next_id: 1, stats: %{active: 0, total_created: 0}}}
  end

  @impl true
  def handle_call({:create_session, user_id, config}, _from, state) do
    session_id = generate_session_id(state.next_id)

    session = %Session{
      id: session_id,
      user_id: user_id,
      config: merge_default_config(config),
      state: :active,
      created_at: DateTime.utc_now(),
      last_activity: DateTime.utc_now(),
      tasks: [],
      metadata: %{}
    }

    # Store in optimized ETS tables
    :ets.insert(:sessions, {session_id, session})

    # Update indexes for faster lookups
    :ets.insert(:session_user_index, {user_id, session_id})
    :ets.insert(:session_activity_index, {session.last_activity, session_id})

    # Cache session for fast access
    QuintessenceElixir.CacheManager.put("session:#{session_id}", session,
      ttl: 3600, # 1 hour TTL
      tags: ["session", "user:#{user_id}"]
    )

    Logger.info("Created session #{session_id} for user #{user_id}")

    new_state = %{state |
      next_id: state.next_id + 1,
      stats: Map.update!(state.stats, :total_created, &(&1 + 1))
    }
    {:reply, {:ok, session}, new_state}
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    # Try cache first for better performance
    case QuintessenceElixir.CacheManager.get("session:#{session_id}") do
      nil ->
        # Cache miss, lookup in ETS
        case :ets.lookup(:sessions, session_id) do
          [{^session_id, session}] ->
            # Cache the result for future requests
            QuintessenceElixir.CacheManager.put("session:#{session_id}", session,
              ttl: 1800, # 30 minutes TTL
              tags: ["session", "user:#{session.user_id}"]
            )
            {:reply, {:ok, session}, state}
          [] ->
            {:reply, {:error, :session_not_found}, state}
        end
      cached_session ->
        {:reply, {:ok, cached_session}, state}
    end
  end

  @impl true
  def handle_call({:update_session_config, session_id, new_config}, _from, state) do
    case :ets.lookup(:sessions, session_id) do
      [{^session_id, session}] ->
        updated_session = %{session | config: Map.merge(session.config, new_config)}
        :ets.insert(:sessions, {session_id, updated_session})
        {:reply, {:ok, updated_session}, state}
      [] ->
        {:reply, {:error, :session_not_found}, state}
    end
  end

  @impl true
  def handle_call({:end_session, session_id}, _from, state) do
    case :ets.lookup(:sessions, session_id) do
      [{^session_id, session}] ->
        # Remove from all ETS tables
        :ets.delete(:sessions, session_id)
        :ets.match_delete(:session_user_index, {session.user_id, session_id})
        :ets.match_delete(:session_activity_index, {:_, session_id})

        # Invalidate cache
        QuintessenceElixir.CacheManager.delete("session:#{session_id}")
        QuintessenceElixir.CacheManager.invalidate_by_tags(["user:#{session.user_id}"])

        Logger.info("Ended session #{session_id}")
        {:reply, :ok, state}
      [] ->
        {:reply, {:error, :session_not_found}, state}
    end
  end

  @impl true
  def handle_call(:list_sessions, _from, state) do
    sessions = :ets.tab2list(:sessions)
    session_list = Enum.map(sessions, fn {_id, session} -> session end)
    {:reply, session_list, state}
  end

  @impl true
  def handle_cast({:touch_session, session_id}, state) do
    case :ets.lookup(:sessions, session_id) do
      [{^session_id, session}] ->
        updated_session = %{session | last_activity: DateTime.utc_now()}
        :ets.insert(:sessions, {session_id, updated_session})
      [] ->
        :ok  # Session not found, ignore
    end
    {:noreply, state}
  end

  @impl true
  def handle_cast(:cleanup_expired_sessions, state) do
    timeout_seconds = QuintessenceElixir.ConfigManager.get_config([:session, :timeout])
    cutoff_time = DateTime.add(DateTime.utc_now(), -timeout_seconds, :second)

    # Find expired sessions
    expired_sessions = :ets.select(:sessions, [
      {{:"$1", :"$2"}, [
        {:>, {:map_get, :last_activity, :"$2"}, {:const, cutoff_time}}
      ], [:"$1"]}
    ])

    # Remove expired sessions
    Enum.each(expired_sessions, fn session_id ->
      :ets.delete(:sessions, session_id)
      Logger.info("Cleaned up expired session #{session_id}")
    end)

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    cleanup_expired_sessions()
    {:noreply, state}
  end

  # Helper Functions

  defp generate_session_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "session_#{timestamp}_#{next_id}"
  end

  defp merge_default_config(user_config) do
    default_config = %{
      model: "gpt-4",
      temperature: 0.7,
      max_tokens: 2048,
      timeout: 300
    }

    Map.merge(default_config, user_config)
  end

  defp schedule_cleanup do
    cleanup_interval = QuintessenceElixir.ConfigManager.get_config([:session, :cleanup_interval])
    Process.send_after(self(), :cleanup_expired, cleanup_interval * 1000)
  end
end
