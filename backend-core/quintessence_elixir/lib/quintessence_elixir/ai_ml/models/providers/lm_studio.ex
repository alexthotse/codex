defmodule QuintessenceElixir.AI.ML.Models.Providers.LMStudio do
  @moduledoc """
  LM Studio provider implementation for local model management and inference.
  Provides integration with LM Studio's OpenAI-compatible API for running models locally.
  """

  use QuintessenceElixir.AI.ML.Models.LocalModelProvider
  require Logger

  @default_host "http://localhost:1234"

  defmodule Config do
    @moduledoc "Configuration for LM Studio provider"
    defstruct host: "http://localhost:1234",
              api_key: nil,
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
    Logger.info("Starting LM Studio provider with config: #{inspect(config)}")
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
    # LM Studio doesn't have a direct pull API, models are loaded locally
    Logger.warning("LM Studio doesn't support remote model pulling. Load models through LM Studio interface.")
    {:reply, {:error, "Model pulling not supported. Load models through LM Studio interface."}, config}
  end

  @impl true
  def handle_call({:delete_model, model_name}, _from, config) do
    # LM Studio doesn't have a delete API, models are managed locally
    Logger.warning("LM Studio doesn't support remote model deletion. Manage models through LM Studio interface.")
    {:reply, {:error, "Model deletion not supported. Manage models through LM Studio interface."}, config}
  end

  @impl true
  def handle_call({:generate, model_name, prompt, options}, _from, config) do
    payload = %{
      "model" => model_name,
      "messages" => [
        %{"role" => "user", "content" => prompt}
      ],
      "temperature" => options.temperature,
      "max_tokens" => options.max_tokens,
      "top_p" => options.top_p,
      "stream" => false
    }
    |> Jason.encode!()

    case make_request(config, "POST", "/v1/chat/completions", payload) do
      {:ok, response} ->
        choice = List.first(response["choices"] || [])
        if choice do
          result = %{
            response: choice["message"]["content"],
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
      "messages" => [
        %{"role" => "user", "content" => prompt}
      ],
      "temperature" => options.temperature,
      "max_tokens" => options.max_tokens,
      "top_p" => options.top_p,
      "stream" => true
    }
    |> Jason.encode!()

    case make_stream_request(config, "POST", "/v1/chat/completions", payload) do
      {:ok, stream} ->
        {:reply, {:ok, stream}, config}
      {:error, reason} ->
        {:reply, {:error, "Stream generation failed: #{reason}"}, config}
    end
  end

  @impl true
  def handle_call(:check_status, _from, config) do
    case make_request(config, "GET", "/v1/models") do
      {:ok, _response} ->
        status = %{
          available: true,
          version: "LM Studio",
          host: config.host,
          last_checked: DateTime.utc_now()
        }
        {:reply, {:ok, status}, config}
      {:error, _reason} ->
        status = %{
          available: false,
          host: config.host,
          last_checked: DateTime.utc_now(),
          error: "LM Studio server not responding"
        }
        {:reply, {:ok, status}, config}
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
            size: 0, # LM Studio doesn't provide size info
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
    headers = [
      {"Content-Type", "application/json"}
    ]
    headers = if config.api_key, do: [{"Authorization", "Bearer #{config.api_key}"} | headers], else: headers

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
    headers = [
      {"Content-Type", "application/json"}
    ]
    headers = if config.api_key, do: [{"Authorization", "Bearer #{config.api_key}"} | headers], else: headers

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
        # Parse SSE format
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
