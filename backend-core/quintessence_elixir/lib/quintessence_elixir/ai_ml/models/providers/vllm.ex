defmodule QuintessenceElixir.AI.ML.Models.Providers.VLLM do
  @moduledoc """
  VLLM provider implementation for high-performance local model inference.
  Provides integration with VLLM's OpenAI-compatible API for optimized model serving.
  """

  use QuintessenceElixir.AI.ML.Models.LocalModelProvider
  require Logger

  @default_host "http://localhost:8000"

  defmodule Config do
    @moduledoc "Configuration for VLLM provider"
    defstruct host: "http://localhost:8000",
              timeout: 300_000,
              stream_timeout: 600_000,
              retry_attempts: 3,
              retry_delay: 1000
  end

  # Client API

  def start_link(opts \\ []) do
    config = struct(Config, opts)
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @impl true
  def list_models do
    GenServer.call(__MODULE__, :list_models)
  end

  @impl true
  def pull_model(model_name) do
    GenServer.call(__MODULE__, {:pull_model, model_name})
  end

  @impl true
  def delete_model(model_name) do
    GenServer.call(__MODULE__, {:delete_model, model_name})
  end

  @impl true
  def generate(model_name, prompt, options \\ %{}) do
    options = Map.merge(default_options(), options)
    GenServer.call(__MODULE__, {:generate, model_name, prompt, options})
  end

  @impl true
  def generate_stream(model_name, prompt, options \\ %{}) do
    options = Map.merge(default_options(), options)
    GenServer.call(__MODULE__, {:generate_stream, model_name, prompt, options})
  end

  @impl true
  def check_status do
    GenServer.call(__MODULE__, :check_status)
  end

  @impl true
  def get_model_info(model_name) do
    GenServer.call(__MODULE__, {:get_model_info, model_name})
  end

  # Server Callbacks

  @impl true
  def init(config) do
    Logger.info("Starting VLLM provider with config: #{inspect(config)}")
    {:ok, config}
  end

  @impl true
  def handle_call(:list_models, _from, config) do
    case make_request(config, "GET", "/v1/models") do
      {:ok, %{"data" => models}} ->
        models = Enum.map(models, &normalize_model_info/1)
        {:reply, {:ok, models}, config}
      {:error, reason} ->
        {:reply, {:error, "Failed to list models: #{reason}"}, config}
    end
  end

  @impl true
  def handle_call({:pull_model, model_name}, _from, config) do
    Logger.warning("VLLM doesn't support dynamic model pulling. Models must be loaded at startup.")
    {:reply, {:error, "Dynamic model pulling not supported. Load models at VLLM startup."}, config}
  end

  @impl true
  def handle_call({:delete_model, model_name}, _from, config) do
    Logger.warning("VLLM doesn't support dynamic model deletion. Restart VLLM with different models.")
    {:reply, {:error, "Dynamic model deletion not supported. Restart VLLM with different configuration."}, config}
  end

  @impl true
  def handle_call({:generate, model_name, prompt, options}, _from, config) do
    payload = %{
      "model" => model_name,
      "prompt" => prompt,
      "temperature" => options.temperature,
      "max_tokens" => options.max_tokens,
      "top_p" => options.top_p,
      "top_k" => options.top_k,
      "stream" => false,
      "stop" => options.stop
    }
    |> Jason.encode!()

    case make_request(config, "POST", "/v1/completions", payload) do
      {:ok, response} ->
        choice = List.first(response["choices"] || [])
        if choice do
          result = %{
            response: choice["text"],
            done: true,
            context: [],
            total_duration: 0,
            load_duration: 0,
            prompt_eval_count: 0,
            prompt_eval_duration: 0,
            eval_count: 0,
            eval_duration: 0
          }
          {:reply, {:ok, result}, config}
        else
          {:reply, {:error, "No response generated"}, config}
        end
      {:error, reason} ->
        {:reply, {:error, "Generation failed: #{reason}"}, config}
    end
  end

  @impl true
  def handle_call({:generate_stream, model_name, prompt, options}, _from, config) do
    payload = %{
      "model" => model_name,
      "prompt" => prompt,
      "temperature" => options.temperature,
      "max_tokens" => options.max_tokens,
      "top_p" => options.top_p,
      "top_k" => options.top_k,
      "stream" => true,
      "stop" => options.stop
    }
    |> Jason.encode!()

    case make_stream_request(config, "POST", "/v1/completions", payload) do
      {:ok, stream} ->
        {:reply, {:ok, stream}, config}
      {:error, reason} ->
        {:reply, {:error, "Stream generation failed: #{reason}"}, config}
    end
  end

  @impl true
  def handle_call(:check_status, _from, config) do
    case make_request(config, "GET", "/health") do
      {:ok, _response} ->
        status = %{
          available: true,
          version: "VLLM",
          host: config.host,
          last_checked: DateTime.utc_now()
        }
        {:reply, {:ok, status}, config}
      {:error, _reason} ->
        # Try alternative health check
        case make_request(config, "GET", "/v1/models") do
          {:ok, _response} ->
            status = %{
              available: true,
              version: "VLLM",
              host: config.host,
              last_checked: DateTime.utc_now()
            }
            {:reply, {:ok, status}, config}
          {:error, reason} ->
            status = %{
              available: false,
              host: config.host,
              last_checked: DateTime.utc_now(),
              error: "VLLM server not responding: #{reason}"
            }
            {:reply, {:ok, status}, config}
        end
    end
  end

  @impl true
  def handle_call({:get_model_info, model_name}, _from, config) do
    case make_request(config, "GET", "/v1/models") do
      {:ok, %{"data" => models}} ->
        model = Enum.find(models, &(&1["id"] == model_name))
        if model do
          model_info = %{
            name: model["id"],
            size: 0, # VLLM doesn't provide size info via API
            modified_at: "",
            digest: "",
            details: model
          }
          {:reply, {:ok, model_info}, config}
        else
          {:reply, {:error, "Model not found"}, config}
        end
      {:error, reason} ->
        {:reply, {:error, "Failed to get model info: #{reason}"}, config}
    end
  end

  # Private functions

  defp make_request(config, method, path, body \\ nil) do
    url = config.host <> path
    headers = [{"Content-Type", "application/json"}]

    request_opts = [
      timeout: config.timeout,
      recv_timeout: config.timeout
    ]

    case HTTPoison.request(method, url, body, headers, request_opts) do
      {:ok, %HTTPoison.Response{status_code: 200, body: response_body}} ->
        Jason.decode(response_body)
      {:ok, %HTTPoison.Response{status_code: status_code, body: response_body}} ->
        {:error, "HTTP #{status_code}: #{response_body}"}
      {:error, %HTTPoison.Error{reason: reason}} ->
        {:error, "Request failed: #{reason}"}
    end
  end

  defp make_stream_request(config, method, path, body) do
    url = config.host <> path
    headers = [{"Content-Type", "application/json"}]

    request_opts = [
      timeout: config.stream_timeout,
      recv_timeout: config.stream_timeout,
      stream_to: self()
    ]

    case HTTPoison.request(method, url, body, headers, request_opts) do
      {:ok, %HTTPoison.AsyncResponse{id: id}} ->
        stream = Stream.resource(
          fn -> {id, []} end,
          &stream_next/1,
          fn {_id, _acc} -> :ok end
        )
        {:ok, stream}
      {:error, %HTTPoison.Error{reason: reason}} ->
        {:error, "Stream request failed: #{reason}"}
    end
  end

  defp stream_next({id, acc}) do
    receive do
      %HTTPoison.AsyncChunk{chunk: chunk} ->
        case parse_sse_chunk(chunk) do
          {:ok, data} ->
            if data["choices"] && List.first(data["choices"])["finish_reason"] do
              {acc ++ [data], {id, :done}}
            else
              {[data], {id, acc ++ [data]}}
            end
          {:error, _} ->
            {[], {id, :error}}
        end
      %HTTPoison.AsyncEnd{} ->
        {:halt, {id, acc}}
      %HTTPoison.AsyncError{} ->
        {:halt, {id, :error}}
    after
      30_000 ->
        {:halt, {id, :timeout}}
    end
  end

  defp parse_sse_chunk(chunk) do
    # Parse Server-Sent Events format
    lines = String.split(chunk, "\n")
    data_line = Enum.find(lines, &String.starts_with?(&1, "data: "))

    if data_line do
      data = String.replace_prefix(data_line, "data: ", "")
      if data == "[DONE]" do
        {:ok, %{"done" => true}}
      else
        Jason.decode(data)
      end
    else
      {:error, :no_data_line}
    end
  end

  defp normalize_model_info(model) do
    %{
      name: model["id"],
      size: 0,
      modified_at: "",
      digest: "",
      details: model
    }
  end
end
