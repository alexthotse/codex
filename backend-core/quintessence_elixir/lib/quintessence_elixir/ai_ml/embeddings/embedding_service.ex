defmodule QuintessenceElixir.AI.ML.Embeddings.EmbeddingService do
  @moduledoc """
  Embedding Service for generating text embeddings and managing
  embedding models with caching and batch processing capabilities.
  """

  use GenServer
  require Logger

  defmodule EmbeddingRequest do
    @moduledoc "Embedding request structure"
    defstruct [
      :id,
      :texts,
      :model_name,
      :batch_size,
      :normalize,
      :callback,
      :timeout,
      :submitted_at
    ]
  end

  defmodule EmbeddingResult do
    @moduledoc "Embedding result structure"
    defstruct [
      :request_id,
      :embeddings,
      :model_name,
      :texts_count,
      :dimensions,
      :processing_time,
      :metadata,
      :completed_at
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate embeddings for text.
  """
  def embed(text, model_name \\ "text-embedding-ada-002", opts \\ []) do
    texts = if is_list(text), do: text, else: [text]

    request = %EmbeddingRequest{
      id: generate_request_id(),
      texts: texts,
      model_name: model_name,
      batch_size: Keyword.get(opts, :batch_size, 10),
      normalize: Keyword.get(opts, :normalize, true),
      callback: Keyword.get(opts, :callback),
      timeout: Keyword.get(opts, :timeout, 60_000),
      submitted_at: DateTime.utc_now()
    }

    GenServer.call(__MODULE__, {:embed, request}, request.timeout)
  end

  @doc """
  Generate embeddings for multiple texts in batches.
  """
  def embed_batch(texts, model_name \\ "text-embedding-ada-002", opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 10)
    text_batches = Enum.chunk_every(texts, batch_size)

    # Process batches concurrently
    results = Task.async_stream(text_batches, fn batch ->
      embed(batch, model_name, opts)
    end, max_concurrency: 3)
    |> Enum.map(fn
      {:ok, {:ok, result}} -> result
      {:ok, {:error, error}} -> {:error, error}
      {:exit, reason} -> {:error, reason}
    end)

    # Combine results
    case Enum.split_with(results, &match?(%EmbeddingResult{}, &1)) do
      {successes, []} ->
        # All successful
        combined_embeddings = Enum.flat_map(successes, & &1.embeddings)
        first_result = List.first(successes)

        {:ok, %EmbeddingResult{
          first_result |
          embeddings: combined_embeddings,
          texts_count: length(texts)
        }}

      {_, errors} ->
        # Some errors occurred
        {:error, {:batch_embedding_failed, errors}}
    end
  end

  @doc """
  Get supported embedding models.
  """
  def get_supported_models do
    GenServer.call(__MODULE__, :get_supported_models)
  end

  @doc """
  Get embedding cache statistics.
  """
  def get_cache_stats do
    GenServer.call(__MODULE__, :get_cache_stats)
  end

  @doc """
  Clear embedding cache.
  """
  def clear_cache do
    GenServer.call(__MODULE__, :clear_cache)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Embedding Service")

    # Initialize embedding cache
    cache = %{}

    # Initialize supported models
    supported_models = %{
      "text-embedding-ada-002" => %{dimensions: 1536, max_tokens: 8192, provider: :openai},
      "text-embedding-3-small" => %{dimensions: 1536, max_tokens: 8192, provider: :openai},
      "text-embedding-3-large" => %{dimensions: 3072, max_tokens: 8192, provider: :openai},
      "all-MiniLM-L6-v2" => %{dimensions: 384, max_tokens: 512, provider: :huggingface},
      "paraphrase-MiniLM-L6-v2" => %{dimensions: 384, max_tokens: 512, provider: :huggingface}
    }

    # Initialize processing stats
    stats = %{
      total_requests: 0,
      cache_hits: 0,
      cache_misses: 0,
      avg_processing_time: 0,
      total_texts_embedded: 0
    }

    {:ok, %{
      cache: cache,
      supported_models: supported_models,
      active_requests: %{},
      stats: stats
    }}
  end

  @impl true
  def handle_call({:embed, request}, from, state) do
    # Check cache first
    cache_key = generate_cache_key(request.texts, request.model_name)

    case Map.get(state.cache, cache_key) do
      nil ->
        # Cache miss - process request
        process_embedding_request(request, from, state)

      cached_result ->
        # Cache hit
        new_stats = update_in(state.stats, [:cache_hits], &(&1 + 1))
        {:reply, {:ok, cached_result}, %{state | stats: new_stats}}
    end
  end

  @impl true
  def handle_call(:get_supported_models, _from, state) do
    {:reply, state.supported_models, state}
  end

  @impl true
  def handle_call(:get_cache_stats, _from, state) do
    cache_stats = %{
      cache_size: map_size(state.cache),
      cache_memory_usage: estimate_cache_memory_usage(state.cache),
      hit_rate: calculate_hit_rate(state.stats)
    }
    {:reply, cache_stats, state}
  end

  @impl true
  def handle_call(:clear_cache, _from, state) do
    Logger.info("Clearing embedding cache")
    {:reply, :ok, %{state | cache: %{}}}
  end

  @impl true
  def handle_info({:embedding_completed, request_id, result}, state) do
    case Map.get(state.active_requests, request_id) do
      %{caller: caller, cache_key: cache_key} ->
        # Cache the result
        new_cache = Map.put(state.cache, cache_key, result)

        # Reply to caller
        GenServer.reply(caller, {:ok, result})

        # Clean up and update stats
        new_active_requests = Map.delete(state.active_requests, request_id)
        new_stats = state.stats
        |> update_in([:total_requests], &(&1 + 1))
        |> update_in([:cache_misses], &(&1 + 1))
        |> update_in([:total_texts_embedded], &(&1 + result.texts_count))
        |> update_in([:avg_processing_time], &update_average(&1, result.processing_time))

        {:noreply, %{
          state |
          cache: new_cache,
          active_requests: new_active_requests,
          stats: new_stats
        }}

      nil ->
        Logger.warning("Received completion for unknown request: #{request_id}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:embedding_failed, request_id, error}, state) do
    case Map.get(state.active_requests, request_id) do
      %{caller: caller} ->
        # Reply to caller with error
        GenServer.reply(caller, {:error, error})

        # Clean up
        new_active_requests = Map.delete(state.active_requests, request_id)

        {:noreply, %{state | active_requests: new_active_requests}}

      nil ->
        Logger.warning("Received failure for unknown request: #{request_id}")
        {:noreply, state}
    end
  end

  # Private functions

  defp process_embedding_request(request, caller, state) do
    # Validate model
    case Map.get(state.supported_models, request.model_name) do
      nil ->
        {:reply, {:error, :unsupported_model}, state}

      model_info ->
        # Start processing asynchronously
        pid = spawn_link(fn ->
          do_generate_embeddings(request, model_info)
        end)

        cache_key = generate_cache_key(request.texts, request.model_name)
        active_request = %{
          caller: caller,
          cache_key: cache_key,
          pid: pid
        }

        new_active_requests = Map.put(state.active_requests, request.id, active_request)

        {:noreply, %{state | active_requests: new_active_requests}}
    end
  end

  defp do_generate_embeddings(request, model_info) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Process texts in batches
      embeddings = case model_info.provider do
        :openai ->
          generate_openai_embeddings(request.texts, request.model_name, model_info)

        :huggingface ->
          generate_huggingface_embeddings(request.texts, request.model_name, model_info)

        _ ->
          generate_mock_embeddings(request.texts, model_info.dimensions)
      end

      # Normalize if requested
      final_embeddings = if request.normalize do
        Enum.map(embeddings, &normalize_vector/1)
      else
        embeddings
      end

      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      result = %EmbeddingResult{
        request_id: request.id,
        embeddings: final_embeddings,
        model_name: request.model_name,
        texts_count: length(request.texts),
        dimensions: model_info.dimensions,
        processing_time: processing_time,
        metadata: %{
          normalized: request.normalize,
          batch_size: request.batch_size,
          provider: model_info.provider
        },
        completed_at: DateTime.utc_now()
      }

      send(__MODULE__, {:embedding_completed, request.id, result})

    catch
      kind, reason ->
        Logger.error("Embedding generation failed: #{inspect({kind, reason})}")
        send(__MODULE__, {:embedding_failed, request.id, {:embedding_error, {kind, reason}}})
    end
  end

  defp generate_openai_embeddings(texts, model_name, _model_info) do
    # Placeholder for OpenAI API call
    # In real implementation, this would call the OpenAI Embeddings API

    Enum.map(texts, fn _text ->
      # Generate mock embeddings
      for _ <- 1..1536, do: :rand.uniform() - 0.5
    end)
  end

  defp generate_huggingface_embeddings(texts, model_name, model_info) do
    # Placeholder for HuggingFace model inference
    # In real implementation, this would use Bumblebee for local inference

    Enum.map(texts, fn _text ->
      # Generate mock embeddings
      for _ <- 1..model_info.dimensions, do: :rand.uniform() - 0.5
    end)
  end

  defp generate_mock_embeddings(texts, dimensions) do
    # Generate mock embeddings for testing
    Enum.map(texts, fn _text ->
      for _ <- 1..dimensions, do: :rand.uniform() - 0.5
    end)
  end

  defp normalize_vector(vector) do
    # L2 normalization
    norm = :math.sqrt(Enum.reduce(vector, 0, fn x, acc -> acc + x * x end))

    if norm > 0 do
      Enum.map(vector, &(&1 / norm))
    else
      vector
    end
  end

  defp generate_cache_key(texts, model_name) do
    # Generate a cache key based on texts content and model
    text_hash = :crypto.hash(:sha256, Enum.join(texts, ""))
    |> Base.encode16(case: :lower)

    "#{model_name}:#{text_hash}"
  end

  defp estimate_cache_memory_usage(cache) do
    # Rough estimate: assume each embedding takes ~4KB
    map_size(cache) * 4096
  end

  defp calculate_hit_rate(stats) do
    total = stats.cache_hits + stats.cache_misses
    if total > 0 do
      stats.cache_hits / total
    else
      0.0
    end
  end

  defp update_average(current_avg, new_value) do
    if current_avg == 0 do
      new_value
    else
      (current_avg + new_value) / 2
    end
  end

  defp generate_request_id do
    :crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower)
  end
end
