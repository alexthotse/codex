defmodule QuintessenceElixir.PersistenceManager do
  @moduledoc """
  Persistence Manager GenServer for disk-based state persistence and recovery.
  Handles saving and loading of sessions, tasks, turns, and configuration.
  """

  use GenServer
  require Logger

  @data_dir "data"
  @backup_dir "backups"

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Save current state to disk.
  """
  def save_state do
    GenServer.call(__MODULE__, :save_state)
  end

  @doc """
  Load state from disk.
  """
  def load_state do
    GenServer.call(__MODULE__, :load_state)
  end

  @doc """
  Create backup of current state.
  """
  def create_backup do
    GenServer.call(__MODULE__, :create_backup)
  end

  @doc """
  Restore from backup.
  """
  def restore_from_backup(backup_id) do
    GenServer.call(__MODULE__, {:restore_from_backup, backup_id})
  end

  @doc """
  List available backups.
  """
  def list_backups do
    GenServer.call(__MODULE__, :list_backups)
  end

  @doc """
  Get persistence statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Persistence Manager")

    # Ensure data directories exist
    create_data_directories()

    # Schedule periodic saves
    save_interval = QuintessenceElixir.ConfigManager.get_config([:persistence, :save_interval])
    if save_interval do
      Process.send_after(self(), :periodic_save, save_interval * 1000)
    end

    {:ok, %{
      last_save: nil,
      save_count: 0,
      load_count: 0,
      backup_count: 0,
      errors: []
    }}
  end

  @impl true
  def handle_call(:save_state, _from, state) do
    case perform_save() do
      {:ok, timestamp} ->
        Logger.info("State saved successfully at #{timestamp}")
        new_state = %{state | last_save: timestamp, save_count: state.save_count + 1}
        {:reply, {:ok, timestamp}, new_state}

      {:error, reason} ->
        Logger.error("Failed to save state: #{inspect(reason)}")
        new_errors = [reason | state.errors] |> Enum.take(10)  # Keep last 10 errors
        new_state = %{state | errors: new_errors}
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:load_state, _from, state) do
    case perform_load() do
      {:ok, data} ->
        Logger.info("State loaded successfully")
        new_state = %{state | load_count: state.load_count + 1}
        {:reply, {:ok, data}, new_state}

      {:error, reason} ->
        Logger.error("Failed to load state: #{inspect(reason)}")
        new_errors = [reason | state.errors] |> Enum.take(10)
        new_state = %{state | errors: new_errors}
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:create_backup, _from, state) do
    case perform_backup() do
      {:ok, backup_id} ->
        Logger.info("Backup created: #{backup_id}")
        new_state = %{state | backup_count: state.backup_count + 1}
        {:reply, {:ok, backup_id}, new_state}

      {:error, reason} ->
        Logger.error("Failed to create backup: #{inspect(reason)}")
        new_errors = [reason | state.errors] |> Enum.take(10)
        new_state = %{state | errors: new_errors}
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:restore_from_backup, backup_id}, _from, state) do
    case perform_restore(backup_id) do
      {:ok, data} ->
        Logger.info("Restored from backup: #{backup_id}")
        {:reply, {:ok, data}, state}

      {:error, reason} ->
        Logger.error("Failed to restore from backup #{backup_id}: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:list_backups, _from, state) do
    backups = list_available_backups()
    {:reply, backups, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      last_save: state.last_save,
      save_count: state.save_count,
      load_count: state.load_count,
      backup_count: state.backup_count,
      error_count: length(state.errors),
      data_directory: Path.absname(@data_dir),
      backup_directory: Path.absname(@backup_dir)
    }
    {:reply, stats, state}
  end

  @impl true
  def handle_info(:periodic_save, state) do
    # Perform periodic save
    case perform_save() do
      {:ok, _timestamp} ->
        Logger.debug("Periodic save completed")
      {:error, reason} ->
        Logger.warning("Periodic save failed: #{inspect(reason)}")
    end

    # Schedule next save
    save_interval = QuintessenceElixir.ConfigManager.get_config([:persistence, :save_interval])
    if save_interval do
      Process.send_after(self(), :periodic_save, save_interval * 1000)
    end

    {:noreply, state}
  end

  # Helper Functions

  defp create_data_directories do
    File.mkdir_p!(@data_dir)
    File.mkdir_p!(@backup_dir)
  end

  defp perform_save do
    timestamp = DateTime.utc_now()
    timestamp_str = DateTime.to_iso8601(timestamp)

    try do
      # Collect state from all managers
      state_data = %{
        timestamp: timestamp_str,
        sessions: collect_sessions(),
        tasks: collect_tasks(),
        turns: collect_turns(),
        connections: collect_connections(),
        config: QuintessenceElixir.ConfigManager.get_all_config()
      }

      # Save to file
      filename = "state_#{timestamp_str}.json"
      filepath = Path.join(@data_dir, filename)

      json_data = Jason.encode!(state_data, pretty: true)
      File.write!(filepath, json_data)

      # Update latest state file
      latest_filepath = Path.join(@data_dir, "latest_state.json")
      File.write!(latest_filepath, json_data)

      {:ok, timestamp_str}

    catch
      kind, reason ->
        {:error, {kind, reason, __STACKTRACE__}}
    end
  end

  defp perform_load do
    latest_filepath = Path.join(@data_dir, "latest_state.json")

    if File.exists?(latest_filepath) do
      try do
        json_data = File.read!(latest_filepath)
        state_data = Jason.decode!(json_data, keys: :atoms)

        # Restore state to managers
        restore_sessions(state_data[:sessions] || [])
        restore_tasks(state_data[:tasks] || [])
        restore_turns(state_data[:turns] || [])
        restore_connections(state_data[:connections] || [])

        {:ok, state_data}

      catch
        kind, reason ->
          {:error, {kind, reason, __STACKTRACE__}}
      end
    else
      {:error, :no_state_file}
    end
  end

  defp perform_backup do
    timestamp = DateTime.utc_now()
    backup_id = "backup_#{DateTime.to_iso8601(timestamp)}"

    try do
      # Create backup directory
      backup_dir = Path.join(@backup_dir, backup_id)
      File.mkdir_p!(backup_dir)

      # Copy current state files
      latest_state = Path.join(@data_dir, "latest_state.json")
      if File.exists?(latest_state) do
        File.cp!(latest_state, Path.join(backup_dir, "state.json"))
      end

      # Copy all state files
      File.ls!(@data_dir)
      |> Enum.filter(&String.starts_with?(&1, "state_"))
      |> Enum.each(fn filename ->
        src = Path.join(@data_dir, filename)
        dst = Path.join(backup_dir, filename)
        File.cp!(src, dst)
      end)

      # Create backup metadata
      metadata = %{
        id: backup_id,
        created_at: DateTime.to_iso8601(timestamp),
        description: "Automatic backup"
      }

      metadata_file = Path.join(backup_dir, "metadata.json")
      File.write!(metadata_file, Jason.encode!(metadata, pretty: true))

      {:ok, backup_id}

    catch
      kind, reason ->
        {:error, {kind, reason, __STACKTRACE__}}
    end
  end

  defp perform_restore(backup_id) do
    backup_dir = Path.join(@backup_dir, backup_id)
    state_file = Path.join(backup_dir, "state.json")

    if File.exists?(state_file) do
      try do
        json_data = File.read!(state_file)
        state_data = Jason.decode!(json_data, keys: :atoms)

        # Restore state
        restore_sessions(state_data[:sessions] || [])
        restore_tasks(state_data[:tasks] || [])
        restore_turns(state_data[:turns] || [])
        restore_connections(state_data[:connections] || [])

        {:ok, state_data}

      catch
        kind, reason ->
          {:error, {kind, reason, __STACKTRACE__}}
      end
    else
      {:error, :backup_not_found}
    end
  end

  defp list_available_backups do
    case File.ls(@backup_dir) do
      {:ok, entries} ->
        entries
        |> Enum.filter(&File.dir?(Path.join(@backup_dir, &1)))
        |> Enum.map(fn backup_id ->
          metadata_file = Path.join([@backup_dir, backup_id, "metadata.json"])
          if File.exists?(metadata_file) do
            try do
              metadata = File.read!(metadata_file) |> Jason.decode!(keys: :atoms)
              metadata
            catch
              _ -> %{id: backup_id, created_at: "unknown", description: "Backup"}
            end
          else
            %{id: backup_id, created_at: "unknown", description: "Backup"}
          end
        end)
        |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

      {:error, _} ->
        []
    end
  end

  # State Collection Functions

  defp collect_sessions do
    # Export sessions from ETS table
    :ets.tab2list(:sessions)
    |> Enum.map(fn {_id, session} -> session end)
  end

  defp collect_tasks do
    # Export tasks from ETS table
    :ets.tab2list(:tasks)
    |> Enum.map(fn {_id, task} -> task end)
  end

  defp collect_turns do
    # Export turns from ETS table
    :ets.tab2list(:turns)
    |> Enum.map(fn {_id, turn} -> turn end)
  end

  defp collect_connections do
    # Export connections from ETS table
    :ets.tab2list(:connections)
    |> Enum.map(fn {_id, connection} -> connection end)
  end

  # State Restoration Functions

  defp restore_sessions(sessions) do
    Enum.each(sessions, fn session ->
      :ets.insert(:sessions, {session.id, session})
    end)
  end

  defp restore_tasks(tasks) do
    Enum.each(tasks, fn task ->
      :ets.insert(:tasks, {task.id, task})
    end)
  end

  defp restore_turns(turns) do
    Enum.each(turns, fn turn ->
      :ets.insert(:turns, {turn.id, turn})
    end)
  end

  defp restore_connections(connections) do
    Enum.each(connections, fn connection ->
      :ets.insert(:connections, {connection.id, connection})
    end)
  end
end
