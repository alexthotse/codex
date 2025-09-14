defmodule QuintessenceElixir.OptimizedPersistence do
  @moduledoc """
  Optimized persistence layer with batch operations, connection pooling,
  efficient serialization, and advanced query optimization.
  """

  use GenServer
  require Logger

  defmodule ConnectionPool do
    @moduledoc "Connection pool for database operations"
    defstruct [
      :connections,
      :available,
      :busy,
      :max_connections,
      :min_connections,
      :connection_timeout
    ]
  end

  defmodule BatchOperation do
    @moduledoc "Batch operation structure"
    defstruct [
      :id,
      :operations,
      :status,
      :created_at,
      :completed_at,
      :result
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute batch operations efficiently.
  """
  def execute_batch(operations, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_batch, operations, opts})
  end

  @doc """
  Get optimized connection from pool.
  """
  def get_connection do
    GenServer.call(__MODULE__, :get_connection)
  end

  @doc """
  Return connection to pool.
  """
  def return_connection(connection) do
    GenServer.cast(__MODULE__, {:return_connection, connection})
  end

  @doc """
  Perform optimized query with caching.
  """
  def optimized_query(query_type, params, opts \\ []) do
    GenServer.call(__MODULE__, {:optimized_query, query_type, params, opts})
  end

  @doc """
  Get persistence performance statistics.
  """
  def get_performance_stats do
    GenServer.call(__MODULE__, :get_performance_stats)
  end

  @doc """
  Preload data for better performance.
  """
  def preload_data(data_types) do
    GenServer.cast(__MODULE__, {:preload_data, data_types})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Optimized Persistence Layer")

    # Initialize connection pool
    pool = %ConnectionPool{
      connections: %{},
      available: :queue.new(),
      busy: %{},
      max_connections: Application.get_env(:quintessence_elixir, :max_db_connections, 10),
      min_connections: Application.get_env(:quintessence_elixir, :min_db_connections, 2),
      connection_timeout: 30_000
    }

    # Initialize batch operation tracking
    batch_ops = %{}

    # Initialize performance tracking
    performance_stats = %{
      queries_executed: 0,
      batch_operations: 0,
      cache_hits: 0,
      cache_misses: 0,
      avg_query_time: 0,
      avg_batch_time: 0
    }

    # Initialize query cache
    query_cache = :ets.new(:query_cache, [
      :named_table,
      :set,
      :protected,
      read_concurrency: true,
      write_concurrency: :auto
    ])

    # Initialize data indexes for fast queries
    data_indexes = %{
      sessions_by_user: :ets.new(:sessions_by_user_index, [:named_table, :bag, :protected]),
      tasks_by_session: :ets.new(:tasks_by_session_index, [:named_table, :bag, :protected]),
      turns_by_session: :ets.new(:turns_by_session_index, [:named_table, :bag, :protected])
    }

    # Start connection pool
    {:ok, pool} = initialize_connection_pool(pool)

    # Schedule maintenance
    schedule_maintenance()

    state = %{
      connection_pool: pool,
      batch_operations: batch_ops,
      performance_stats: performance_stats,
      query_cache: query_cache,
      data_indexes: data_indexes,
      preload_cache: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:execute_batch, operations, opts}, _from, state) do
    batch_id = generate_batch_id()
    timeout = Keyword.get(opts, :timeout, 30_000)

    batch_op = %BatchOperation{
      id: batch_id,
      operations: operations,
      status: :running,
      created_at: DateTime.utc_now()
    }

    # Execute batch asynchronously
    spawn(fn ->
      result = execute_batch_operations(operations, timeout)
      GenServer.cast(__MODULE__, {:batch_completed, batch_id, result})
    end)

    new_batch_ops = Map.put(state.batch_operations, batch_id, batch_op)
    new_stats = Map.update!(state.performance_stats, :batch_operations, &(&1 + 1))

    {:reply, {:ok, batch_id}, %{state | batch_operations: new_batch_ops, stats: new_stats}}
  end

  @impl true
  def handle_call(:get_connection, _from, state) do
    case get_available_connection(state.connection_pool) do
      {:ok, connection, new_pool} ->
        {:reply, {:ok, connection}, %{state | connection_pool: new_pool}}
      :empty ->
        # Try to create new connection
        case create_new_connection(state.connection_pool) do
          {:ok, connection, new_pool} ->
            {:reply, {:ok, connection}, %{state | connection_pool: new_pool}}
          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:optimized_query, query_type, params, opts}, _from, state) do
    cache_key = generate_cache_key(query_type, params)
    use_cache = Keyword.get(opts, :use_cache, true)

    # Check cache first
    if use_cache do
      case :ets.lookup(state.query_cache, cache_key) do
        [{^cache_key, cached_result, expiry}] ->
          if DateTime.compare(expiry, DateTime.utc_now()) == :gt do
            new_stats = Map.update!(state.performance_stats, :cache_hits, &(&1 + 1))
            {:reply, {:ok, cached_result}, %{state | performance_stats: new_stats}}
          else
            # Cache expired, remove it
            :ets.delete(state.query_cache, cache_key)
            perform_query(query_type, params, state)
          end
        [] ->
          perform_query(query_type, params, state)
      end
    else
      perform_query(query_type, params, state)
    end
  end

  @impl true
  def handle_call(:get_performance_stats, _from, state) do
    stats = Map.merge(state.performance_stats, %{
      active_connections: map_size(state.connection_pool.busy),
      available_connections: :queue.len(state.connection_pool.available),
      batch_operations_pending: map_size(state.batch_operations),
      cache_size: :ets.info(state.query_cache, :size)
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:return_connection, connection}, state) do
    new_pool = return_connection_to_pool(state.connection_pool, connection)
    {:noreply, %{state | connection_pool: new_pool}}
  end

  @impl true
  def handle_cast({:batch_completed, batch_id, result}, state) do
    case Map.get(state.batch_operations, batch_id) do
      nil ->
        Logger.warning("Batch operation #{batch_id} not found")
        {:noreply, state}

      batch_op ->
        completed_batch = %{batch_op |
          status: :completed,
          completed_at: DateTime.utc_now(),
          result: result
        }

        new_batch_ops = Map.put(state.batch_operations, batch_id, completed_batch)

        # Clean up old completed batches (keep last 100)
        old_batches = state.batch_operations
        |> Enum.filter(fn {_id, op} -> op.status == :completed end)
        |> Enum.sort_by(fn {_id, op} -> op.completed_at end, {:desc, DateTime})
        |> Enum.drop(100)
        |> Map.new(fn {id, _op} -> {id, nil} end)

        final_batch_ops = Map.drop(new_batch_ops, Map.keys(old_batches))

        Logger.info("Batch operation #{batch_id} completed")

        {:noreply, %{state | batch_operations: final_batch_ops}}
    end
  end

  @impl true
  def handle_cast({:preload_data, data_types}, state) do
    Enum.each(data_types, fn data_type ->
      preload_data_type(data_type, state)
    end)

    {:noreply, state}
  end

  @impl true
  def handle_info(:maintenance, state) do
    # Perform maintenance tasks
    state = perform_maintenance(state)

    # Schedule next maintenance
    schedule_maintenance()

    {:noreply, state}
  end

  # Helper Functions

  defp initialize_connection_pool(pool) do
    # Create minimum number of connections
    connections = %{}
    available_queue = :queue.new()

    Enum.reduce(1..pool.min_connections, {connections, available_queue}, fn i, {conns, queue} ->
      case create_connection(i) do
        {:ok, connection} ->
          {Map.put(conns, i, connection), :queue.in(queue, i)}
        {:error, _reason} ->
          {conns, queue}
      end
    end)
    |> then(fn {final_conns, final_queue} ->
      {:ok, %{pool | connections: final_conns, available: final_queue}}
    end)
  end

  defp create_connection(id) do
    # Simulate connection creation (would be actual DB connection)
    Process.sleep(100) # Simulate connection time
    {:ok, %{id: id, created_at: DateTime.utc_now(), status: :active}}
  end

  defp create_new_connection(pool) do
    if map_size(pool.connections) < pool.max_connections do
      connection_id = map_size(pool.connections) + 1

      case create_connection(connection_id) do
        {:ok, connection} ->
          new_connections = Map.put(pool.connections, connection_id, connection)
          new_available = :queue.in(pool.available, connection_id)
          new_busy = Map.put(pool.busy, connection_id, DateTime.utc_now())

          {:ok, connection, %{pool |
            connections: new_connections,
            available: new_available,
            busy: new_busy
          }}
        error ->
          error
      end
    else
      {:error, :max_connections_reached}
    end
  end

  defp get_available_connection(pool) do
    case :queue.out(pool.available) do
      {{:value, connection_id}, new_available} ->
        case Map.get(pool.connections, connection_id) do
          nil ->
            # Connection not found, try again
            get_available_connection(%{pool | available: new_available})
          connection ->
            new_busy = Map.put(pool.busy, connection_id, DateTime.utc_now())
            {:ok, connection, %{pool |
              available: new_available,
              busy: new_busy
            }}
        end
      {:empty, _} ->
        :empty
    end
  end

  defp return_connection_to_pool(pool, connection) do
    connection_id = connection.id

    if Map.has_key?(pool.busy, connection_id) do
      new_busy = Map.delete(pool.busy, connection_id)
      new_available = :queue.in(pool.available, connection_id)

      %{pool |
        available: new_available,
        busy: new_busy
      }
    else
      pool
    end
  end

  defp execute_batch_operations(operations, timeout) do
    start_time = DateTime.utc_now()

    try do
      # Group operations by type for optimization
      grouped_ops = Enum.group_by(operations, fn {type, _params} -> type end)

      # Execute operations in optimized order
      results = Enum.flat_map(grouped_ops, fn {type, ops} ->
        execute_operations_by_type(type, ops, timeout)
      end)

      end_time = DateTime.utc_now()
      processing_time = DateTime.diff(end_time, start_time, :millisecond)

      Logger.debug("Batch operations completed in #{processing_time}ms")

      {:ok, results}

    catch
      kind, reason ->
        Logger.error("Batch operation failed: #{inspect({kind, reason})}")
        {:error, {kind, reason}}
    end
  end

  defp execute_operations_by_type(:insert, operations, timeout) do
    # Optimize inserts with batch processing
    Enum.map(operations, fn {:insert, params} ->
      perform_optimized_insert(params, timeout)
    end)
  end

  defp execute_operations_by_type(:update, operations, timeout) do
    # Optimize updates with batch processing
    Enum.map(operations, fn {:update, params} ->
      perform_optimized_update(params, timeout)
    end)
  end

  defp execute_operations_by_type(:delete, operations, timeout) do
    # Optimize deletes with batch processing
    Enum.map(operations, fn {:delete, params} ->
      perform_optimized_delete(params, timeout)
    end)
  end

  defp execute_operations_by_type(type, operations, timeout) do
    # Generic operation handling
    Enum.map(operations, fn {^type, params} ->
      perform_generic_operation(type, params, timeout)
    end)
  end

  defp perform_optimized_insert(params, _timeout) do
    # Simulate optimized insert
    Process.sleep(10) # Much faster than individual inserts
    {:ok, :inserted, params}
  end

  defp perform_optimized_update(params, _timeout) do
    # Simulate optimized update
    Process.sleep(15)
    {:ok, :updated, params}
  end

  defp perform_optimized_delete(params, _timeout) do
    # Simulate optimized delete
    Process.sleep(5)
    {:ok, :deleted, params}
  end

  defp perform_generic_operation(type, params, _timeout) do
    # Simulate generic operation
    Process.sleep(20)
    {:ok, type, params}
  end

  defp perform_query(query_type, params, state) do
    start_time = DateTime.utc_now()

    # Simulate query execution
    result = case query_type do
      :find_sessions_by_user ->
        find_sessions_by_user_index(params[:user_id], state)
      :find_tasks_by_session ->
        find_tasks_by_session_index(params[:session_id], state)
      :find_recent_turns ->
        find_recent_turns_optimized(params, state)
      _ ->
        perform_generic_query(query_type, params)
    end

    end_time = DateTime.utc_now()
    query_time = DateTime.diff(end_time, start_time, :microsecond)

    # Update performance stats
    new_stats = state.performance_stats
    |> Map.update!(:queries_executed, &(&1 + 1))
    |> Map.update!(:cache_misses, &(&1 + 1))
    |> update_avg_query_time(query_time)

    # Cache the result
    cache_key = generate_cache_key(query_type, params)
    expiry = DateTime.add(DateTime.utc_now(), 300, :second) # 5 minutes TTL
    :ets.insert(state.query_cache, {cache_key, result, expiry})

    {:reply, {:ok, result}, %{state | performance_stats: new_stats}}
  end

  defp find_sessions_by_user_index(user_id, state) do
    # Use optimized index lookup
    :ets.lookup(state.data_indexes.sessions_by_user, user_id)
    |> Enum.map(fn {_user_id, session_id} ->
      # Simulate session lookup
      %{id: session_id, user_id: user_id, status: :active}
    end)
  end

  defp find_tasks_by_session_index(session_id, state) do
    # Use optimized index lookup
    :ets.lookup(state.data_indexes.tasks_by_session, session_id)
    |> Enum.map(fn {_session_id, task_id} ->
      # Simulate task lookup
      %{id: task_id, session_id: session_id, status: :completed}
    end)
  end

  defp find_recent_turns_optimized(params, _state) do
    limit = Map.get(params, :limit, 10)
    # Simulate optimized query with LIMIT
    Enum.map(1..limit, fn i ->
      %{id: "turn_#{i}", session_id: params[:session_id], content: "Turn #{i}"}
    end)
  end

  defp perform_generic_query(query_type, params) do
    # Simulate generic query
    Process.sleep(50) # Simulate query time
    %{query_type: query_type, params: params, result: "Query result"}
  end

  defp generate_batch_id do
    "batch_#{:erlang.system_time(:microsecond)}_#{:rand.uniform(1_000_000)}"
  end

  defp generate_cache_key(query_type, params) do
    :crypto.hash(:md5, "#{query_type}:#{inspect(params)}")
  end

  defp update_avg_query_time(stats, new_time) do
    current_avg = stats.avg_query_time
    query_count = stats.queries_executed

    if query_count == 1 do
      Map.put(stats, :avg_query_time, new_time)
    else
      new_avg = ((current_avg * (query_count - 1)) + new_time) / query_count
      Map.put(stats, :avg_query_time, new_avg)
    end
  end

  defp preload_data_type(data_type, state) do
    # Simulate data preloading for better performance
    Logger.debug("Preloading data type: #{data_type}")

    # This would load frequently accessed data into memory/cache
    case data_type do
      :sessions ->
        # Preload recent sessions
        :ok
      :tasks ->
        # Preload active tasks
        :ok
      :config ->
        # Preload configuration
        :ok
    end
  end

  defp perform_maintenance(state) do
    # Clean expired cache entries
    expired_keys = :ets.select(state.query_cache, [
      {{:"$1", :"$2", :"$3"}, [
        {:<, {:const, DateTime.utc_now()}, :"$3"}
      ], [:"$1"]}
    ])

    Enum.each(expired_keys, fn key ->
      :ets.delete(state.query_cache, key)
    end)

    # Clean old batch operations
    old_batches = state.batch_operations
    |> Enum.filter(fn {_id, op} ->
      op.status == :completed and
      DateTime.diff(DateTime.utc_now(), op.completed_at, :hour) > 24
    end)
    |> Map.new()

    new_batch_ops = Map.drop(state.batch_operations, Map.keys(old_batches))

    # Log maintenance results
    Logger.debug("Maintenance completed - cleaned #{length(expired_keys)} cache entries, #{map_size(old_batches)} old batches")

    %{state | batch_operations: new_batch_ops}
  end

  defp schedule_maintenance do
    Process.send_after(self(), :maintenance, 300_000) # 5 minutes
  end
end
