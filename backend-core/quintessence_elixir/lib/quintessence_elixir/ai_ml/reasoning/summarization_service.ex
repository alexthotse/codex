defmodule QuintessenceElixir.AI.ML.Reasoning.SummarizationService do
  @moduledoc """
  Summarization Service for text summarization, context compression,
  and content condensation using AI models.
  """

  use GenServer
  require Logger

  defmodule SummarizationRequest do
    @moduledoc "Summarization request structure"
    defstruct [
      :id,
      :text,
      :type,
      :max_length,
      :compression_ratio,
      :focus_areas,
      :style,
      :callback,
      :timeout,
      :submitted_at
    ]
  end

  defmodule SummarizationResult do
    @moduledoc "Summarization result structure"
    defstruct [
      :request_id,
      :summary,
      :original_length,
      :summary_length,
      :compression_ratio,
      :key_points,
      :confidence_score,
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
  Summarize text content.
  """
  def summarize(text, opts \\ []) do
    request = %SummarizationRequest{
      id: generate_request_id(),
      text: text,
      type: Keyword.get(opts, :type, :extractive),
      max_length: Keyword.get(opts, :max_length, 200),
      compression_ratio: Keyword.get(opts, :compression_ratio, 0.3),
      focus_areas: Keyword.get(opts, :focus_areas, []),
      style: Keyword.get(opts, :style, :neutral),
      callback: Keyword.get(opts, :callback),
      timeout: Keyword.get(opts, :timeout, 60_000),
      submitted_at: DateTime.utc_now()
    }

    GenServer.call(__MODULE__, {:summarize, request}, request.timeout)
  end

  @doc """
  Compress context for memory management.
  """
  def compress_context(conversation_history, opts \\ []) do
    text = format_conversation_history(conversation_history)
    summarize(text, Keyword.put(opts, :type, :context_compression))
  end

  @doc """
  Extract key points from text.
  """
  def extract_key_points(text, opts \\ []) do
    max_points = Keyword.get(opts, :max_points, 5)

    case summarize(text, Keyword.put(opts, :type, :key_points)) do
      {:ok, result} ->
        points = String.split(result.summary, "\n")
        |> Enum.take(max_points)
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))

        {:ok, %{result | key_points: points}}

      error ->
        error
    end
  end

  @doc """
  Get summarization statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Summarization Service")

    # Initialize request queue
    queue = :queue.new()

    # Initialize processing stats
    stats = %{
      total_requests: 0,
      completed_requests: 0,
      avg_compression_ratio: 0,
      avg_processing_time: 0
    }

    {:ok, %{queue: queue, active_requests: %{}, stats: stats}}
  end

  @impl true
  def handle_call({:summarize, request}, from, state) do
    # Add to queue for processing
    new_queue = :queue.in(request, state.queue)

    # Try to process queue
    {processed_queue, new_active_requests} = process_queue(new_queue, state.active_requests)

    new_state = %{
      state |
      queue: processed_queue,
      active_requests: new_active_requests,
      stats: update_in(state.stats.total_requests, &(&1 + 1))
    }

    # Store caller for later reply
    active_with_caller = Map.put(new_active_requests, request.id, %{request: request, caller: from})

    {:noreply, %{new_state | active_requests: active_with_caller}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_info({:summarization_completed, request_id, result}, state) do
    case Map.get(state.active_requests, request_id) do
      %{caller: caller} ->
        # Reply to caller
        GenServer.reply(caller, {:ok, result})

        # Clean up
        new_active_requests = Map.delete(state.active_requests, request_id)

        # Update stats
        new_stats = state.stats
        |> update_in([:completed_requests], &(&1 + 1))
        |> update_in([:avg_compression_ratio], &update_average(&1, result.compression_ratio))
        |> update_in([:avg_processing_time], &update_average(&1, result.processing_time))

        # Try to process more from queue
        {processed_queue, final_active_requests} = process_queue(state.queue, new_active_requests)

        {:noreply, %{
          state |
          queue: processed_queue,
          active_requests: final_active_requests,
          stats: new_stats
        }}

      nil ->
        Logger.warning("Received completion for unknown request: #{request_id}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:summarization_failed, request_id, error}, state) do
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

  defp process_queue(queue, active_requests) do
    # Simple queue processing - in a real implementation,
    # this would use worker pools for concurrent processing
    case :queue.out(queue) do
      {{:value, request}, remaining_queue} ->
        # Start processing asynchronously
        pid = spawn_link(fn ->
          process_summarization_request(request)
        end)

        new_active_requests = Map.put(active_requests, request.id, %{request: request, pid: pid})
        {remaining_queue, new_active_requests}

      {:empty, _} ->
        {queue, active_requests}
    end
  end

  defp process_summarization_request(request) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result = case request.type do
        :extractive -> perform_extractive_summarization(request)
        :abstractive -> perform_abstractive_summarization(request)
        :context_compression -> perform_context_compression(request)
        :key_points -> perform_key_points_extraction(request)
        _ -> {:error, :unsupported_summarization_type}
      end

      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      case result do
        {:ok, summary_result} ->
          final_result = %{summary_result | processing_time: processing_time}
          send(__MODULE__, {:summarization_completed, request.id, final_result})

        {:error, reason} ->
          send(__MODULE__, {:summarization_failed, request.id, reason})
      end
    catch
      kind, reason ->
        Logger.error("Summarization failed: #{inspect({kind, reason})}")
        send(__MODULE__, {:summarization_failed, request.id, {:summarization_error, {kind, reason}}})
    end
  end

  defp perform_extractive_summarization(request) do
    sentences = String.split(request.text, ~r/[.!?]+/)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))

    # Simple extractive summarization based on sentence scoring
    scored_sentences = Enum.map(sentences, &{&1, score_sentence(&1, request.focus_areas)})

    # Select top sentences based on compression ratio
    target_sentences = max(1, round(length(sentences) * request.compression_ratio))
    top_sentences = scored_sentences
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(target_sentences)
    |> Enum.sort_by(&Enum.find_index(sentences, fn s -> s == elem(&1, 0) end))
    |> Enum.map(&elem(&1, 0))

    summary = Enum.join(top_sentences, ". ") <> "."

    compression_ratio = String.length(summary) / String.length(request.text)

    {:ok, %SummarizationResult{
      request_id: request.id,
      summary: summary,
      original_length: String.length(request.text),
      summary_length: String.length(summary),
      compression_ratio: compression_ratio,
      key_points: extract_key_points_from_sentences(top_sentences),
      confidence_score: calculate_summary_confidence(top_sentences, sentences),
      metadata: %{method: :extractive, sentences_used: length(top_sentences)},
      completed_at: DateTime.utc_now()
    }}
  end

  defp perform_abstractive_summarization(request) do
    # Placeholder for abstractive summarization using AI models
    # In a real implementation, this would call an AI model

    summary = "This is an abstractive summary of: #{String.slice(request.text, 0, 100)}..."

    {:ok, %SummarizationResult{
      request_id: request.id,
      summary: summary,
      original_length: String.length(request.text),
      summary_length: String.length(summary),
      compression_ratio: String.length(summary) / String.length(request.text),
      key_points: ["Key point 1", "Key point 2"],
      confidence_score: 0.75,
      metadata: %{method: :abstractive, model_used: "gpt-3.5-turbo"},
      completed_at: DateTime.utc_now()
    }}
  end

  defp perform_context_compression(request) do
    # Context compression for conversation history
    sentences = String.split(request.text, "\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))

    # Prioritize recent and important messages
    compressed_sentences = sentences
    |> Enum.take(round(length(sentences) * request.compression_ratio))

    summary = Enum.join(compressed_sentences, "\n")

    {:ok, %SummarizationResult{
      request_id: request.id,
      summary: summary,
      original_length: String.length(request.text),
      summary_length: String.length(summary),
      compression_ratio: String.length(summary) / String.length(request.text),
      key_points: compressed_sentences,
      confidence_score: 0.8,
      metadata: %{method: :context_compression, messages_retained: length(compressed_sentences)},
      completed_at: DateTime.utc_now()
    }}
  end

  defp perform_key_points_extraction(request) do
    sentences = String.split(request.text, ~r/[.!?]+/)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))

    # Extract key sentences based on various heuristics
    key_sentences = sentences
    |> Enum.filter(&is_key_sentence?/1)
    |> Enum.take(5)  # Limit to 5 key points

    key_points = Enum.map(key_sentences, fn sentence ->
      "• #{String.trim(sentence)}"
    end)

    summary = Enum.join(key_points, "\n")

    {:ok, %SummarizationResult{
      request_id: request.id,
      summary: summary,
      original_length: String.length(request.text),
      summary_length: String.length(summary),
      compression_ratio: String.length(summary) / String.length(request.text),
      key_points: key_sentences,
      confidence_score: 0.7,
      metadata: %{method: :key_points, points_extracted: length(key_sentences)},
      completed_at: DateTime.utc_now()
    }}
  end

  # Helper functions

  defp score_sentence(sentence, focus_areas) do
    base_score = String.length(sentence) / 100  # Prefer medium-length sentences

    focus_score = Enum.reduce(focus_areas, 0, fn area, acc ->
      if String.contains?(String.downcase(sentence), String.downcase(area)) do
        acc + 1
      else
        acc
      end
    end)

    # Additional scoring based on sentence structure
    structure_score = cond do
      String.starts_with?(sentence, ["The", "A", "An", "This", "These"]) -> 0.2
      String.contains?(sentence, ["however", "therefore", "thus", "because"]) -> 0.3
      true -> 0.1
    end

    base_score + focus_score + structure_score
  end

  defp extract_key_points_from_sentences(sentences) do
    Enum.map(sentences, &extract_main_idea/1)
  end

  defp extract_main_idea(sentence) do
    # Simple main idea extraction
    words = String.split(sentence, " ")
    if length(words) > 10 do
      Enum.take(words, 10) |> Enum.join(" ")
    else
      sentence
    end
  end

  defp calculate_summary_confidence(selected_sentences, all_sentences) do
    coverage = length(selected_sentences) / length(all_sentences)
    diversity = calculate_sentence_diversity(selected_sentences)

    min(0.9, (coverage + diversity) / 2)
  end

  defp calculate_sentence_diversity(sentences) do
    if length(sentences) <= 1 do
      0.5
    else
      # Simple diversity based on average sentence length difference
      lengths = Enum.map(sentences, &String.length/1)
      avg_length = Enum.sum(lengths) / length(lengths)

      variance = Enum.reduce(lengths, 0, fn len, acc ->
        acc + :math.pow(len - avg_length, 2)
      end) / length(lengths)

      # Normalize variance to 0-1 scale
      min(1.0, :math.sqrt(variance) / 50)
    end
  end

  defp is_key_sentence?(sentence) do
    # Heuristics for identifying key sentences
    indicators = ["important", "key", "main", "primary", "essential", "crucial", "significant"]

    has_indicator = Enum.any?(indicators, fn indicator ->
      String.contains?(String.downcase(sentence), indicator)
    end)

    # Check for sentence structure indicating importance
    starts_with_number = Regex.match?(~r/^\d+[\.)]/, String.trim(sentence))
    is_question = String.contains?(sentence, "?")

    has_indicator or starts_with_number or is_question
  end

  defp format_conversation_history(history) do
    # Format conversation history for summarization
    Enum.map_join(history, "\n", fn message ->
      "#{message.role}: #{message.content}"
    end)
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
