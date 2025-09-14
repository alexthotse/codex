defmodule QuintessenceElixir.NetworkOptimizer do
  @moduledoc """
  Network optimization system with connection pooling, efficient serialization,
  streaming response handling, and WebSocket/SSE optimization.
  """

  use GenServer
  require Logger

  defmodule ConnectionPool do
    @moduledoc "Optimized connection pool for network operations"
    defstruct [
      :pool_name,
      :connections,
      :available,
      :busy,
      :max_connections,
      :min_connections,
      :connection_timeout,
      :idle_timeout,
      :last_activity
    ]
  end

  defmodule MessageSerializer do
    @moduledoc "Efficient message serialization/deserialization"
    defstruct [
      :format,
      :compression,
      :buffer_size,
      :encoding
    ]
  end

  defmodule StreamManager do
    @moduledoc "Streaming response manager"
    defstruct [
      :stream_id,
      :connection_id,
      :buffer,
      :chunk_size,
      :total_size,
      :sent_bytes,
      :status,
      :compression_enabled
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get optimized connection from pool.
  """
  def get_connection(pool_name \\ :default) do
    GenServer.call(__MODULE__, {:get_connection, pool_name})
  end

  @doc """
  Return connection to pool.
  """
  def return_connection(connection, pool_name \\ :default) do
    GenServer.cast(__MODULE__, {:return_connection, connection, pool_name})
  end

  @doc """
  Send optimized message.
  """
  def send_message(connection_id, message, opts \\ []) do
    GenServer.call(__MODULE__, {:send_message, connection_id, message, opts})
  end

  @doc """
  Start streaming response.
  """
  def start_stream(connection_id, total_size, opts \\ []) do
    GenServer.call(__MODULE__, {:start_stream, connection_id, total_size, opts})
  end

  @doc """
  Send streaming chunk.
  """
  def send_stream_chunk(stream_id, chunk) do
    GenServer.cast(__MODULE__, {:send_stream_chunk, stream_id, chunk})
  end

  @doc """
  End streaming response.
  """
  def end_stream(stream_id) do
    GenServer.cast(__MODULE__, {:end_stream, stream_id})
  end

  @doc """
  Get network performance statistics.
  """
  def get_network_stats do
    GenServer.call(__MODULE__, :get_network_stats)
  end

  @doc """
  Optimize WebSocket connection.
  """
  def optimize_websocket(connection_id, opts \\ []) do
    GenServer.cast(__MODULE__, {:optimize_websocket, connection_id, opts})
  end

  @doc """
  Optimize SSE connection.
  """
  def optimize_sse(connection_id, opts \\ []) do
    GenServer.cast(__MODULE__, {:optimize_sse, connection_id, opts})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Network Optimizer")

    # Initialize connection pools
    pools = %{
      default: create_connection_pool(:default),
      websocket: create_connection_pool(:websocket),
      api: create_connection_pool(:api),
      streaming: create_connection_pool(:streaming)
    }

    # Initialize message serializer
    serializer = %MessageSerializer{
      format: :json,
      compression: :gzip,
      buffer_size: 64_000, # 64KB
      encoding: :utf8
    }

    # Initialize stream manager
    streams = %{}

    # Initialize performance tracking
    network_stats = %{
      total_connections: 0,
      active_connections: 0,
      messages_sent: 0,
      messages_received: 0,
      bytes_sent: 0,
      bytes_received: 0,
      avg_response_time: 0,
      compression_ratio: 0,
      stream_count: 0
    }

    # Initialize message buffer pool
    buffer_pool = :ets.new(:message_buffers, [
      :named_table,
      :set,
      :protected,
      read_concurrency: true
    ])

    # Schedule maintenance
    schedule_maintenance()

    state = %{
      connection_pools: pools,
      message_serializer: serializer,
      stream_manager: streams,
      network_stats: network_stats,
      buffer_pool: buffer_pool,
      response_times: []
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:get_connection, pool_name}, _from, state) do
    pool = Map.get(state.connection_pools, pool_name, state.connection_pools.default)

    case get_available_connection(pool) do
      {:ok, connection, new_pool} ->
        new_pools = Map.put(state.connection_pools, pool_name, new_pool)
        new_stats = Map.update!(state.network_stats, :active_connections, &(&1 + 1))
        {:reply, {:ok, connection}, %{state | connection_pools: new_pools, network_stats: new_stats}}

      :empty ->
        # Try to create new connection
        case create_new_connection(pool) do
          {:ok, connection, new_pool} ->
            new_pools = Map.put(state.connection_pools, pool_name, new_pool)
            new_stats = Map.update!(state.network_stats, :active_connections, &(&1 + 1))
            {:reply, {:ok, connection}, %{state | connection_pools: new_pools, network_stats: new_stats}}
          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:send_message, connection_id, message, opts}, _from, state) do
    start_time = DateTime.utc_now()

    # Serialize message efficiently
    serialized = serialize_message(message, state.message_serializer, opts)

    # Send message (simulated)
    result = send_optimized_message(connection_id, serialized, opts)

    end_time = DateTime.utc_now()
    response_time = DateTime.diff(end_time, start_time, :microsecond)

    # Update statistics
    new_stats = state.network_stats
    |> Map.update!(:messages_sent, &(&1 + 1))
    |> Map.update!(:bytes_sent, &(&1 + byte_size(serialized)))
    |> update_avg_response_time(response_time, state.response_times)

    new_response_times = [response_time | state.response_times] |> Enum.take(100)

    {:reply, result, %{state | network_stats: new_stats, response_times: new_response_times}}
  end

  @impl true
  def handle_call({:start_stream, connection_id, total_size, opts}, _from, state) do
    stream_id = generate_stream_id()

    compression = Keyword.get(opts, :compression, true)
    chunk_size = Keyword.get(opts, :chunk_size, 8192) # 8KB

    stream = %StreamManager{
      stream_id: stream_id,
      connection_id: connection_id,
      buffer: <<>>,
      chunk_size: chunk_size,
      total_size: total_size,
      sent_bytes: 0,
      status: :active,
      compression_enabled: compression
    }

    new_streams = Map.put(state.stream_manager, stream_id, stream)
    new_stats = Map.update!(state.network_stats, :stream_count, &(&1 + 1))

    Logger.debug("Started stream #{stream_id} for connection #{connection_id}")

    {:reply, {:ok, stream_id}, %{state | stream_manager: new_streams, network_stats: new_stats}}
  end

  @impl true
  def handle_call(:get_network_stats, _from, state) do
    stats = Map.merge(state.network_stats, %{
      active_streams: map_size(state.stream_manager),
      pool_stats: get_pool_stats(state.connection_pools),
      buffer_pool_size: :ets.info(state.buffer_pool, :size)
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:return_connection, connection, pool_name}, state) do
    pool = Map.get(state.connection_pools, pool_name, state.connection_pools.default)
    new_pool = return_connection_to_pool(pool, connection)
    new_pools = Map.put(state.connection_pools, pool_name, new_pool)
    new_stats = Map.update!(state.network_stats, :active_connections, &max(0, &1 - 1))

    {:noreply, %{state | connection_pools: new_pools, network_stats: new_stats}}
  end

  @impl true
  def handle_cast({:send_stream_chunk, stream_id, chunk}, state) do
    case Map.get(state.stream_manager, stream_id) do
      nil ->
        Logger.warning("Stream #{stream_id} not found")
        {:noreply, state}

      stream ->
        # Process chunk
        {new_stream, sent_data} = process_stream_chunk(stream, chunk)

        # Send chunk (simulated)
        send_stream_data(new_stream.connection_id, sent_data)

        # Update statistics
        new_stats = Map.update!(state.network_stats, :bytes_sent, &(&1 + byte_size(sent_data)))

        # Check if stream is complete
        new_streams = if new_stream.sent_bytes >= new_stream.total_size do
          Logger.debug("Stream #{stream_id} completed")
          Map.delete(state.stream_manager, stream_id)
        else
          Map.put(state.stream_manager, stream_id, new_stream)
        end

        {:noreply, %{state | stream_manager: new_streams, network_stats: new_stats}}
    end
  end

  @impl true
  def handle_cast({:end_stream, stream_id}, state) do
    case Map.get(state.stream_manager, stream_id) do
      nil ->
        Logger.warning("Stream #{stream_id} not found for ending")
        {:noreply, state}

      stream ->
        # Send any remaining data
        if stream.buffer != <<>> do
          send_stream_data(stream.connection_id, stream.buffer)
        end

        # Send end marker
        send_stream_end(stream.connection_id)

        # Remove stream
        new_streams = Map.delete(state.stream_manager, stream_id)

        Logger.debug("Ended stream #{stream_id}")

        {:noreply, %{state | stream_manager: new_streams}}
    end
  end

  @impl true
  def handle_cast({:optimize_websocket, connection_id, opts}, state) do
    # Apply WebSocket optimizations
    heartbeat_interval = Keyword.get(opts, :heartbeat_interval, 30_000)
    compression = Keyword.get(opts, :compression, true)
    max_frame_size = Keyword.get(opts, :max_frame_size, 65_536)

    # Configure WebSocket connection (simulated)
    Logger.info("Optimizing WebSocket connection #{connection_id} - compression: #{compression}, max_frame: #{max_frame_size}")

    # Schedule heartbeat
    schedule_websocket_heartbeat(connection_id, heartbeat_interval)

    {:noreply, state}
  end

  @impl true
  def handle_cast({:optimize_sse, connection_id, opts}, state) do
    # Apply SSE optimizations
    retry_interval = Keyword.get(opts, :retry_interval, 3000)
    buffer_size = Keyword.get(opts, :buffer_size, 8192)

    # Configure SSE connection (simulated)
    Logger.info("Optimizing SSE connection #{connection_id} - retry: #{retry_interval}ms, buffer: #{buffer_size}")

    {:noreply, state}
  end

  @impl true
  def handle_info(:maintenance, state) do
    # Perform maintenance tasks
    state = perform_network_maintenance(state)

    # Schedule next maintenance
    schedule_maintenance()

    {:noreply, state}
  end

  @impl true
  def handle_info({:websocket_heartbeat, connection_id}, state) do
    # Send heartbeat (simulated)
    send_websocket_heartbeat(connection_id)

    # Schedule next heartbeat
    schedule_websocket_heartbeat(connection_id, 30_000)

    {:noreply, state}
  end

  # Helper Functions

  defp create_connection_pool(name) do
    %ConnectionPool{
      pool_name: name,
      connections: %{},
      available: :queue.new(),
      busy: %{},
      max_connections: Application.get_env(:quintessence_elixir, :max_network_connections, 100),
      min_connections: Application.get_env(:quintessence_elixir, :min_network_connections, 5),
      connection_timeout: 30_000,
      idle_timeout: 300_000, # 5 minutes
      last_activity: DateTime.utc_now()
    }
  end

  defp create_new_connection(pool) do
    if map_size(pool.connections) < pool.max_connections do
      connection_id = "conn_#{:erlang.system_time(:microsecond)}_#{:rand.uniform(1_000_000)}"

      # Simulate connection creation
      Process.sleep(50) # Simulate connection time

      connection = %{
        id: connection_id,
        created_at: DateTime.utc_now(),
        status: :active,
        pool: pool.pool_name
      }

      new_connections = Map.put(pool.connections, connection_id, connection)
      new_available = :queue.in(pool.available, connection_id)
      new_busy = Map.put(pool.busy, connection_id, DateTime.utc_now())

      {:ok, connection, %{pool |
        connections: new_connections,
        available: new_available,
        busy: new_busy
      }}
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

  defp serialize_message(message, serializer, opts) do
    compression = Keyword.get(opts, :compression, serializer.compression)
    format = Keyword.get(opts, :format, serializer.format)

    # Serialize based on format
    serialized = case format do
      :json ->
        Jason.encode!(message)
      :msgpack ->
        # Would use Msgpax for MessagePack serialization
        Jason.encode!(message) # Fallback
      :binary ->
        :erlang.term_to_binary(message)
    end

    # Apply compression if enabled
    if compression != :none do
      compress_data(serialized, compression)
    else
      serialized
    end
  end

  defp compress_data(data, :gzip) do
    :zlib.gzip(data)
  end

  defp compress_data(data, :deflate) do
    :zlib.compress(data)
  end

  defp send_optimized_message(connection_id, data, _opts) do
    # Simulate optimized message sending
    Process.sleep(10) # Simulate network latency
    Logger.debug("Sent #{byte_size(data)} bytes to connection #{connection_id}")
    {:ok, byte_size(data)}
  end

  defp process_stream_chunk(stream, chunk) do
    # Add chunk to buffer
    new_buffer = stream.buffer <> chunk
    sent_bytes = stream.sent_bytes

    # Send complete chunks
    {remaining_buffer, sent_data} = send_complete_chunks(new_buffer, stream.chunk_size, [])

    new_sent_bytes = sent_bytes + byte_size(sent_data)

    {%{stream |
      buffer: remaining_buffer,
      sent_bytes: new_sent_bytes
    }, sent_data}
  end

  defp send_complete_chunks(buffer, chunk_size, acc) do
    if byte_size(buffer) >= chunk_size do
      <<chunk::binary-size(chunk_size), rest::binary>> = buffer
      send_complete_chunks(rest, chunk_size, [chunk | acc])
    else
      {buffer, acc |> Enum.reverse() |> Enum.join()}
    end
  end

  defp send_stream_data(connection_id, data) do
    # Simulate streaming data send
    Process.sleep(5) # Simulate network latency
    Logger.debug("Streamed #{byte_size(data)} bytes to connection #{connection_id}")
  end

  defp send_stream_end(connection_id) do
    # Simulate end of stream
    Logger.debug("Ended stream for connection #{connection_id}")
  end

  defp send_websocket_heartbeat(connection_id) do
    # Simulate WebSocket heartbeat
    Logger.debug("Sent heartbeat to WebSocket connection #{connection_id}")
  end

  defp generate_stream_id do
    "stream_#{:erlang.system_time(:microsecond)}_#{:rand.uniform(1_000_000)}"
  end

  defp update_avg_response_time(stats, response_time, response_times) do
    count = length(response_times) + 1
    current_avg = stats.avg_response_time

    if count == 1 do
      Map.put(stats, :avg_response_time, response_time)
    else
      new_avg = ((current_avg * (count - 1)) + response_time) / count
      Map.put(stats, :avg_response_time, new_avg)
    end
  end

  defp get_pool_stats(pools) do
    Enum.map(pools, fn {name, pool} ->
      {name, %{
        total_connections: map_size(pool.connections),
        available_connections: :queue.len(pool.available),
        busy_connections: map_size(pool.busy)
      }}
    end)
    |> Map.new()
  end

  defp perform_network_maintenance(state) do
    # Clean up idle connections
    new_pools = Enum.map(state.connection_pools, fn {name, pool} ->
      {name, cleanup_idle_connections(pool)}
    end)
    |> Map.new()

    # Clean up completed streams (safety check)
    completed_streams = state.stream_manager
    |> Enum.filter(fn {_id, stream} -> stream.sent_bytes >= stream.total_size end)
    |> Map.new()

    new_streams = Map.drop(state.stream_manager, Map.keys(completed_streams))

    # Clean up old buffers
    cleanup_old_buffers(state.buffer_pool)

    Logger.debug("Network maintenance completed - cleaned up #{map_size(completed_streams)} completed streams")

    %{state |
      connection_pools: new_pools,
      stream_manager: new_streams
    }
  end

  defp cleanup_idle_connections(pool) do
    now = DateTime.utc_now()
    idle_timeout = pool.idle_timeout

    # Find idle connections
    idle_connections = pool.available
    |> :queue.to_list()
    |> Enum.filter(fn conn_id ->
      case Map.get(pool.connections, conn_id) do
        %{created_at: created_at} ->
          DateTime.diff(now, created_at, :millisecond) > idle_timeout
        _ ->
          false
      end
    end)

    # Remove idle connections
    new_connections = Map.drop(pool.connections, idle_connections)
    new_available = :queue.filter(fn conn_id ->
      not Enum.member?(idle_connections, conn_id)
    end, pool.available)

    if length(idle_connections) > 0 do
      Logger.debug("Cleaned up #{length(idle_connections)} idle connections from pool #{pool.pool_name}")
    end

    %{pool |
      connections: new_connections,
      available: new_available
    }
  end

  defp cleanup_old_buffers(buffer_pool) do
    # Clean up buffers older than 1 hour
    cutoff_time = DateTime.add(DateTime.utc_now(), -3600, :second)

    old_buffers = :ets.select(buffer_pool, [
      {{:"$1", :"$2"}, [
        {:<, :"$2", {:const, cutoff_time}}
      ], [:"$1"]}
    ])

    Enum.each(old_buffers, fn buffer_id ->
      :ets.delete(buffer_pool, buffer_id)
    end)

    if length(old_buffers) > 0 do
      Logger.debug("Cleaned up #{length(old_buffers)} old message buffers")
    end
  end

  defp schedule_maintenance do
    Process.send_after(self(), :maintenance, 300_000) # 5 minutes
  end

  defp schedule_websocket_heartbeat(connection_id, interval) do
    Process.send_after(self(), {:websocket_heartbeat, connection_id}, interval)
  end
end
