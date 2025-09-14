defmodule QuintessenceElixir.AI.ML.Models.ModelCache do
  @moduledoc """
  Model Cache for managing loaded AI models in memory.
  Provides LRU caching, memory management, and automatic cleanup.
  """

  use GenServer
  require Logger

  @max_cache_size 10  # Maximum number of models to keep in cache
  @cleanup_interval 300_000  # 5 minutes

  defmodule CacheEntry do
    @moduledoc "Cache entry structure"
    defstruct [
      :model_name,
      :model,
      :framework,
      :loaded_at,
      :last_accessed,
      :access_count,
      :memory_usage,
      :ttl
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Load and cache a model.
  """
  def load_model(model_name, opts \\ []) do
    GenServer.call(__MODULE__, {:load_model, model_name, opts}, :infinity)
  end

  @doc """
  Get a cached model.
  """
  def get_model(model_name) do
    GenServer.call(__MODULE__, {:get_model, model_name})
  end

  @doc """
  Check if model is cached.
  """
  def is_cached?(model_name) do
    GenServer.call(__MODULE__, {:is_cached, model_name})
  end

  @doc """
  Unload a model from cache.
  """
  def unload_model(model_name) do
    GenServer.call(__MODULE__, {:unload_model, model_name})
  end

  @doc """
  Get cache statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Clear all cached models.
  """
  def clear_cache do
    GenServer.call(__MODULE__, :clear_cache)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Model Cache")

    # Initialize cache as a map
    cache = %{}

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, %{cache: cache, access_order: []}}
  end

  @impl true
  def handle_call({:load_model, model_name, opts}, _from, state) do
    case Map.get(state.cache, model_name) do
      nil ->
        # Model not in cache, load it
        case do_load_model(model_name, opts) do
          {:ok, model, memory_usage} ->
            entry = %CacheEntry{
              model_name: model_name,
              model: model,
              framework: detect_framework(model_name),
              loaded_at: DateTime.utc_now(),
              last_accessed: DateTime.utc_now(),
              access_count: 1,
              memory_usage: memory_usage,
              ttl: Keyword.get(opts, :ttl, 3600)  # 1 hour default
            }

            new_cache = Map.put(state.cache, model_name, entry)
            new_access_order = [model_name | state.access_order] |> Enum.uniq()

            # Evict if cache is full
            {final_cache, final_access_order} = evict_if_needed(new_cache, new_access_order)

            Logger.info("Loaded and cached model: #{model_name}")
            {:reply, {:ok, model}, %{state | cache: final_cache, access_order: final_access_order}}

          {:error, reason} ->
            Logger.error("Failed to load model #{model_name}: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      entry ->
        # Model already in cache, update access info
        updated_entry = %{
          entry |
          last_accessed: DateTime.utc_now(),
          access_count: entry.access_count + 1
        }

        new_cache = Map.put(state.cache, model_name, updated_entry)
        new_access_order = [model_name | state.access_order] |> Enum.uniq()

        {:reply, {:ok, entry.model}, %{state | cache: new_cache, access_order: new_access_order}}
    end
  end

  @impl true
  def handle_call({:get_model, model_name}, _from, state) do
    case Map.get(state.cache, model_name) do
      nil ->
        {:reply, {:error, :not_cached}, state}
      entry ->
        # Update access info
        updated_entry = %{
          entry |
          last_accessed: DateTime.utc_now(),
          access_count: entry.access_count + 1
        }

        new_cache = Map.put(state.cache, model_name, updated_entry)
        new_access_order = [model_name | state.access_order] |> Enum.uniq()

        {:reply, {:ok, entry.model}, %{state | cache: new_cache, access_order: new_access_order}}
    end
  end

  @impl true
  def handle_call({:is_cached, model_name}, _from, state) do
    {:reply, Map.has_key?(state.cache, model_name), state}
  end

  @impl true
  def handle_call({:unload_model, model_name}, _from, state) do
    case Map.get(state.cache, model_name) do
      nil ->
        {:reply, {:error, :not_cached}, state}
      _entry ->
        new_cache = Map.delete(state.cache, model_name)
        new_access_order = List.delete(state.access_order, model_name)

        Logger.info("Unloaded model from cache: #{model_name}")
        {:reply, :ok, %{state | cache: new_cache, access_order: new_access_order}}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      total_models: map_size(state.cache),
      max_cache_size: @max_cache_size,
      total_memory_usage: calculate_total_memory(state.cache),
      access_order: state.access_order,
      models: Enum.map(state.cache, fn {name, entry} ->
        %{
          name: name,
          loaded_at: entry.loaded_at,
          last_accessed: entry.last_accessed,
          access_count: entry.access_count,
          memory_usage: entry.memory_usage
        }
      end)
    }
    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear_cache, _from, state) do
    Logger.info("Clearing model cache")
    {:reply, :ok, %{cache: %{}, access_order: []}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    {new_cache, new_access_order} = perform_cleanup(state.cache, state.access_order)
    schedule_cleanup()
    {:noreply, %{state | cache: new_cache, access_order: new_access_order}}
  end

  # Private functions

  defp do_load_model(model_name, opts) do
    # Get model info from registry
    case QuintessenceElixir.AI.ML.Models.ModelRegistry.get_model(model_name) do
      {:ok, model_info} ->
        case model_info.framework do
          :openai ->
            # For OpenAI models, we don't actually load them locally
            # Just return a placeholder
            {:ok, %{type: :openai, name: model_name}, 0}

          :huggingface ->
            # Load HuggingFace model using Bumblebee
            load_huggingface_model(model_name, opts)

          :axon ->
            # Load Axon model
            load_axon_model(model_name, opts)

          _ ->
            {:error, :unsupported_framework}
        end

      {:error, :model_not_found} ->
        {:error, :model_not_found}
    end
  end

  defp load_huggingface_model(model_name, _opts) do
    try do
      # This is a placeholder - actual implementation would use Bumblebee
      # {:ok, model} = Bumblebee.load_model({:hf, model_name})
      # {:ok, tokenizer} = Bumblebee.load_tokenizer({:hf, model_name})

      # Simulate memory usage calculation
      memory_usage = 100_000_000  # 100MB placeholder

      {:ok, %{type: :huggingface, name: model_name}, memory_usage}
    catch
      kind, reason ->
        Logger.error("Failed to load HuggingFace model #{model_name}: #{inspect({kind, reason})}")
        {:error, :load_failed}
    end
  end

  defp load_axon_model(model_name, _opts) do
    try do
      # This is a placeholder - actual implementation would load Axon model
      # model = Axon.Model.load(model_name)

      memory_usage = 50_000_000  # 50MB placeholder
      {:ok, %{type: :axon, name: model_name}, memory_usage}
    catch
      kind, reason ->
        Logger.error("Failed to load Axon model #{model_name}: #{inspect({kind, reason})}")
        {:error, :load_failed}
    end
  end

  defp detect_framework(model_name) do
    cond do
      String.starts_with?(model_name, "gpt") -> :openai
      String.contains?(model_name, "llama") or String.contains?(model_name, "bert") -> :huggingface
      true -> :unknown
    end
  end

  defp evict_if_needed(cache, access_order) when map_size(cache) > @max_cache_size do
    # Remove least recently used model
    [oldest | rest] = Enum.reverse(access_order)
    new_cache = Map.delete(cache, oldest)
    {new_cache, rest}
  end

  defp evict_if_needed(cache, access_order), do: {cache, access_order}

  defp perform_cleanup(cache, access_order) do
    now = DateTime.utc_now()

    # Remove expired models
    {new_cache, new_access_order} =
      Enum.reduce(cache, {cache, access_order}, fn {name, entry}, {acc_cache, acc_order} ->
        if DateTime.diff(now, entry.loaded_at) > entry.ttl do
          Logger.info("Evicting expired model: #{name}")
          {Map.delete(acc_cache, name), List.delete(acc_order, name)}
        else
          {acc_cache, acc_order}
        end
      end)

    {new_cache, new_access_order}
  end

  defp calculate_total_memory(cache) do
    Enum.reduce(cache, 0, fn {_name, entry}, acc ->
      acc + entry.memory_usage
    end)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
