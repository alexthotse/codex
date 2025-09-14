defmodule QuintessenceElixir.Infrastructure.HealthCheck do
  @moduledoc """
  Health check system for monitoring system components.
  """

  use GenServer
  require Logger

  @type health_status :: :healthy | :unhealthy | :degraded
  @type check_result :: {:ok, health_status(), map()} | {:error, term()}

  defstruct checks: %{}, results: %{}, interval_ms: 30_000

  @doc """
  Starts the health check system.
  """
  def start_link(opts \\ []) do
    interval_ms = Keyword.get(opts, :interval_ms, 30_000)
    checks = Keyword.get(opts, :checks, %{})

    GenServer.start_link(__MODULE__, %{interval_ms: interval_ms, checks: checks}, name: __MODULE__)
  end

  @doc """
  Registers a health check.
  """
  def register_check(name, check_fun) do
    GenServer.call(__MODULE__, {:register_check, name, check_fun})
  end

  @doc """
  Gets the overall health status.
  """
  def get_health() do
    GenServer.call(__MODULE__, :get_health)
  end

  @doc """
  Gets detailed health check results.
  """
  def get_detailed_health() do
    GenServer.call(__MODULE__, :get_detailed_health)
  end

  @doc """
  Manually runs all health checks.
  """
  def run_checks() do
    GenServer.call(__MODULE__, :run_checks)
  end

  # GenServer callbacks

  @impl GenServer
  def init(%{interval_ms: interval_ms, checks: checks} = config) do
    # Schedule periodic health checks
    Process.send_after(self(), :run_health_checks, interval_ms)

    state = struct(__MODULE__, config)
    Logger.info("Health check system initialized with #{map_size(checks)} checks")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register_check, name, check_fun}, _from, state) do
    new_checks = Map.put(state.checks, name, check_fun)
    new_state = %{state | checks: new_checks}
    Logger.info("Health check registered: #{name}")
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_health, _from, state) do
    overall_status = calculate_overall_health(state.results)
    {:reply, overall_status, state}
  end

  @impl GenServer
  def handle_call(:get_detailed_health, _from, state) do
    {:reply, state.results, state}
  end

  @impl GenServer
  def handle_call(:run_checks, _from, state) do
    new_results = run_all_checks(state.checks)
    new_state = %{state | results: new_results}
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_info(:run_health_checks, state) do
    # Run health checks
    new_results = run_all_checks(state.checks)
    new_state = %{state | results: new_results}

    # Schedule next check
    Process.send_after(self(), :run_health_checks, state.interval_ms)

    {:noreply, new_state}
  end

  # Private functions

  defp run_all_checks(checks) do
    Enum.reduce(checks, %{}, fn {name, check_fun}, acc ->
      result = run_single_check(name, check_fun)
      Map.put(acc, name, result)
    end)
  end

  defp run_single_check(name, check_fun) do
    try do
      start_time = System.monotonic_time(:millisecond)
      result = check_fun.()
      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      case result do
        {:ok, status, details} ->
          %{status: status, details: details, duration_ms: duration, timestamp: DateTime.utc_now()}

        {:error, reason} ->
          %{status: :unhealthy, error: reason, duration_ms: duration, timestamp: DateTime.utc_now()}
      end
    rescue
      e ->
      Logger.error("Health check #{name} failed: #{inspect(e)}")
      %{status: :unhealthy, error: e, duration_ms: 0, timestamp: DateTime.utc_now()}
    end
  end

  defp calculate_overall_health(results) do
    if map_size(results) == 0 do
      :healthy
    else
      statuses = Map.values(results) |> Enum.map(& &1.status)

      cond do
        Enum.any?(statuses, &(&1 == :unhealthy)) -> :unhealthy
        Enum.any?(statuses, &(&1 == :degraded)) -> :degraded
        true -> :healthy
      end
    end
  end
end
