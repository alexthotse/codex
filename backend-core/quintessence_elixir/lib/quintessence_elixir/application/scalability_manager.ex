defmodule QuintessenceElixir.ScalabilityManager do
  @moduledoc """
  Scalability manager for horizontal scaling, load balancing, and auto-scaling capabilities.
  Provides intelligent resource allocation and cluster management.
  """

  use GenServer
  require Logger

  defmodule ClusterNode do
    @moduledoc "Cluster node information"
    defstruct [
      :node_id,
      :node_name,
      :host,
      :port,
      :status,
      :load_factor,
      :capabilities,
      :last_heartbeat,
      :resources
    ]
  end

  defmodule LoadBalancer do
    @moduledoc "Load balancer configuration"
    defstruct [
      :strategy,
      :nodes,
      :health_checks,
      :failover_enabled,
      :session_stickiness,
      :current_node_index
    ]
  end

  defmodule AutoScaler do
    @moduledoc "Auto-scaling configuration"
    defstruct [
      :enabled,
      :min_nodes,
      :max_nodes,
      :scale_up_threshold,
      :scale_down_threshold,
      :cooldown_period,
      :last_scale_time,
      :scale_metrics
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new cluster node.
  """
  def register_node(node_config) do
    GenServer.call(__MODULE__, {:register_node, node_config})
  end

  @doc """
  Unregister a cluster node.
  """
  def unregister_node(node_id) do
    GenServer.cast(__MODULE__, {:unregister_node, node_id})
  end

  @doc """
  Get optimal node for request routing.
  """
  def get_optimal_node(request_type, params \\ []) do
    GenServer.call(__MODULE__, {:get_optimal_node, request_type, params})
  end

  @doc """
  Update node load factor.
  """
  def update_node_load(node_id, load_factor) do
    GenServer.cast(__MODULE__, {:update_node_load, node_id, load_factor})
  end

  @doc """
  Get cluster status and statistics.
  """
  def get_cluster_status do
    GenServer.call(__MODULE__, :get_cluster_status)
  end

  @doc """
  Trigger manual scaling.
  """
  def scale_cluster(direction, count) do
    GenServer.cast(__MODULE__, {:scale_cluster, direction, count})
  end

  @doc """
  Enable/disable auto-scaling.
  """
  def set_auto_scaling(enabled) do
    GenServer.cast(__MODULE__, {:set_auto_scaling, enabled})
  end

  @doc """
  Get resource allocation recommendations.
  """
  def get_resource_recommendations do
    GenServer.call(__MODULE__, :get_resource_recommendations)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Scalability Manager")

    # Initialize cluster nodes
    nodes = %{}

    # Initialize load balancer
    load_balancer = %LoadBalancer{
      strategy: :round_robin,
      nodes: [],
      health_checks: %{},
      failover_enabled: true,
      session_stickiness: false,
      current_node_index: 0
    }

    # Initialize auto-scaler
    auto_scaler = %AutoScaler{
      enabled: Application.get_env(:quintessence_elixir, :auto_scaling_enabled, false),
      min_nodes: Application.get_env(:quintessence_elixir, :min_cluster_nodes, 1),
      max_nodes: Application.get_env(:quintessence_elixir, :max_cluster_nodes, 10),
      scale_up_threshold: 0.8, # 80% load
      scale_down_threshold: 0.3, # 30% load
      cooldown_period: 300_000, # 5 minutes
      last_scale_time: nil,
      scale_metrics: []
    }

    # Initialize performance tracking
    performance_stats = %{
      total_requests: 0,
      routed_requests: 0,
      failed_requests: 0,
      avg_response_time: 0,
      node_utilization: %{},
      scaling_events: []
    }

    # Schedule health checks
    schedule_health_checks()

    # Schedule auto-scaling evaluation
    schedule_auto_scaling()

    state = %{
      nodes: nodes,
      load_balancer: load_balancer,
      auto_scaler: auto_scaler,
      performance_stats: performance_stats,
      request_queue: :queue.new()
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:register_node, node_config}, _from, state) do
    node_id = Keyword.get(node_config, :node_id, generate_node_id())
    node_name = Keyword.get(node_config, :node_name, "node_#{node_id}")
    host = Keyword.get(node_config, :host, "localhost")
    port = Keyword.get(node_config, :port, 4000)
    capabilities = Keyword.get(node_config, :capabilities, [:web, :worker])

    node = %ClusterNode{
      node_id: node_id,
      node_name: node_name,
      host: host,
      port: port,
      status: :healthy,
      load_factor: 0.0,
      capabilities: capabilities,
      last_heartbeat: DateTime.utc_now(),
      resources: %{
        cpu_cores: Keyword.get(node_config, :cpu_cores, System.schedulers()),
        memory_mb: Keyword.get(node_config, :memory_mb, 4096),
        active_connections: 0
      }
    }

    new_nodes = Map.put(state.nodes, node_id, node)
    new_lb_nodes = [node_id | state.load_balancer.nodes]

    Logger.info("Registered cluster node #{node_id} at #{host}:#{port}")

    {:reply, {:ok, node}, %{state |
      nodes: new_nodes,
      load_balancer: %{state.load_balancer | nodes: new_lb_nodes}
    }}
  end

  @impl true
  def handle_call({:get_optimal_node, request_type, params}, _from, state) do
    optimal_node = select_optimal_node(state, request_type, params)

    case optimal_node do
      nil ->
        Logger.warning("No suitable node found for request type: #{request_type}")
        {:reply, {:error, :no_suitable_node}, state}

      node ->
        # Update performance stats
        new_stats = Map.update!(state.performance_stats, :routed_requests, &(&1 + 1))

        Logger.debug("Routed #{request_type} request to node #{node.node_id}")
        {:reply, {:ok, node}, %{state | performance_stats: new_stats}}
    end
  end

  @impl true
  def handle_call(:get_cluster_status, _from, state) do
    status = %{
      total_nodes: map_size(state.nodes),
      healthy_nodes: count_healthy_nodes(state.nodes),
      average_load: calculate_average_load(state.nodes),
      load_balancer: %{
        strategy: state.load_balancer.strategy,
        active_nodes: length(state.load_balancer.nodes)
      },
      auto_scaler: %{
        enabled: state.auto_scaler.enabled,
        current_nodes: map_size(state.nodes),
        min_nodes: state.auto_scaler.min_nodes,
        max_nodes: state.auto_scaler.max_nodes
      },
      performance: state.performance_stats
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:get_resource_recommendations, _from, state) do
    recommendations = generate_resource_recommendations(state)
    {:reply, recommendations, state}
  end

  @impl true
  def handle_cast({:unregister_node, node_id}, state) do
    case Map.get(state.nodes, node_id) do
      nil ->
        Logger.warning("Attempted to unregister non-existent node: #{node_id}")
        {:noreply, state}

      _node ->
        new_nodes = Map.delete(state.nodes, node_id)
        new_lb_nodes = List.delete(state.load_balancer.nodes, node_id)

        Logger.info("Unregistered cluster node #{node_id}")

        {:noreply, %{state |
          nodes: new_nodes,
          load_balancer: %{state.load_balancer | nodes: new_lb_nodes}
        }}
    end
  end

  @impl true
  def handle_cast({:update_node_load, node_id, load_factor}, state) do
    case Map.get(state.nodes, node_id) do
      nil ->
        Logger.warning("Attempted to update load for non-existent node: #{node_id}")
        {:noreply, state}

      node ->
        updated_node = %{node | load_factor: load_factor}
        new_nodes = Map.put(state.nodes, node_id, updated_node)

        # Update node utilization tracking
        new_utilization = Map.put(state.performance_stats.node_utilization, node_id, load_factor)
        new_stats = %{state.performance_stats | node_utilization: new_utilization}

        {:noreply, %{state | nodes: new_nodes, performance_stats: new_stats}}
    end
  end

  @impl true
  def handle_cast({:scale_cluster, direction, count}, state) do
    case direction do
      :up ->
        scale_up_cluster(state, count)
      :down ->
        scale_down_cluster(state, count)
    end
  end

  @impl true
  def handle_cast({:set_auto_scaling, enabled}, state) do
    Logger.info("Auto-scaling #{if enabled, do: "enabled", else: "disabled"}")

    {:noreply, %{state | auto_scaler: %{state.auto_scaler | enabled: enabled}}}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform health checks on all nodes
    new_nodes = perform_health_checks(state.nodes)

    # Update load balancer with healthy nodes only
    healthy_node_ids = new_nodes
    |> Enum.filter(fn {_id, node} -> node.status == :healthy end)
    |> Enum.map(fn {id, _node} -> id end)

    new_load_balancer = %{state.load_balancer | nodes: healthy_node_ids}

    # Schedule next health check
    schedule_health_checks()

    {:noreply, %{state | nodes: new_nodes, load_balancer: new_load_balancer}}
  end

  @impl true
  def handle_info(:auto_scaling_check, state) do
    if state.auto_scaler.enabled do
      state = evaluate_auto_scaling(state)
    end

    # Schedule next auto-scaling check
    schedule_auto_scaling()

    {:noreply, state}
  end

  # Helper Functions

  defp select_optimal_node(state, request_type, params) do
    healthy_nodes = state.nodes
    |> Enum.filter(fn {_id, node} -> node.status == :healthy end)
    |> Enum.filter(fn {_id, node} -> has_required_capabilities?(node, request_type) end)

    if healthy_nodes == [] do
      nil
    else
      case state.load_balancer.strategy do
        :round_robin ->
          select_round_robin(healthy_nodes, state.load_balancer.current_node_index)
        :least_loaded ->
          select_least_loaded(healthy_nodes)
        :weighted_random ->
          select_weighted_random(healthy_nodes)
        :session_sticky ->
          select_session_sticky(healthy_nodes, params[:session_id])
      end
    end
  end

  defp select_round_robin(nodes, current_index) do
    node_list = Enum.map(nodes, fn {_id, node} -> node end)
    index = rem(current_index, length(node_list))
    Enum.at(node_list, index)
  end

  defp select_least_loaded(nodes) do
    {_id, node} = Enum.min_by(nodes, fn {_id, node} -> node.load_factor end)
    node
  end

  defp select_weighted_random(nodes) do
    # Weight by inverse load (lower load = higher weight)
    weighted_nodes = Enum.map(nodes, fn {id, node} ->
      weight = max(0.1, 1.0 - node.load_factor) # Minimum weight of 0.1
      {id, node, weight}
    end)

    total_weight = Enum.sum(Enum.map(weighted_nodes, fn {_id, _node, weight} -> weight end))
    random_value = :rand.uniform() * total_weight

    {_, selected_node, _} = Enum.reduce_while(weighted_nodes, {random_value, nil, 0}, fn {id, node, weight}, {remaining, _, cumulative} ->
      new_cumulative = cumulative + weight
      if remaining <= new_cumulative do
        {:halt, {0, node, new_cumulative}}
      else
        {:cont, {remaining, nil, new_cumulative}}
      end
    end)

    selected_node
  end

  defp select_session_sticky(nodes, session_id) do
    if session_id do
      # Use consistent hashing for session stickiness
      hash = :crypto.hash(:md5, session_id) |> :binary.decode_unsigned()
      node_list = Enum.map(nodes, fn {_id, node} -> node end)
      index = rem(hash, length(node_list))
      Enum.at(node_list, index)
    else
      # Fall back to round-robin if no session
      select_round_robin(nodes, 0)
    end
  end

  defp has_required_capabilities?(node, request_type) do
    case request_type do
      :web -> :web in node.capabilities
      :worker -> :worker in node.capabilities
      :ai_ml -> :ai_ml in node.capabilities
      :database -> :database in node.capabilities
      _ -> true # Allow by default
    end
  end

  defp perform_health_checks(nodes) do
    Enum.map(nodes, fn {id, node} ->
      # Simulate health check
      is_healthy = perform_node_health_check(node)

      new_status = if is_healthy, do: :healthy, else: :unhealthy
      updated_node = %{node |
        status: new_status,
        last_heartbeat: DateTime.utc_now()
      }

      if new_status != node.status do
        Logger.info("Node #{id} health status changed to #{new_status}")
      end

      {id, updated_node}
    end)
    |> Map.new()
  end

  defp perform_node_health_check(node) do
    # Simulate health check - in real implementation, this would:
    # 1. Check if node is reachable
    # 2. Verify service health endpoints
    # 3. Check resource utilization
    # 4. Validate service dependencies

    # For simulation, randomly fail 5% of the time
    :rand.uniform(100) > 5
  end

  defp evaluate_auto_scaling(state) do
    now = DateTime.utc_now()
    cooldown_period = state.auto_scaler.cooldown_period

    # Check if we're in cooldown period
    can_scale = case state.auto_scaler.last_scale_time do
      nil -> true
      last_time ->
        DateTime.diff(now, last_time, :millisecond) >= cooldown_period
    end

    if can_scale do
      avg_load = calculate_average_load(state.nodes)
      current_nodes = map_size(state.nodes)

      cond do
        avg_load > state.auto_scaler.scale_up_threshold and current_nodes < state.auto_scaler.max_nodes ->
          Logger.info("Triggering scale up - average load #{Float.round(avg_load * 100, 1)}%")
          scale_up_cluster(state, 1)

        avg_load < state.auto_scaler.scale_down_threshold and current_nodes > state.auto_scaler.min_nodes ->
          Logger.info("Triggering scale down - average load #{Float.round(avg_load * 100, 1)}%")
          scale_down_cluster(state, 1)

        true ->
          state
      end
    else
      state
    end
  end

  defp scale_up_cluster(state, count) do
    Logger.info("Scaling cluster up by #{count} nodes")

    # In a real implementation, this would:
    # 1. Provision new nodes (via cloud API, container orchestration, etc.)
    # 2. Configure new nodes
    # 3. Register them with the cluster
    # 4. Update load balancer

    # For simulation, create mock nodes
    new_nodes = Enum.reduce(1..count, state.nodes, fn i, acc ->
      node_config = [
        node_id: "scaled_node_#{i}_#{:erlang.system_time(:second)}",
        node_name: "ScaledNode#{i}",
        host: "10.0.0.#{100 + i}",
        port: 4000,
        capabilities: [:web, :worker],
        cpu_cores: 4,
        memory_mb: 8192
      ]

      {:ok, node} = register_node(node_config)
      Map.put(acc, node.node_id, node)
    end)

    scaling_event = %{
      type: :scale_up,
      count: count,
      timestamp: DateTime.utc_now(),
      reason: :auto_scaling
    }

    new_scaling_events = [scaling_event | state.auto_scaler.scale_metrics] |> Enum.take(100)
    new_auto_scaler = %{state.auto_scaler |
      last_scale_time: DateTime.utc_now(),
      scale_metrics: new_scaling_events
    }

    %{state | nodes: new_nodes, auto_scaler: new_auto_scaler}
  end

  defp scale_down_cluster(state, count) do
    Logger.info("Scaling cluster down by #{count} nodes")

    # Select nodes to remove (prefer least loaded)
    nodes_to_remove = state.nodes
    |> Enum.sort_by(fn {_id, node} -> node.load_factor end)
    |> Enum.take(count)
    |> Enum.map(fn {id, _node} -> id end)

    # Remove nodes
    new_nodes = Map.drop(state.nodes, nodes_to_remove)

    # Update load balancer
    new_lb_nodes = state.load_balancer.nodes -- nodes_to_remove
    new_load_balancer = %{state.load_balancer | nodes: new_lb_nodes}

    scaling_event = %{
      type: :scale_down,
      count: count,
      timestamp: DateTime.utc_now(),
      reason: :auto_scaling,
      removed_nodes: nodes_to_remove
    }

    new_scaling_events = [scaling_event | state.auto_scaler.scale_metrics] |> Enum.take(100)
    new_auto_scaler = %{state.auto_scaler |
      last_scale_time: DateTime.utc_now(),
      scale_metrics: new_scaling_events
    }

    %{state | nodes: new_nodes, load_balancer: new_load_balancer, auto_scaler: new_auto_scaler}
  end

  defp generate_resource_recommendations(state) do
    avg_load = calculate_average_load(state.nodes)
    total_nodes = map_size(state.nodes)

    recommendations = []

    # CPU recommendations
    if avg_load > 0.8 do
      recommendations = ["High CPU utilization detected - consider increasing CPU allocation" | recommendations]
    end

    # Memory recommendations
    memory_pressure = calculate_memory_pressure(state.nodes)
    if memory_pressure > 0.8 do
      recommendations = ["High memory pressure detected - consider increasing memory allocation" | recommendations]
    end

    # Scaling recommendations
    if total_nodes < state.auto_scaler.max_nodes and avg_load > 0.7 do
      recommendations = ["System could benefit from additional nodes for load distribution" | recommendations]
    end

    if total_nodes > state.auto_scaler.min_nodes and avg_load < 0.3 do
      recommendations = ["System has excess capacity - consider scaling down to reduce costs" | recommendations]
    end

    # Network recommendations
    network_load = calculate_network_load(state.nodes)
    if network_load > 0.8 do
      recommendations = ["High network utilization detected - consider optimizing network configuration" | recommendations]
    end

    if recommendations == [] do
      ["System resources are well-balanced - no changes recommended"]
    else
      recommendations
    end
  end

  defp calculate_average_load(nodes) do
    if map_size(nodes) == 0 do
      0.0
    else
      total_load = Enum.sum(Enum.map(nodes, fn {_id, node} -> node.load_factor end))
      total_load / map_size(nodes)
    end
  end

  defp calculate_memory_pressure(nodes) do
    # Simplified memory pressure calculation
    if map_size(nodes) == 0 do
      0.0
    else
      # Simulate memory pressure based on node count and load
      base_pressure = calculate_average_load(nodes)
      # Add some randomness to simulate real-world variations
      min(1.0, base_pressure + (:rand.uniform() - 0.5) * 0.2)
    end
  end

  defp calculate_network_load(nodes) do
    # Simplified network load calculation
    if map_size(nodes) == 0 do
      0.0
    else
      # Simulate network load
      base_load = calculate_average_load(nodes) * 0.8
      min(1.0, base_load + (:rand.uniform() - 0.5) * 0.1)
    end
  end

  defp count_healthy_nodes(nodes) do
    Enum.count(nodes, fn {_id, node} -> node.status == :healthy end)
  end

  defp generate_node_id do
    "node_#{:erlang.system_time(:microsecond)}_#{:rand.uniform(1_000_000)}"
  end

  defp schedule_health_checks do
    Process.send_after(self(), :health_check, 30_000) # 30 seconds
  end

  defp schedule_auto_scaling do
    Process.send_after(self(), :auto_scaling_check, 60_000) # 1 minute
  end
end
