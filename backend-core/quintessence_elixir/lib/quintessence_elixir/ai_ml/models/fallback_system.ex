defmodule QuintessenceElixir.AI.ML.Models.FallbackSystem do
  @moduledoc """
  Intelligent fallback system for switching between cloud and local models.
  Provides automatic failover, performance-based switching, and user preference handling.
  """

  use GenServer
  require Logger
  alias QuintessenceElixir.AI.ML.Models.LocalModelManager
  alias QuintessenceElixir.AI.ML.Models.LocalModelConfig

  defmodule FallbackConfig do
    @moduledoc "Configuration for fallback behavior"
    defstruct [
      :enabled,
      :strategy,              # :performance, :availability, :cost, :manual
      :max_retries,
      :retry_delay,
      :performance_threshold, # ms
      :cost_threshold,        # USD per request
      :failover_timeout,      # ms
      :health_check_interval, # ms
      :preferred_providers,
      :fallback_providers,
      :cloud_providers,       # List of cloud provider modules
      :local_providers        # List of local provider types
    ]
  end

  defmodule ProviderStatus do
    @moduledoc "Status information for a provider"
    defstruct [
      :type,
      :available,
      :last_check,
      :response_time,
      :error_count,
      :success_count,
      :cost_per_request,
      :is_local,
      :performance_score
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a request with automatic fallback
  """
  def execute_with_fallback(prompt, options \\ %{}, context \\ %{}) do
    GenServer.call(__MODULE__, {:execute_with_fallback, prompt, options, context})
  end

  @doc """
  Get current provider status
  """
  def get_provider_status do
    GenServer.call(__MODULE__, :get_provider_status)
  end

  @doc """
  Manually switch to a specific provider
  """
  def switch_to_provider(provider_type) do
    GenServer.call(__MODULE__, {:switch_to_provider, provider_type})
  end

  @doc """
  Update fallback configuration
  """
  def update_config(config) do
    GenServer.call(__MODULE__, {:update_config, config})
  end

  @doc """
  Get fallback statistics
  """
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  @doc """
  Reset provider statistics
  """
  def reset_statistics do
    GenServer.call(__MODULE__, :reset_statistics)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Fallback System")

    # Default configuration
    config = %FallbackConfig{
      enabled: true,
      strategy: :performance,
      max_retries: 3,
      retry_delay: 1000,
      performance_threshold: 5000,  # 5 seconds
      cost_threshold: 0.01,         # $0.01 per request
      failover_timeout: 30000,      # 30 seconds
      health_check_interval: 60000, # 1 minute
      preferred_providers: [:ollama, :lm_studio, :openai, :anthropic],
      fallback_providers: [:ollama, :lm_studio, :vllm, :gpt4all],
      cloud_providers: [],  # To be populated with actual cloud provider modules
      local_providers: [:ollama, :lm_studio, :vllm, :jai, :text_generation_webui, :koboldai]
    }

    # Initialize provider status tracking
    provider_status = initialize_provider_status(config)

    # Start health check timer
    Process.send_after(self(), :health_check, config.health_check_interval)

    state = %{
      config: config,
      provider_status: provider_status,
      statistics: %{
        total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        fallback_count: 0,
        average_response_time: 0,
        last_fallback_time: nil
      },
      current_provider: nil
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:execute_with_fallback, prompt, options, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Update statistics
    new_stats = Map.update!(state.statistics, :total_requests, &(&1 + 1))

    # Select best provider based on strategy
    provider = select_provider(state.config, state.provider_status, context)

    # Execute with fallback logic
    result = execute_with_provider_fallback(provider, prompt, options, state.config)

    end_time = System.monotonic_time(:millisecond)
    response_time = end_time - start_time

    # Update provider status and statistics
    {updated_status, updated_stats} = update_provider_metrics(
      state.provider_status,
      provider,
      result,
      response_time,
      new_stats
    )

    new_state = %{
      state |
      provider_status: updated_status,
      statistics: updated_stats,
      current_provider: provider
    }

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_provider_status, _from, state) do
    {:reply, {:ok, state.provider_status}, state}
  end

  @impl true
  def handle_call({:switch_to_provider, provider_type}, _from, state) do
    if provider_available?(provider_type, state.provider_status) do
      Logger.info("Manually switched to provider: #{provider_type}")
      {:reply, :ok, %{state | current_provider: provider_type}}
    else
      {:reply, {:error, "Provider #{provider_type} is not available"}, state}
    end
  end

  @impl true
  def handle_call({:update_config, new_config}, _from, state) do
    updated_config = Map.merge(state.config, new_config)
    Logger.info("Updated fallback configuration")
    {:reply, :ok, %{state | config: updated_config}}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    {:reply, {:ok, state.statistics}, state}
  end

  @impl true
  def handle_call(:reset_statistics, _from, state) do
    reset_stats = %{
      total_requests: 0,
      successful_requests: 0,
      failed_requests: 0,
      fallback_count: 0,
      average_response_time: 0,
      last_fallback_time: nil
    }
    Logger.info("Reset fallback statistics")
    {:reply, :ok, %{state | statistics: reset_stats}}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform health checks on all providers
    updated_status = perform_health_checks(state.provider_status, state.config)

    # Schedule next health check
    Process.send_after(self(), :health_check, state.config.health_check_interval)

    {:noreply, %{state | provider_status: updated_status}}
  end

  # Private functions

  defp initialize_provider_status(config) do
    # Initialize status for all known providers
    all_providers = config.local_providers ++ config.cloud_providers

    Enum.reduce(all_providers, %{}, fn provider_type, acc ->
      is_local = provider_type in config.local_providers
      Map.put(acc, provider_type, %ProviderStatus{
        type: provider_type,
        available: false,  # Will be updated by health checks
        last_check: nil,
        response_time: nil,
        error_count: 0,
        success_count: 0,
        cost_per_request: if(is_local, do: 0.0, else: 0.01),  # Default costs
        is_local: is_local,
        performance_score: 0.5  # Neutral starting score
      })
    end)
  end

  defp select_provider(config, provider_status, context) do
    case config.strategy do
      :performance ->
        select_by_performance(provider_status, config)
      :availability ->
        select_by_availability(provider_status, config)
      :cost ->
        select_by_cost(provider_status, config)
      :manual ->
        config.preferred_providers
        |> Enum.find(&provider_available?(&1, provider_status))
        |> Kernel.||(List.first(config.fallback_providers))
      _ ->
        List.first(config.preferred_providers) || List.first(config.fallback_providers)
    end
  end

  defp select_by_performance(provider_status, config) do
    # Select provider with best performance score
    config.preferred_providers
    |> Enum.filter(&provider_available?(&1, provider_status))
    |> Enum.max_by(fn type ->
      status = Map.get(provider_status, type)
      status.performance_score
    end, fn -> nil end)
    |> Kernel.||(List.first(config.fallback_providers))
  end

  defp select_by_availability(provider_status, config) do
    # Select first available provider in preference order
    config.preferred_providers
    |> Enum.find(&provider_available?(&1, provider_status))
    |> Kernel.||(List.first(config.fallback_providers))
  end

  defp select_by_cost(provider_status, config) do
    # Select provider with lowest cost
    config.preferred_providers
    |> Enum.filter(&provider_available?(&1, provider_status))
    |> Enum.min_by(fn type ->
      status = Map.get(provider_status, type)
      status.cost_per_request
    end, fn -> nil end)
    |> Kernel.||(List.first(config.fallback_providers))
  end

  defp execute_with_provider_fallback(provider, prompt, options, config) do
    execute_with_retry(provider, prompt, options, config, config.max_retries)
  end

  defp execute_with_retry(_provider, _prompt, _options, _config, 0) do
    {:error, "All retry attempts exhausted"}
  end

  defp execute_with_retry(provider, prompt, options, config, retries_left) do
    case execute_on_provider(provider, prompt, options) do
      {:ok, result} ->
        {:ok, result}
      {:error, reason} ->
        Logger.warning("Provider #{provider} failed: #{reason}")

        # Try next provider in fallback list
        next_provider = get_next_fallback_provider(provider, config)
        if next_provider do
          Logger.info("Falling back to provider: #{next_provider}")
          Process.sleep(config.retry_delay)
          execute_with_retry(next_provider, prompt, options, config, retries_left - 1)
        else
          {:error, "No available fallback providers"}
        end
    end
  end

  defp execute_on_provider(provider, prompt, options) do
    # This would integrate with the actual provider execution
    # For now, simulate based on provider type
    cond do
      is_local_provider?(provider) ->
        LocalModelManager.generate_text(prompt, options)
      true ->
        # Cloud provider execution would go here
        {:error, "Cloud provider #{provider} not implemented"}
    end
  end

  defp get_next_fallback_provider(current_provider, config) do
    # Find next provider in fallback list
    index = Enum.find_index(config.fallback_providers, &(&1 == current_provider))
    if index && index < length(config.fallback_providers) - 1 do
      Enum.at(config.fallback_providers, index + 1)
    else
      nil
    end
  end

  defp is_local_provider?(provider) do
    # Check if provider is in local providers list
    local_providers = [:ollama, :lm_studio, :vllm, :jai, :text_generation_webui, :koboldai]
    provider in local_providers
  end

  defp provider_available?(provider_type, provider_status) do
    case Map.get(provider_status, provider_type) do
      nil -> false
      status -> status.available
    end
  end

  defp update_provider_metrics(provider_status, provider, result, response_time, statistics) do
    status = Map.get(provider_status, provider, %ProviderStatus{type: provider})

    updated_status = case result do
      {:ok, _} ->
        %{status |
          success_count: status.success_count + 1,
          response_time: response_time,
          performance_score: calculate_performance_score(status, response_time, true),
          last_check: DateTime.utc_now()
        }
      {:error, _} ->
        %{status |
          error_count: status.error_count + 1,
          performance_score: calculate_performance_score(status, response_time, false),
          last_check: DateTime.utc_now()
        }
    end

    updated_status = %{updated_status | available: updated_status.error_count < 5}

    # Update statistics
    updated_stats = statistics
    |> Map.update!(:successful_requests, &if(match?({:ok, _}, result), do: &1 + 1, else: &1))
    |> Map.update!(:failed_requests, &if(match?({:error, _}, result), do: &1 + 1, else: &1))
    |> Map.update!(:average_response_time, &calculate_average_response_time(&1, response_time, statistics.total_requests))

    {Map.put(provider_status, provider, updated_status), updated_stats}
  end

  defp calculate_performance_score(status, response_time, success) do
    # Simple performance scoring algorithm
    base_score = status.performance_score

    score_change = cond do
      !success -> -0.1
      response_time < 1000 -> 0.05   # Fast response
      response_time < 5000 -> 0.02   # Normal response
      true -> -0.02                  # Slow response
    end

    # Clamp between 0 and 1
    max(0.0, min(1.0, base_score + score_change))
  end

  defp calculate_average_response_time(current_avg, new_time, total_requests) do
    if total_requests <= 1 do
      new_time
    else
      (current_avg * (total_requests - 1) + new_time) / total_requests
    end
  end

  defp perform_health_checks(provider_status, config) do
    Enum.reduce(provider_status, %{}, fn {provider_type, status}, acc ->
      # Perform health check for provider
      available = perform_provider_health_check(provider_type)

      updated_status = %{
        status |
        available: available,
        last_check: DateTime.utc_now()
      }

      Map.put(acc, provider_type, updated_status)
    end)
  end

  defp perform_provider_health_check(provider_type) do
    # This would perform actual health checks
    # For now, simulate based on provider type
    case provider_type do
      :ollama ->
        # Check if Ollama is running
        case LocalModelManager.check_all_providers() do
          {:ok, status} ->
            Map.get(status, :ollama, %{available: false}).available
          _ -> false
        end
      _ ->
        # Simulate health check
        :rand.uniform() > 0.3  # 70% success rate for simulation
    end
  end
end
