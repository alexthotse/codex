defmodule QuintessenceElixir.AI.ML.Inference.InferenceCoordinator do
  @moduledoc """
  Inference Coordinator for managing AI model inference requests.
  Handles load balancing, queuing, streaming responses, and error recovery.
  """

  use GenServer
  require Logger

  defmodule InferenceRequest do
    @moduledoc "Inference request structure"
    defstruct [
      :id,
      :model_name,
      :input,
      :type,
      :params,
      :callback,
      :priority,
      :timeout,
      :submitted_at,
      :started_at,
      :completed_at
    ]
  end

  defmodule InferenceResult do
    @moduledoc "Inference result structure"
    defstruct [
      :request_id,
      :output,
      :model_name,
      :usage,
      :metadata,
      :error,
      :completed_at
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate text using specified model.
  """
  def generate_text(prompt, model_name, opts \\ []) do
    request = %InferenceRequest{
      id: generate_request_id(),
      model_name: model_name,
      input: prompt,
      type: :text_generation,
      params: Keyword.get(opts, :params, %{}),
      callback: Keyword.get(opts, :callback),
      priority: Keyword.get(opts, :priority, :normal),
      timeout: Keyword.get(opts, :timeout, 60_000),
      submitted_at: DateTime.utc_now()
    }

    GenServer.call(__MODULE__, {:inference_request, request}, request.timeout)
  end

  @doc """
  Analyze code using AI models.
  """
  def analyze_code(code, opts \\ []) do
    model_name = Keyword.get(opts, :model, "codellama-7b")

    request = %InferenceRequest{
      id: generate_request_id(),
      model_name: model_name,
      input: code,
      type: :code_analysis,
      params: Keyword.get(opts, :params, %{}),
      callback: Keyword.get(opts, :callback),
      priority: Keyword.get(opts, :priority, :normal),
      timeout: Keyword.get(opts, :timeout, 120_000),
      submitted_at: DateTime.utc_now()
    }

    GenServer.call(__MODULE__, {:inference_request, request}, request.timeout)
  end

  @doc """
  Stream inference results.
  """
  def stream_inference(prompt, model_name, callback, opts \\ []) do
    request = %InferenceRequest{
      id: generate_request_id(),
      model_name: model_name,
      input: prompt,
      type: :streaming,
      params: Keyword.get(opts, :params, %{}),
      callback: callback,
      priority: Keyword.get(opts, :priority, :normal),
      timeout: Keyword.get(opts, :timeout, 300_000),  # 5 minutes for streaming
      submitted_at: DateTime.utc_now()
    }

    GenServer.call(__MODULE__, {:stream_request, request}, request.timeout)
  end

  @doc """
  Get inference queue status.
  """
  def get_queue_status do
    GenServer.call(__MODULE__, :get_queue_status)
  end

  @doc """
  Cancel an inference request.
  """
  def cancel_request(request_id) do
    GenServer.call(__MODULE__, {:cancel_request, request_id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Inference Coordinator")

    # Initialize request queue
    queue = :queue.new()

    # Initialize active requests
    active_requests = %{}

    # Initialize worker pool stats
    worker_stats = %{total_workers: 10, available_workers: 10, busy_workers: 0}

    {:ok, %{
      queue: queue,
      active_requests: active_requests,
      worker_stats: worker_stats,
      stats: %{
        total_requests: 0,
        completed_requests: 0,
        failed_requests: 0,
        avg_response_time: 0
      }
    }}
  end

  @impl true
  def handle_call({:inference_request, request}, from, state) do
    # Add request to queue
    new_queue = :queue.in(request, state.queue)

    # Try to process queue
    {processed_queue, new_active_requests, new_worker_stats} =
      process_queue(new_queue, state.active_requests, state.worker_stats)

    new_state = %{
      state |
      queue: processed_queue,
      active_requests: new_active_requests,
      worker_stats: new_worker_stats,
      stats: update_in(state.stats.total_requests, &(&1 + 1))
    }

    # Store caller info for later reply
    request_with_caller = Map.put(request, :caller, from)
    active_with_caller = Map.put(new_active_requests, request.id, request_with_caller)

    {:noreply, %{new_state | active_requests: active_with_caller}}
  end

  @impl true
  def handle_call({:stream_request, request}, from, state) do
    # For streaming, start immediately if worker available
    case state.worker_stats.available_workers > 0 do
      true ->
        # Start streaming inference
        pid = spawn_link(fn ->
          do_stream_inference(request, from)
        end)

        new_active_requests = Map.put(state.active_requests, request.id, %{request | pid: pid})
        new_worker_stats = update_in(state.worker_stats, [:available_workers], &(&1 - 1))
        |> update_in([:busy_workers], &(&1 + 1))

        {:noreply, %{
          state |
          active_requests: new_active_requests,
          worker_stats: new_worker_stats,
          stats: update_in(state.stats.total_requests, &(&1 + 1))
        }}

      false ->
        # Queue the streaming request
        new_queue = :queue.in(request, state.queue)
        {:noreply, %{state | queue: new_queue}}
    end
  end

  @impl true
  def handle_call(:get_queue_status, _from, state) do
    status = %{
      queue_size: :queue.len(state.queue),
      active_requests: map_size(state.active_requests),
      worker_stats: state.worker_stats,
      stats: state.stats
    }
    {:reply, status, state}
  end

  @impl true
  def handle_call({:cancel_request, request_id}, _from, state) do
    case Map.get(state.active_requests, request_id) do
      nil ->
        # Try to remove from queue
        new_queue = remove_from_queue(state.queue, request_id)
        {:reply, :ok, %{state | queue: new_queue}}

      %{pid: pid} when is_pid(pid) ->
        # Kill active process
        Process.exit(pid, :kill)

        new_active_requests = Map.delete(state.active_requests, request_id)
        new_worker_stats = update_in(state.worker_stats, [:available_workers], &(&1 + 1))
        |> update_in([:busy_workers], &max(0, &1 - 1))

        {:reply, :ok, %{state | active_requests: new_active_requests, worker_stats: new_worker_stats}}

      _ ->
        {:reply, {:error, :request_not_found}, state}
    end
  end

  @impl true
  def handle_info({:inference_completed, request_id, result}, state) do
    case Map.get(state.active_requests, request_id) do
      %{caller: caller} ->
        # Reply to caller
        GenServer.reply(caller, result)

        # Clean up
        new_active_requests = Map.delete(state.active_requests, request_id)
        new_worker_stats = update_in(state.worker_stats, [:available_workers], &(&1 + 1))
        |> update_in([:busy_workers], &max(0, &1 - 1))

        # Update stats
        new_stats = case result do
          {:ok, _} -> update_in(state.stats.completed_requests, &(&1 + 1))
          {:error, _} -> update_in(state.stats.failed_requests, &(&1 + 1))
        end

        # Try to process more from queue
        {processed_queue, final_active_requests, final_worker_stats} =
          process_queue(state.queue, new_active_requests, new_worker_stats)

        {:noreply, %{
          state |
          queue: processed_queue,
          active_requests: final_active_requests,
          worker_stats: final_worker_stats,
          stats: new_stats
        }}

      nil ->
        Logger.warning("Received completion for unknown request: #{request_id}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:stream_chunk, request_id, chunk}, state) do
    case Map.get(state.active_requests, request_id) do
      %{callback: callback} when is_function(callback) ->
        callback.(chunk)
        {:noreply, state}

      _ ->
        Logger.warning("Received stream chunk for unknown request: #{request_id}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:stream_completed, request_id, final_result}, state) do
    case Map.get(state.active_requests, request_id) do
      %{caller: caller} ->
        # Reply to caller with final result
        GenServer.reply(caller, final_result)

        # Clean up
        new_active_requests = Map.delete(state.active_requests, request_id)
        new_worker_stats = update_in(state.worker_stats, [:available_workers], &(&1 + 1))
        |> update_in([:busy_workers], &max(0, &1 - 1))

        # Try to process more from queue
        {processed_queue, final_active_requests, final_worker_stats} =
          process_queue(state.queue, new_active_requests, new_worker_stats)

        {:noreply, %{
          state |
          queue: processed_queue,
          active_requests: final_active_requests,
          worker_stats: final_worker_stats
        }}

      nil ->
        Logger.warning("Received stream completion for unknown request: #{request_id}")
        {:noreply, state}
    end
  end

  # Private functions

  defp process_queue(queue, active_requests, worker_stats) do
    case :queue.out(queue) do
      {{:value, request}, remaining_queue} ->
        case worker_stats.available_workers > 0 do
          true ->
            # Start processing request
            pid = spawn_link(fn ->
              do_inference_request(request)
            end)

            new_active_requests = Map.put(active_requests, request.id, %{request | pid: pid})
            new_worker_stats = update_in(worker_stats, [:available_workers], &(&1 - 1))
            |> update_in([:busy_workers], &(&1 + 1))

            # Continue processing queue
            process_queue(remaining_queue, new_active_requests, new_worker_stats)

          false ->
            # No workers available, put back in queue
            {queue, active_requests, worker_stats}
        end

      {:empty, _} ->
        {queue, active_requests, worker_stats}
    end
  end

  defp do_inference_request(request) do
    try do
      # Load model if needed
      case QuintessenceElixir.AI.ML.Models.ModelCache.load_model(request.model_name) do
        {:ok, model} ->
          # Perform inference based on type
          result = case request.type do
            :text_generation -> perform_text_generation(model, request)
            :code_analysis -> perform_code_analysis(model, request)
            _ -> {:error, :unsupported_inference_type}
          end

          # Send completion message
          send(__MODULE__, {:inference_completed, request.id, result})

        {:error, reason} ->
          send(__MODULE__, {:inference_completed, request.id, {:error, reason}})
      end
    catch
      kind, reason ->
        Logger.error("Inference request failed: #{inspect({kind, reason})}")
        send(__MODULE__, {:inference_completed, request.id, {:error, {:inference_failed, {kind, reason}}}})
    end
  end

  defp do_stream_inference(request, caller) do
    try do
      # Load model
      case QuintessenceElixir.AI.ML.Models.ModelCache.load_model(request.model_name) do
        {:ok, model} ->
          # Perform streaming inference
          perform_streaming_inference(model, request, caller)

        {:error, reason} ->
          GenServer.reply(caller, {:error, reason})
      end
    catch
      kind, reason ->
        Logger.error("Streaming inference failed: #{inspect({kind, reason})}")
        GenServer.reply(caller, {:error, {:streaming_failed, {kind, reason}}})
    end
  end

  defp perform_text_generation(_model, request) do
    # Placeholder implementation
    # In real implementation, this would call the actual model
    output = "Generated text for: #{request.input}"
    usage = %{prompt_tokens: 10, completion_tokens: 20, total_tokens: 30}

    {:ok, %InferenceResult{
      request_id: request.id,
      output: output,
      model_name: request.model_name,
      usage: usage,
      metadata: %{temperature: 0.7, max_tokens: 100},
      completed_at: DateTime.utc_now()
    }}
  end

  defp perform_code_analysis(_model, request) do
    # Placeholder implementation
    analysis = %{
      language: detect_language(request.input),
      complexity: :medium,
      suggestions: ["Consider using pattern matching", "Add type specifications"],
      security_issues: []
    }

    {:ok, %InferenceResult{
      request_id: request.id,
      output: analysis,
      model_name: request.model_name,
      usage: %{prompt_tokens: 50, completion_tokens: 30, total_tokens: 80},
      metadata: %{analysis_type: :code_review},
      completed_at: DateTime.utc_now()
    }}
  end

  defp perform_streaming_inference(_model, request, _caller) do
    # Placeholder streaming implementation
    chunks = String.split(request.input, " ")

    Enum.each(chunks, fn chunk ->
      send(__MODULE__, {:stream_chunk, request.id, chunk <> " "})
      Process.sleep(100)  # Simulate streaming delay
    end)

    final_result = {:ok, %InferenceResult{
      request_id: request.id,
      output: "Streamed response for: #{request.input}",
      model_name: request.model_name,
      usage: %{prompt_tokens: 15, completion_tokens: 25, total_tokens: 40},
      metadata: %{streaming: true},
      completed_at: DateTime.utc_now()
    }}

    send(__MODULE__, {:stream_completed, request.id, final_result})
  end

  defp detect_language(code) do
    cond do
      String.contains?(code, "defmodule") -> :elixir
      String.contains?(code, "def ") and String.contains?(code, "do:") -> :elixir
      String.contains?(code, "fn ") -> :elixir
      String.contains?(code, "function") and String.contains?(code, "end") -> :javascript
      String.contains?(code, "def ") and String.contains?(code, "end") -> :python
      true -> :unknown
    end
  end

  defp remove_from_queue(queue, request_id) do
    # Convert queue to list, filter, and convert back
    queue_list = :queue.to_list(queue)
    filtered_list = Enum.reject(queue_list, &(&1.id == request_id))
    :queue.from_list(filtered_list)
  end

  defp generate_request_id do
    :crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower)
  end
end
