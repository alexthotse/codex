defmodule QuintessenceElixir.Infrastructure.CircuitBreaker do
  @moduledoc """
  Circuit breaker implementation for fault tolerance and resilience.
  """

  use GenServer
  require Logger

  @type state :: :closed | :open | :half_open
  @type failure_count :: non_neg_integer()
  @type last_failure_time :: DateTime.t() | nil

  defstruct state: :closed,
            failure_count: 0,
            last_failure_time: nil,
            failure_threshold: 5,
            timeout_ms: 60_000,
            success_count: 0,
            success_threshold: 3

  @doc """
  Starts a circuit breaker.
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    failure_threshold = Keyword.get(opts, :failure_threshold, 5)
    timeout_ms = Keyword.get(opts, :timeout_ms, 60_000)
    success_threshold = Keyword.get(opts, :success_threshold, 3)

    GenServer.start_link(__MODULE__, %{
      failure_threshold: failure_threshold,
      timeout_ms: timeout_ms,
      success_threshold: success_threshold
    }, name: name)
  end

  @doc """
  Executes a function with circuit breaker protection.
  """
  def execute(circuit_breaker, fun) do
    GenServer.call(circuit_breaker, {:execute, fun})
  end

  @doc """
  Gets the current state of the circuit breaker.
  """
  def get_state(circuit_breaker) do
    GenServer.call(circuit_breaker, :get_state)
  end

  # GenServer callbacks

  @impl GenServer
  def init(config) do
    state = struct(__MODULE__, config)
    Logger.info("Circuit breaker initialized with state: #{state.state}")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:execute, fun}, _from, %{state: :open} = circuit_breaker) do
    # Check if we should transition to half-open
    if should_attempt_reset?(circuit_breaker) do
      Logger.info("Circuit breaker transitioning to half-open")
      updated_breaker = %{circuit_breaker | state: :half_open}

      try do
        result = fun.()
        # Success in half-open state
        new_breaker = handle_success(updated_breaker)
        {:reply, {:ok, result}, new_breaker}
      rescue
        e ->
        # Failure in half-open state
        new_breaker = handle_failure(updated_breaker)
        {:reply, {:error, {:circuit_open, e}}, new_breaker}
      end
    else
      {:reply, {:error, :circuit_open}, circuit_breaker}
    end
  end

  @impl GenServer
  def handle_call({:execute, fun}, _from, %{state: state} = circuit_breaker) when state in [:closed, :half_open] do
    try do
      result = fun.()
      new_breaker = handle_success(circuit_breaker)
      {:reply, {:ok, result}, new_breaker}
    rescue
      e ->
      new_breaker = handle_failure(circuit_breaker)
      {:reply, {:error, {:circuit_failure, e}}, new_breaker}
    end
  end

  @impl GenServer
  def handle_call(:get_state, _from, circuit_breaker) do
    {:reply, circuit_breaker.state, circuit_breaker}
  end

  # Private functions

  defp handle_success(%{state: :half_open, success_count: count, success_threshold: threshold} = circuit_breaker) do
    new_count = count + 1
    if new_count >= threshold do
      Logger.info("Circuit breaker reset to closed")
      %{circuit_breaker | state: :closed, success_count: 0, failure_count: 0}
    else
      %{circuit_breaker | success_count: new_count}
    end
  end

  defp handle_success(circuit_breaker) do
    %{circuit_breaker | success_count: 0}
  end

  defp handle_failure(circuit_breaker) do
    new_failure_count = circuit_breaker.failure_count + 1
    new_last_failure_time = DateTime.utc_now()

    if new_failure_count >= circuit_breaker.failure_threshold do
      Logger.warning("Circuit breaker opened due to #{new_failure_count} failures")
      %{circuit_breaker |
        state: :open,
        failure_count: new_failure_count,
        last_failure_time: new_last_failure_time,
        success_count: 0}
    else
      %{circuit_breaker |
        failure_count: new_failure_count,
        last_failure_time: new_last_failure_time}
    end
  end

  defp should_attempt_reset?(%{last_failure_time: nil}), do: true

  defp should_attempt_reset?(circuit_breaker) do
    elapsed_ms = DateTime.diff(DateTime.utc_now(), circuit_breaker.last_failure_time, :millisecond)
    elapsed_ms >= circuit_breaker.timeout_ms
  end
end
