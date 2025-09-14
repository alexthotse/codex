defmodule QuintessenceElixir.ConcurrencyOptimizer do
  @moduledoc """
  Advanced concurrency optimizer with intelligent task scheduling,
  process pool management, and load balancing for high-performance concurrent operations.
  """

  use GenServer
  require Logger

  defmodule ProcessPool do
    @moduledoc "Process pool configuration and state"
    defstruct [
      :name,
      :size,
      :available_workers,
      :busy_workers,
      :queue,
      :max_queue_size,
      :worker_supervisor,
      :strategy,
      :stats
    ]
  end

  defmodule TaskScheduler do
    @moduledoc "Task scheduler with priority queues"
    defstruct [
      :high_priority_queue,
      :normal_priority_queue,
      :low_priority_queue,
      :scheduled_tasks,
      :active_tasks,
      :completed_tasks
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new process pool.
  """
  def create_pool(name, size, opts \\ []) do
    GenServer.call(__MODULE__, {:create_pool, name, size, opts})
  end

  @doc """
  Execute a task using the process pool.
  """
  def execute_task(pool_name, task_fun, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_task, pool_name, task_fun, opts})
  end

  @doc """
  Schedule a task for execution.
  """
  def schedule_task(task_fun, priority \\ :normal, opts \\ []) do
    GenServer.cast(__MODULE__, {:schedule_task, task_fun, priority, opts})
  end

  @doc """
  Get concurrency statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Scale process pool dynamically.
  """
  def scale_pool(pool_name, new_size) do
    GenServer.cast(__MODULE__, {:scale_pool, pool_name, new_size})
  end

  @doc """
  Get load balancing information.
  """
  def get_load_info do
    GenServer.call(__MODULE__, :get_load_info)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Concurrency Optimizer")

    # Initialize task scheduler
    scheduler = %TaskScheduler{
      high_priority_queue: :queue.new(),
      normal_priority_queue: :queue.new(),
      low_priority_queue: :queue.new(),
      scheduled_tasks: %{},
      active_tasks: %{},
      completed_tasks: []
    }

    # Initialize process pools
    pools = %{}

    # Start default pools
    {:ok, default_pool} = create_default_pools()

    state = %{
      scheduler: scheduler,
      pools: Map.merge(pools, default_pool),
      stats: %{total_tasks: 0, active_tasks: 0, completed_tasks: 0, failed_tasks: 0},
      load_balancer: %{cpu_load: 0, memory_load: 0, network_load: 0}
    }

    # Schedule task processing
    schedule_task_processing()

    # Schedule load monitoring
    schedule_load_monitoring()

    {:ok, state}
  end

  @impl true
  def handle_call({:create_pool, name, size, opts}, _from, state) do
    strategy = Keyword.get(opts, :strategy, :fifo)
    max_queue = Keyword.get(opts, :max_queue, 1000)

    # Create worker supervisor
    {:ok, supervisor} = create_worker_supervisor(name, size)

    pool = %ProcessPool{
      name: name,
      size: size,
      available_workers: size,
      busy_workers: 0,
      queue: :queue.new(),
      max_queue_size: max_queue,
      worker_supervisor: supervisor,
      strategy: strategy,
      stats: %{tasks_processed: 0, avg_processing_time: 0, errors: 0}
    }

    new_pools = Map.put(state.pools, name, pool)
    {:reply, {:ok, pool}, %{state | pools: new_pools}}
  end

  @impl true
  def handle_call({:execute_task, pool_name, task_fun, opts}, from, state) do
    case Map.get(state.pools, pool_name) do
      nil ->
        {:reply, {:error, :pool_not_found}, state}

      pool ->
        timeout = Keyword.get(opts, :timeout, 30_000)

        if pool.available_workers > 0 do
          # Execute immediately
          execute_immediately(pool_name, task_fun, from, timeout, state)
        else
          # Queue the task
          if :queue.len(pool.queue) < pool.max_queue_size do
            new_queue = :queue.in(pool.queue, {task_fun, from, timeout, DateTime.utc_now()})
            new_pool = %{pool | queue: new_queue}
            new_pools = Map.put(state.pools, pool_name, new_pool)
            {:reply, {:queued, :queue.len(new_queue)}, %{state | pools: new_pools}}
          else
            {:reply, {:error, :queue_full}, state}
          end
        end
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    pool_stats = Enum.map(state.pools, fn {name, pool} ->
      {name, %{
        size: pool.size,
        available: pool.available_workers,
        busy: pool.busy_workers,
        queued: :queue.len(pool.queue),
        tasks_processed: pool.stats.tasks_processed,
        avg_processing_time: pool.stats.avg_processing_time
      }}
    end)

    stats = Map.merge(state.stats, %{pool_stats: pool_stats})
    {:reply, stats, state}
  end

  @impl true
  def handle_call(:get_load_info, _from, state) do
    # Get system load information
    cpu_load = get_cpu_load()
    memory_load = get_memory_load()
    network_load = get_network_load()

    load_info = %{
      cpu_load: cpu_load,
      memory_load: memory_load,
      network_load: network_load,
      active_tasks: state.stats.active_tasks,
      queued_tasks: count_queued_tasks(state.pools),
      recommendations: generate_load_recommendations(cpu_load, memory_load, network_load)
    }

    {:reply, load_info, state}
  end

  @impl true
  def handle_cast({:schedule_task, task_fun, priority, opts}, state) do
    delay = Keyword.get(opts, :delay, 0)
    task_id = generate_task_id()

    if delay > 0 do
      # Schedule for later execution
      scheduled_time = DateTime.add(DateTime.utc_now(), delay, :millisecond)
      scheduled_tasks = Map.put(state.scheduler.scheduled_tasks, task_id, {task_fun, priority, scheduled_time})
      new_scheduler = %{state.scheduler | scheduled_tasks: scheduled_tasks}
      {:noreply, %{state | scheduler: new_scheduler}}
    else
      # Add to appropriate priority queue
      new_scheduler = add_to_priority_queue(state.scheduler, task_fun, priority, task_id)
      {:noreply, %{state | scheduler: new_scheduler}}
    end
  end

  @impl true
  def handle_cast({:scale_pool, pool_name, new_size}, state) do
    case Map.get(state.pools, pool_name) do
      nil ->
        Logger.warning("Attempted to scale non-existent pool: #{pool_name}")
        {:noreply, state}

      pool ->
        if new_size > pool.size do
          # Scale up
          scale_up_pool(pool_name, new_size - pool.size, state)
        else
          # Scale down
          scale_down_pool(pool_name, pool.size - new_size, state)
        end
    end
  end

  @impl true
  def handle_info(:process_tasks, state) do
    # Process scheduled tasks
    new_scheduler = process_scheduled_tasks(state.scheduler)

    # Process priority queues
    new_scheduler = process_priority_queues(new_scheduler)

    # Process pool queues
    new_pools = process_pool_queues(state.pools)

    # Schedule next processing
    schedule_task_processing()

    {:noreply, %{state | scheduler: new_scheduler, pools: new_pools}}
  end

  @impl true
  def handle_info(:monitor_load, state) do
    # Update load information
    cpu_load = get_cpu_load()
    memory_load = get_memory_load()
    network_load = get_network_load()

    new_load_balancer = %{
      cpu_load: cpu_load,
      memory_load: memory_load,
      network_load: network_load
    }

    # Auto-scale pools based on load
    new_pools = auto_scale_pools(state.pools, new_load_balancer)

    # Schedule next monitoring
    schedule_load_monitoring()

    {:noreply, %{state | load_balancer: new_load_balancer, pools: new_pools}}
  end

  @impl true
  def handle_info({:task_completed, pool_name, task_id, result, processing_time}, state) do
    # Update pool stats
    new_pools = update_pool_stats(state.pools, pool_name, processing_time)

    # Update task stats
    new_stats = %{state.stats |
      active_tasks: state.stats.active_tasks - 1,
      completed_tasks: state.stats.completed_tasks + 1
    }

    # Remove from active tasks
    new_scheduler = %{state.scheduler |
      active_tasks: Map.delete(state.scheduler.active_tasks, task_id),
      completed_tasks: [{task_id, result, DateTime.utc_now()} | state.scheduler.completed_tasks] |> Enum.take(100)
    }

    {:noreply, %{state | pools: new_pools, stats: new_stats, scheduler: new_scheduler}}
  end

  # Helper Functions

  defp create_default_pools do
    pools = %{}

    # CPU-bound tasks pool
    {:ok, cpu_pool} = create_pool(:cpu_pool, System.schedulers(), strategy: :lifo, max_queue: 500)
    pools = Map.put(pools, :cpu_pool, cpu_pool)

    # I/O-bound tasks pool
    {:ok, io_pool} = create_pool(:io_pool, System.schedulers() * 2, strategy: :fifo, max_queue: 1000)
    pools = Map.put(pools, :io_pool, io_pool)

    # Network tasks pool
    {:ok, network_pool} = create_pool(:network_pool, System.schedulers(), strategy: :priority, max_queue: 2000)
    pools = Map.put(pools, :network_pool, network_pool)

    {:ok, pools}
  end

  defp create_worker_supervisor(name, size) do
    children = Enum.map(1..size, fn i ->
      worker_name = String.to_atom("#{name}_worker_#{i}")
      {Task.Supervisor, name: worker_name}
    end)

    opts = [strategy: :one_for_one, name: String.to_atom("#{name}_supervisor")]
    Supervisor.start_link(children, opts)
  end

  defp execute_immediately(pool_name, task_fun, from, timeout, state) do
    pool = Map.get(state.pools, pool_name)
    task_id = generate_task_id()

    # Update pool state
    new_pool = %{pool |
      available_workers: pool.available_workers - 1,
      busy_workers: pool.busy_workers + 1
    }

    # Execute task asynchronously
    spawn(fn ->
      start_time = DateTime.utc_now()

      try do
        result = task_fun.()
        end_time = DateTime.utc_now()
        processing_time = DateTime.diff(end_time, start_time, :microsecond)

        GenServer.cast(__MODULE__, {:task_completed, pool_name, task_id, {:ok, result}, processing_time})
      catch
        kind, reason ->
          end_time = DateTime.utc_now()
          processing_time = DateTime.diff(end_time, start_time, :microsecond)

          GenServer.cast(__MODULE__, {:task_completed, pool_name, task_id, {:error, {kind, reason}}, processing_time})
      end
    end)

    new_pools = Map.put(state.pools, pool_name, new_pool)
    new_stats = %{state.stats | active_tasks: state.stats.active_tasks + 1}

    {:reply, {:executing, task_id}, %{state | pools: new_pools, stats: new_stats}}
  end

  defp add_to_priority_queue(scheduler, task_fun, priority, task_id) do
    queue = case priority do
      :high -> scheduler.high_priority_queue
      :normal -> scheduler.normal_priority_queue
      :low -> scheduler.low_priority_queue
    end

    new_queue = :queue.in(queue, {task_id, task_fun})
    active_tasks = Map.put(scheduler.active_tasks, task_id, {task_fun, priority, DateTime.utc_now()})

    case priority do
      :high -> %{scheduler | high_priority_queue: new_queue, active_tasks: active_tasks}
      :normal -> %{scheduler | normal_priority_queue: new_queue, active_tasks: active_tasks}
      :low -> %{scheduler | low_priority_queue: new_queue, active_tasks: active_tasks}
    end
  end

  defp process_scheduled_tasks(scheduler) do
    now = DateTime.utc_now()

    {ready_tasks, remaining_scheduled} = Enum.split_with(scheduler.scheduled_tasks, fn {_id, {_fun, _priority, time}} ->
      DateTime.compare(time, now) != :gt
    end)

    # Add ready tasks to priority queues
    new_scheduler = Enum.reduce(ready_tasks, scheduler, fn {task_id, {task_fun, priority, _time}}, acc ->
      add_to_priority_queue(acc, task_fun, priority, task_id)
    end)

    %{new_scheduler | scheduled_tasks: Map.new(remaining_scheduled)}
  end

  defp process_priority_queues(scheduler) do
    # Process high priority first, then normal, then low
    {scheduler, _} = process_queue(scheduler, :high_priority_queue)
    {scheduler, _} = process_queue(scheduler, :normal_priority_queue)
    {scheduler, _} = process_queue(scheduler, :low_priority_queue)

    scheduler
  end

  defp process_queue(scheduler, queue_name) do
    queue = Map.get(scheduler, queue_name)

    case :queue.out(queue) do
      {{:value, {task_id, task_fun}}, new_queue} ->
        # Execute task
        execute_scheduled_task(task_fun, task_id)

        new_scheduler = Map.put(scheduler, queue_name, new_queue)
        {new_scheduler, true}

      {:empty, queue} ->
        {scheduler, false}
    end
  end

  defp execute_scheduled_task(task_fun, task_id) do
    spawn(fn ->
      try do
        result = task_fun.()
        Logger.debug("Scheduled task #{task_id} completed: #{inspect(result)}")
      catch
        kind, reason ->
          Logger.error("Scheduled task #{task_id} failed: #{inspect({kind, reason})}")
      end
    end)
  end

  defp process_pool_queues(pools) do
    Enum.map(pools, fn {name, pool} ->
      if pool.available_workers > 0 and not :queue.is_empty(pool.queue) do
        case :queue.out(pool.queue) do
          {{:value, {task_fun, from, timeout, queued_time}}, new_queue} ->
            # Execute queued task
            execute_queued_task(name, task_fun, from, timeout, queued_time)
            {name, %{pool | queue: new_queue}}

          {:empty, _} ->
            {name, pool}
        end
      else
        {name, pool}
      end
    end)
    |> Map.new()
  end

  defp execute_queued_task(pool_name, task_fun, from, timeout, queued_time) do
    spawn(fn ->
      GenServer.reply(from, execute_immediately(pool_name, task_fun, from, timeout, %{}))
    end)
  end

  defp get_cpu_load do
    # Get CPU load (simplified - in real implementation use :cpu_sup or similar)
    :rand.uniform(100)
  end

  defp get_memory_load do
    memory = :erlang.memory()
    total = memory[:total]
    # Return as percentage (simplified)
    min(100, trunc(total / 10_000_000))
  end

  defp get_network_load do
    # Simplified network load calculation
    :rand.uniform(100)
  end

  defp generate_task_id do
    "task_#{:erlang.system_time(:microsecond)}_#{:rand.uniform(1_000_000)}"
  end

  defp count_queued_tasks(pools) do
    Enum.reduce(pools, 0, fn {_name, pool}, acc ->
      acc + :queue.len(pool.queue)
    end)
  end

  defp generate_load_recommendations(cpu_load, memory_load, network_load) do
    recommendations = []

    if cpu_load > 80 do
      recommendations = ["High CPU load detected - consider scaling CPU pools" | recommendations]
    end

    if memory_load > 80 do
      recommendations = ["High memory load detected - consider memory optimization" | recommendations]
    end

    if network_load > 80 do
      recommendations = ["High network load detected - consider scaling network pools" | recommendations]
    end

    if recommendations == [] do
      ["System load is within acceptable ranges"]
    else
      recommendations
    end
  end

  defp update_pool_stats(pools, pool_name, processing_time) do
    case Map.get(pools, pool_name) do
      nil -> pools
      pool ->
        new_stats = %{
          tasks_processed: pool.stats.tasks_processed + 1,
          avg_processing_time: ((pool.stats.avg_processing_time * pool.stats.tasks_processed) + processing_time) / (pool.stats.tasks_processed + 1),
          errors: pool.stats.errors
        }

        new_pool = %{pool |
          available_workers: pool.available_workers + 1,
          busy_workers: pool.busy_workers - 1,
          stats: new_stats
        }

        Map.put(pools, pool_name, new_pool)
    end
  end

  defp auto_scale_pools(pools, load_balancer) do
    # Auto-scale logic based on load
    Enum.map(pools, fn {name, pool} ->
      new_size = calculate_optimal_pool_size(pool, load_balancer)
      if new_size != pool.size do
        Logger.info("Auto-scaling pool #{name} from #{pool.size} to #{new_size} workers")
        scale_pool(name, new_size)
      end
      {name, pool}
    end)
    |> Map.new()
  end

  defp calculate_optimal_pool_size(pool, load_balancer) do
    base_size = pool.size
    cpu_factor = (100 - load_balancer.cpu_load) / 100
    memory_factor = (100 - load_balancer.memory_load) / 100

    optimal_size = trunc(base_size * cpu_factor * memory_factor)
    max(1, min(optimal_size, base_size * 2)) # Don't exceed 2x current size
  end

  defp scale_up_pool(pool_name, additional_workers, state) do
    # Implementation for scaling up pool
    Logger.info("Scaling up pool #{pool_name} by #{additional_workers} workers")
    # Add workers to supervisor
  end

  defp scale_down_pool(pool_name, workers_to_remove, state) do
    # Implementation for scaling down pool
    Logger.info("Scaling down pool #{pool_name} by #{workers_to_remove} workers")
    # Remove workers from supervisor
  end

  defp schedule_task_processing do
    Process.send_after(self(), :process_tasks, 100) # Process every 100ms
  end

  defp schedule_load_monitoring do
    Process.send_after(self(), :monitor_load, 5000) # Monitor every 5 seconds
  end
end
