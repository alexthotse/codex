defmodule QuintessenceElixir.LivebookIntegration do
  @moduledoc """
  Livebook integration module for Quintessence GUI.

  This module provides the backend integration for the Livebook-based GUI,
  enabling real-time communication, state management, and cross-domain functionality.
  """

  use GenServer
  require Logger

  alias QuintessenceElixir.AI
  alias QuintessenceElixir.Domain.TaskManager
  alias QuintessenceElixir.Domain.SessionManager

  # Client API

  @doc """
  Starts the Livebook integration server.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the current system status for Livebook dashboard.
  """
  def get_system_status do
    GenServer.call(__MODULE__, :get_system_status)
  end

  @doc """
  Executes a task across domains.
  """
  def execute_cross_domain_task(task, domains) do
    GenServer.call(__MODULE__, {:execute_task, task, domains})
  end

  @doc """
  Gets real-time collaboration status.
  """
  def get_collaboration_status do
    GenServer.call(__MODULE__, :get_collaboration_status)
  end

  @doc """
  Updates shared state across domains.
  """
  def update_shared_state(domain, key, value) do
    GenServer.cast(__MODULE__, {:update_shared_state, domain, key, value})
  end

  @doc """
  Gets AI assistance for a specific domain.
  """
  def get_ai_assistance(domain, query) do
    GenServer.call(__MODULE__, {:get_ai_assistance, domain, query})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    # Initialize shared state
    shared_state = %{
      domains: %{
        software: %{active_users: 0, projects: [], last_activity: nil},
        data_science: %{active_users: 0, projects: [], last_activity: nil},
        engineering: %{active_users: 0, projects: [], last_activity: nil},
        creative_arts: %{active_users: 0, projects: [], last_activity: nil},
        multi_domain: %{active_users: 0, projects: [], last_activity: nil}
      },
      collaboration: %{
        active_sessions: [],
        pending_invitations: [],
        shared_assets: []
      },
      system: %{
        uptime: 0,
        total_users: 0,
        active_projects: 0
      }
    }

    # Start monitoring timer
    Process.send_after(self(), :update_metrics, 5000)

    {:ok, shared_state}
  end

  @impl true
  def handle_call(:get_system_status, _from, state) do
    status = %{
      timestamp: DateTime.utc_now(),
      domains: state.domains,
      collaboration: state.collaboration,
      system: %{
        uptime: state.system.uptime,
        total_users: get_total_users(state),
        active_projects: get_active_projects(state),
        memory_usage: get_memory_usage(),
        cpu_usage: get_cpu_usage()
      }
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:execute_task, task, domains}, _from, state) do
    # Execute task across specified domains
    result = execute_task_across_domains(task, domains, state)

    # Update state with task execution
    updated_state = update_task_execution_state(state, task, domains, result)

    {:reply, result, updated_state}
  end

  @impl true
  def handle_call(:get_collaboration_status, _from, state) do
    status = %{
      active_sessions: length(state.collaboration.active_sessions),
      pending_invitations: length(state.collaboration.pending_invitations),
      shared_assets: length(state.collaboration.shared_assets),
      online_users: get_online_users(state),
      recent_activity: get_recent_activity(state)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:get_ai_assistance, domain, query}, _from, state) do
    # Get AI assistance based on domain
    assistance = get_domain_specific_ai_assistance(domain, query)

    # Update domain activity
    updated_state = update_domain_activity(state, domain)

    {:reply, assistance, updated_state}
  end

  @impl true
  def handle_cast({:update_shared_state, domain, key, value}, state) do
    # Update shared state for the specified domain
    updated_domains = Map.update!(state.domains, domain, fn domain_state ->
      Map.put(domain_state, key, value)
      |> Map.put(:last_activity, DateTime.utc_now())
    end)

    {:noreply, %{state | domains: updated_domains}}
  end

  @impl true
  def handle_info(:update_metrics, state) do
    # Update system metrics
    updated_system = %{
      uptime: state.system.uptime + 5,
      total_users: get_total_users(state),
      active_projects: get_active_projects(state)
    }

    # Schedule next update
    Process.send_after(self(), :update_metrics, 5000)

    {:noreply, %{state | system: updated_system}}
  end

  # Helper Functions

  defp get_total_users(state) do
    state.domains
    |> Map.values()
    |> Enum.map(& &1.active_users)
    |> Enum.sum()
  end

  defp get_active_projects(state) do
    state.domains
    |> Map.values()
    |> Enum.flat_map(& &1.projects)
    |> length()
  end

  defp get_memory_usage do
    :erlang.memory()
    |> Map.take([:total, :processes, :system])
    |> Enum.map(fn {k, v} -> {k, div(v, 1024 * 1024)} end) # Convert to MB
    |> Map.new()
  end

  defp get_cpu_usage do
    # Simplified CPU usage (would need more sophisticated implementation)
    {run_time, _} = :erlang.statistics(:runtime)
    {wall_clock, _} = :erlang.statistics(:wall_clock)

    if wall_clock > 0 do
      (run_time / wall_clock * 100) |> Float.round(1)
    else
      0.0
    end
  end

  defp execute_task_across_domains(task, domains, state) do
    # Simulate cross-domain task execution
    results = Enum.map(domains, fn domain ->
      %{domain: domain, status: "executing", progress: 0}
    end)

    # Simulate task execution with progress updates
    Enum.map(results, fn result ->
      # In a real implementation, this would coordinate with domain-specific services
      Map.merge(result, %{
        status: "completed",
        progress: 100,
        result: "Task executed successfully in #{result.domain}"
      })
    end)
  end

  defp update_task_execution_state(state, task, domains, result) do
    # Update state with task execution results
    updated_domains = Enum.reduce(domains, state.domains, fn domain, acc ->
      Map.update!(acc, domain, fn domain_state ->
        Map.update(domain_state, :projects, [], & [task | &1])
        |> Map.put(:last_activity, DateTime.utc_now())
      end)
    end)

    %{state | domains: updated_domains}
  end

  defp get_online_users(state) do
    state.domains
    |> Map.values()
    |> Enum.map(& &1.active_users)
    |> Enum.sum()
  end

  defp get_recent_activity(state) do
    # Get recent activity across all domains
    state.domains
    |> Map.to_list()
    |> Enum.filter(fn {_, domain_state} -> domain_state.last_activity end)
    |> Enum.sort_by(fn {_, domain_state} -> domain_state.last_activity end, {:desc, DateTime})
    |> Enum.take(5)
    |> Enum.map(fn {domain, domain_state} ->
      %{
        domain: domain,
        activity: "Active",
        timestamp: domain_state.last_activity
      }
    end)
  end

  defp get_domain_specific_ai_assistance(domain, query) do
    case domain do
      :software ->
        AI.generate_code_suggestion(query)
      :data_science ->
        AI.generate_ml_insight(query)
      :engineering ->
        AI.generate_design_optimization(query)
      :creative_arts ->
        AI.generate_creative_suggestion(query)
      :multi_domain ->
        AI.generate_cross_domain_insight(query)
      _ ->
        %{error: "Unknown domain"}
    end
  end

  defp update_domain_activity(state, domain) do
    updated_domains = Map.update!(state.domains, domain, fn domain_state ->
      Map.put(domain_state, :last_activity, DateTime.utc_now())
    end)

    %{state | domains: updated_domains}
  end
end
