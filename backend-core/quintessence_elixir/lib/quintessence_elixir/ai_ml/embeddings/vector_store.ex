defmodule QuintessenceElixir.AI.ML.Embeddings.VectorStore do
  @moduledoc """
  Vector Store for managing embeddings and performing similarity searches.
  Supports multiple indexing strategies and efficient nearest neighbor searches.
  """

  use GenServer
  require Logger

  defmodule VectorEntry do
    @moduledoc "Vector entry structure"
    defstruct [
      :id,
      :vector,
      :metadata,
      :content,
      :timestamp,
      :namespace
    ]
  end

  defmodule SearchResult do
    @moduledoc "Search result structure"
    defstruct [
      :entry,
      :score,
      :rank
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store vectors in the vector store.
  """
  def store_vectors(entries, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, "default")

    vector_entries = Enum.map(entries, fn entry ->
      %VectorEntry{
        id: Map.get(entry, :id, generate_entry_id()),
        vector: Map.get(entry, :vector),
        metadata: Map.get(entry, :metadata, %{}),
        content: Map.get(entry, :content),
        timestamp: DateTime.utc_now(),
        namespace: namespace
      }
    end)

    GenServer.call(__MODULE__, {:store_vectors, vector_entries})
  end

  @doc """
  Perform similarity search.
  """
  def similarity_search(query_vector, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    threshold = Keyword.get(opts, :threshold, 0.0)
    namespace = Keyword.get(opts, :namespace, "default")
    search_type = Keyword.get(opts, :search_type, :cosine)

    search_request = %{
      query_vector: query_vector,
      limit: limit,
      threshold: threshold,
      namespace: namespace,
      search_type: search_type
    }

    GenServer.call(__MODULE__, {:similarity_search, search_request})
  end

  @doc """
  Search by metadata filters.
  """
  def search_by_metadata(filters, opts \\ []) do
    GenServer.call(__MODULE__, {:search_by_metadata, filters, opts})
  end

  @doc """
  Delete vectors by IDs.
  """
  def delete_vectors(ids, namespace \\ "default") do
    GenServer.call(__MODULE__, {:delete_vectors, ids, namespace})
  end

  @doc """
  Get vector store statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Clear all vectors in a namespace.
  """
  def clear_namespace(namespace) do
    GenServer.call(__MODULE__, {:clear_namespace, namespace})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Vector Store")

    # Initialize vector storage by namespace
    vectors = %{}

    # Initialize indexes for faster search
    indexes = %{}

    # Initialize statistics
    stats = %{
      total_vectors: 0,
      total_namespaces: 0,
      avg_vector_dimensions: 0,
      search_operations: 0,
      avg_search_time: 0
    }

    {:ok, %{
      vectors: vectors,
      indexes: indexes,
      stats: stats
    }}
  end

  @impl true
  def handle_call({:store_vectors, entries}, _from, state) do
    try do
      {new_vectors, new_indexes, updated_stats} =
        Enum.reduce(entries, {state.vectors, state.indexes, state.stats}, fn entry, {vectors_acc, indexes_acc, stats_acc} ->
          # Store vector
          namespace_vectors = Map.get(vectors_acc, entry.namespace, %{})
          new_namespace_vectors = Map.put(namespace_vectors, entry.id, entry)
          new_vectors = Map.put(vectors_acc, entry.namespace, new_namespace_vectors)

          # Update index
          new_indexes = update_index(indexes_acc, entry)

          # Update stats
          new_stats = stats_acc
          |> update_in([:total_vectors], &(&1 + 1))
          |> update_in([:total_namespaces], &max(&1, map_size(new_vectors)))
          |> update_in([:avg_vector_dimensions], &update_average_dimensions(&1, length(entry.vector)))

          {new_vectors, new_indexes, new_stats}
        end)

      Logger.info("Stored #{length(entries)} vectors")
      {:reply, :ok, %{state | vectors: new_vectors, indexes: new_indexes, stats: updated_stats}}

    catch
      kind, reason ->
        Logger.error("Failed to store vectors: #{inspect({kind, reason})}")
        {:reply, {:error, :storage_failed}, state}
    end
  end

  @impl true
  def handle_call({:similarity_search, request}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      namespace_vectors = Map.get(state.vectors, request.namespace, %{})

      if map_size(namespace_vectors) == 0 do
        {:reply, {:ok, []}, state}
      else
        # Perform similarity search
        results = perform_similarity_search(
          request.query_vector,
          namespace_vectors,
          request.search_type,
          request.limit,
          request.threshold
        )

        end_time = System.monotonic_time(:millisecond)
        search_time = end_time - start_time

        # Update stats
        new_stats = state.stats
        |> update_in([:search_operations], &(&1 + 1))
        |> update_in([:avg_search_time], &update_average(&1, search_time))

        {:reply, {:ok, results}, %{state | stats: new_stats}}
      end

    catch
      kind, reason ->
        Logger.error("Similarity search failed: #{inspect({kind, reason})}")
        {:reply, {:error, :search_failed}, state}
    end
  end

  @impl true
  def handle_call({:search_by_metadata, filters, opts}, _from, state) do
    namespace = Keyword.get(opts, :namespace, "default")
    namespace_vectors = Map.get(state.vectors, namespace, %{})

    # Filter vectors by metadata
    filtered_entries = Enum.filter(namespace_vectors, fn {_id, entry} ->
      matches_filters?(entry.metadata, filters)
    end)
    |> Enum.map(fn {_id, entry} -> entry end)

    {:reply, {:ok, filtered_entries}, state}
  end

  @impl true
  def handle_call({:delete_vectors, ids, namespace}, _from, state) do
    namespace_vectors = Map.get(state.vectors, namespace, %{})

    new_namespace_vectors = Map.drop(namespace_vectors, ids)
    new_vectors = Map.put(state.vectors, namespace, new_namespace_vectors)

    # Update stats
    deleted_count = length(ids)
    new_stats = update_in(state.stats.total_vectors, &max(0, &1 - deleted_count))

    Logger.info("Deleted #{deleted_count} vectors from namespace #{namespace}")
    {:reply, :ok, %{state | vectors: new_vectors, stats: new_stats}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    detailed_stats = Map.merge(state.stats, %{
      namespaces: Map.keys(state.vectors),
      vectors_per_namespace: Enum.map(state.vectors, fn {ns, vectors} ->
        {ns, map_size(vectors)}
      end) |> Map.new()
    })
    {:reply, detailed_stats, state}
  end

  @impl true
  def handle_call({:clear_namespace, namespace}, _from, state) do
    vectors_in_namespace = map_size(Map.get(state.vectors, namespace, %{}))

    new_vectors = Map.delete(state.vectors, namespace)
    new_indexes = Map.delete(state.indexes, namespace)

    # Update stats
    new_stats = update_in(state.stats.total_vectors, &max(0, &1 - vectors_in_namespace))

    Logger.info("Cleared namespace #{namespace} (#{vectors_in_namespace} vectors)")
    {:reply, :ok, %{state | vectors: new_vectors, indexes: new_indexes, stats: new_stats}}
  end

  # Private functions

  defp perform_similarity_search(query_vector, namespace_vectors, search_type, limit, threshold) do
    # Calculate similarities for all vectors
    similarities = Enum.map(namespace_vectors, fn {id, entry} ->
      score = case search_type do
        :cosine -> cosine_similarity(query_vector, entry.vector)
        :euclidean -> euclidean_similarity(query_vector, entry.vector)
        :dot_product -> dot_product_similarity(query_vector, entry.vector)
        _ -> cosine_similarity(query_vector, entry.vector)
      end

      {id, score, entry}
    end)

    # Filter by threshold and sort by score
    filtered_similarities = Enum.filter(similarities, fn {_id, score, _entry} ->
      score >= threshold
    end)

    # Sort by score (descending for similarity)
    sorted_similarities = Enum.sort_by(filtered_similarities, fn {_id, score, _entry} ->
      -score
    end)

    # Take top results and format
    top_results = Enum.take(sorted_similarities, limit)

    Enum.with_index(top_results, 1)
    |> Enum.map(fn {{_id, score, entry}, rank} ->
      %SearchResult{
        entry: entry,
        score: score,
        rank: rank
      }
    end)
  end

  defp cosine_similarity(vec1, vec2) do
    dot_product = Enum.zip(vec1, vec2)
    |> Enum.reduce(0, fn {a, b}, acc -> acc + a * b end)

    norm1 = :math.sqrt(Enum.reduce(vec1, 0, fn x, acc -> acc + x * x end))
    norm2 = :math.sqrt(Enum.reduce(vec2, 0, fn x, acc -> acc + x * x end))

    if norm1 > 0 and norm2 > 0 do
      dot_product / (norm1 * norm2)
    else
      0.0
    end
  end

  defp euclidean_similarity(vec1, vec2) do
    # Convert distance to similarity (higher values = more similar)
    distance = Enum.zip(vec1, vec2)
    |> Enum.reduce(0, fn {a, b}, acc ->
      diff = a - b
      acc + diff * diff
    end)
    |> :math.sqrt()

    # Convert to similarity score (0-1, where 1 is most similar)
    1.0 / (1.0 + distance)
  end

  defp dot_product_similarity(vec1, vec2) do
    Enum.zip(vec1, vec2)
    |> Enum.reduce(0, fn {a, b}, acc -> acc + a * b end)
  end

  defp update_index(indexes, entry) do
    # Simple indexing strategy - in production, you might use
    # more sophisticated indexing like HNSW, IVF, etc.
    namespace_index = Map.get(indexes, entry.namespace, %{})
    new_namespace_index = Map.put(namespace_index, entry.id, entry.vector)
    Map.put(indexes, entry.namespace, new_namespace_index)
  end

  defp matches_filters?(metadata, filters) do
    Enum.all?(filters, fn {key, value} ->
      Map.get(metadata, key) == value
    end)
  end

  defp update_average_dimensions(current_avg, new_dimensions) do
    if current_avg == 0 do
      new_dimensions
    else
      round((current_avg + new_dimensions) / 2)
    end
  end

  defp update_average(current_avg, new_value) do
    if current_avg == 0 do
      new_value
    else
      (current_avg + new_value) / 2
    end
  end

  defp generate_entry_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end
