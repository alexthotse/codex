defmodule QuintessenceElixir.CacheManager do
  @moduledoc """
  Optimized caching manager with intelligent cache invalidation,
  memory-efficient storage, and TTL management for high-performance operations.
  """

  use GenServer
  require Logger

  defmodule CacheEntry do
    @moduledoc "Cache entry with TTL and metadata"
    defstruct [
      :key,
      :value,
      :inserted_at,
      :expires_at,
      :access_count,
      :last_accessed,
      :size_bytes,
      :tags
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a value in cache with optional TTL and tags.
  """
  def put(key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, :infinity)
    tags = Keyword.get(opts, :tags, [])

    GenServer.cast(__MODULE__, {:put, key, value, ttl, tags})
  end

  @doc """
  Retrieves a value from cache.
  """
  def get(key) do
    case GenServer.call(__MODULE__, {:get, key}) do
      {:ok, value} -> value
      :not_found -> nil
    end
  end

  @doc """
  Retrieves a value from cache with metadata.
  """
  def get_with_metadata(key) do
    GenServer.call(__MODULE__, {:get_with_metadata, key})
  end

  @doc """
  Deletes a value from cache.
  """
  def delete(key) do
    GenServer.cast(__MODULE__, {:delete, key})
  end

  @doc """
  Clears all cache entries.
  """
  def clear do
    GenServer.cast(__MODULE__, :clear)
  end

  @doc """
  Invalidates cache entries by tags.
  """
  def invalidate_by_tags(tags) do
    GenServer.cast(__MODULE__, {:invalidate_by_tags, tags})
  end

  @doc """
  Gets cache statistics.
  """
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Performs cache maintenance (cleanup expired entries).
  """
  def maintenance do
    GenServer.cast(__MODULE__, :maintenance)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Cache Manager")

    # Create optimized ETS tables
    cache_table = :ets.new(:codex_cache, [
      :named_table,
      :set,
      :protected,
      read_concurrency: true,
      write_concurrency: :auto
    ])

    metadata_table = :ets.new(:codex_cache_metadata, [
      :named_table,
      :ordered_set,
      :protected,
      read_concurrency: true
    ])

    tags_table = :ets.new(:codex_cache_tags, [
      :named_table,
      :bag,
      :protected,
      read_concurrency: true
    ])

    # Schedule maintenance
    schedule_maintenance()

    {:ok, %{
      cache_table: cache_table,
      metadata_table: metadata_table,
      tags_table: tags_table,
      stats: %{hits: 0, misses: 0, evictions: 0, inserts: 0}
    }}
  end

  @impl true
  def handle_call({:get, key}, _from, state) do
    case :ets.lookup(state.cache_table, key) do
      [{^key, entry}] ->
        if expired?(entry) do
          # Remove expired entry
          delete_entry(key, state)
          {:reply, :not_found, update_stats(state, :misses)}
        else
          # Update access metadata
          updated_entry = %{entry | access_count: entry.access_count + 1, last_accessed: DateTime.utc_now()}
          :ets.insert(state.cache_table, {key, updated_entry})
          :ets.insert(state.metadata_table, {{entry.last_accessed, key}, key})

          {:reply, {:ok, entry.value}, update_stats(state, :hits)}
        end
      [] ->
        {:reply, :not_found, update_stats(state, :misses)}
    end
  end

  @impl true
  def handle_call({:get_with_metadata, key}, _from, state) do
    case :ets.lookup(state.cache_table, key) do
      [{^key, entry}] ->
        if expired?(entry) do
          delete_entry(key, state)
          {:reply, :not_found, state}
        else
          {:reply, {:ok, entry}, state}
        end
      [] ->
        {:reply, :not_found, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    total_entries = :ets.info(state.cache_table, :size)
    memory_usage = calculate_memory_usage(state)

    stats = Map.merge(state.stats, %{
      total_entries: total_entries,
      memory_usage: memory_usage,
      hit_rate: calculate_hit_rate(state.stats)
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:put, key, value, ttl, tags}, state) do
    now = DateTime.utc_now()
    expires_at = if ttl == :infinity, do: nil, else: DateTime.add(now, ttl, :second)

    size_bytes = calculate_size(value)

    entry = %CacheEntry{
      key: key,
      value: value,
      inserted_at: now,
      expires_at: expires_at,
      access_count: 0,
      last_accessed: now,
      size_bytes: size_bytes,
      tags: tags
    }

    # Check memory limits before insertion
    state = enforce_memory_limits(state, size_bytes)

    # Store in cache
    :ets.insert(state.cache_table, {key, entry})

    # Store metadata for LRU
    :ets.insert(state.metadata_table, {{now, key}, key})

    # Store tags for invalidation
    Enum.each(tags, fn tag ->
      :ets.insert(state.tags_table, {tag, key})
    end)

    Logger.debug("Cached key #{key} with TTL #{ttl}s")

    {:noreply, update_stats(state, :inserts)}
  end

  @impl true
  def handle_cast({:delete, key}, state) do
    delete_entry(key, state)
    {:noreply, state}
  end

  @impl true
  def handle_cast(:clear, state) do
    :ets.delete_all_objects(state.cache_table)
    :ets.delete_all_objects(state.metadata_table)
    :ets.delete_all_objects(state.tags_table)

    Logger.info("Cache cleared")
    {:noreply, %{state | stats: %{hits: 0, misses: 0, evictions: 0, inserts: 0}}}
  end

  @impl true
  def handle_cast({:invalidate_by_tags, tags}, state) do
    keys_to_delete = Enum.flat_map(tags, fn tag ->
      :ets.lookup(state.tags_table, tag)
      |> Enum.map(fn {_tag, key} -> key end)
    end)
    |> Enum.uniq()

    Enum.each(keys_to_delete, fn key ->
      delete_entry(key, state)
    end)

    Logger.info("Invalidated #{length(keys_to_delete)} cache entries by tags: #{inspect(tags)}")
    {:noreply, state}
  end

  @impl true
  def handle_cast(:maintenance, state) do
    # Clean up expired entries
    expired_count = cleanup_expired_entries(state)

    # LRU eviction if needed
    state = perform_lru_eviction(state)

    # Schedule next maintenance
    schedule_maintenance()

    Logger.debug("Cache maintenance completed - cleaned up #{expired_count} expired entries")
    {:noreply, state}
  end

  @impl true
  def handle_info(:maintenance, state) do
    maintenance()
    {:noreply, state}
  end

  # Helper Functions

  defp expired?(%CacheEntry{expires_at: nil}), do: false
  defp expired?(%CacheEntry{expires_at: expires_at}), do: DateTime.compare(expires_at, DateTime.utc_now()) == :lt

  defp delete_entry(key, state) do
    case :ets.lookup(state.cache_table, key) do
      [{^key, entry}] ->
        # Remove from all tables
        :ets.delete(state.cache_table, key)
        :ets.match_delete(state.metadata_table, {{:_, key}, :_})

        # Remove from tag index
        Enum.each(entry.tags, fn tag ->
          :ets.match_delete(state.tags_table, {tag, key})
        end)
      [] ->
        :ok
    end
  end

  defp cleanup_expired_entries(state) do
    expired_keys = :ets.select(state.cache_table, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :expires_at, :"$2"}, {:const, nil}}
      ], [:"$1"]}
    ])

    Enum.each(expired_keys, fn key ->
      delete_entry(key, state)
    end)

    length(expired_keys)
  end

  defp perform_lru_eviction(state) do
    max_memory = Application.get_env(:quintessence_elixir, :cache_max_memory, 100_000_000) # 100MB default
    current_memory = calculate_memory_usage(state)

    if current_memory > max_memory do
      # Remove oldest 10% of entries
      total_entries = :ets.info(state.cache_table, :size)
      to_remove = max(1, div(total_entries, 10))

      oldest_entries = :ets.select(state.metadata_table, [
        {{:"$1", :"$2"}, [], [{{:"$1", :"$2"}}]}
      ], to_remove)

      Enum.each(oldest_entries, fn {{_timestamp, key}, _} ->
        delete_entry(key, state)
      end)

      Logger.debug("Performed LRU eviction - removed #{to_remove} entries")
    end

    state
  end

  defp enforce_memory_limits(state, new_entry_size) do
    max_memory = Application.get_env(:quintessence_elixir, :cache_max_memory, 100_000_000)
    current_memory = calculate_memory_usage(state)

    if current_memory + new_entry_size > max_memory do
      # Need to free up space
      perform_lru_eviction(state)
    else
      state
    end
  end

  defp calculate_memory_usage(state) do
    :ets.info(state.cache_table, :memory) * :erlang.system_info(:wordsize)
  end

  defp calculate_size(value) do
    # Rough estimation of memory usage
    case value do
      binary when is_binary(binary) -> byte_size(binary)
      list when is_list(list) -> length(list) * 8
      map when is_map(map) -> map_size(map) * 16
      _ -> 64 # Default size estimate
    end
  end

  defp calculate_hit_rate(stats) do
    total = stats.hits + stats.misses
    if total > 0, do: stats.hits / total, else: 0.0
  end

  defp update_stats(state, stat_key) do
    %{state | stats: Map.update!(state.stats, stat_key, &(&1 + 1))}
  end

  defp schedule_maintenance do
    interval = Application.get_env(:quintessence_elixir, :cache_maintenance_interval, 300_000) # 5 minutes default
    Process.send_after(self(), :maintenance, interval)
  end
end
