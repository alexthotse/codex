defmodule QuintessenceElixir.AI.ML.Models.Providers.Ollama do
  @moduledoc """
  Ollama provider implementation for local model management and inference.
  Provides integration with Ollama API for running models locally.
  """

  use QuintessenceElixir.AI.ML.Models.LocalModelProvider
  require Logger

  @default_host "http://localhost:11434"

  defmodule Config do
    @moduledoc "Configuration for Ollama provider"
    defstruct host: "http://localhost:11434",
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
    Logger.info("Starting Ollama provider with config: #{inspect(config)}")
    {:ok, config}
  end

  @impl true
  def handle_call(:list_models, _from, config) do
    case make_request(config, "GET", "/api/tags") do
      {:ok, %{"models" => models}} ->
        models = Enum.map(models, &normalize_model_info/1)
        {:reply, {:ok, models}, config}
      {:error, reason} ->
        {:reply, {:error, "Failed to list models: #{reason}"}, config}
    end
  end

  @impl true
  def handle_call({:pull_model, model_name}, _from, config) do
    body = Jason.encode!(%{"name" => model_name})

    case make_request(config, "POST", "/api/pull", body) do
      {:ok, _response} ->
        {:reply, :ok, config}
      {:error, reason} ->
        {:reply, {:error, "Failed to pull model #{model_name}: #{reason}"}, config}
    end
  end

  @impl true
  def handle_call({:delete_model, model_name}, _from, config) do
    case make_request(config, "DELETE", "/api/delete", Jason.encode!(%{"name" => model_name})) do
      {:ok, _response} ->
        {:reply, :ok, config}
      {:error, reason} ->
        {:reply, {:error, "Failed to delete model #{model_name}: #{reason}"}, config}
    end
  end

  @impl true
  def handle_call({:generate, model_name, prompt, options}, _from, config) do
    payload = %{
      "model" => model_name,
      "prompt" => prompt,
      "stream" => false
    }
    |> Map.merge(options)
    |> Jason.encode!()

    case make_request(config, "POST", "/api/generate", payload) do
      {:ok, response} ->
        result = %{
          response: response["response"],
          done: response["done"],
          context: response["context"] || [],
          total_duration: response["total_duration"] || 0,
          load_duration: response["load_duration"] || 0,
          prompt_eval_count: response["prompt_eval_count"] || 0,
          prompt_eval_duration: response["prompt_eval_duration"] || 0,
          eval_count: response["eval_count"] || 0,
          eval_duration: response["eval_duration"] || 0
        }
        {:reply, {:ok, result}, config}
      {:error, reason} ->
        {:reply, {:error, "Generation failed: #{reason}"}, config}
    end
  end

  @impl true
  def handle_call({:generate_stream, model_name, prompt, options}, _from, config) do
    payload = %{
      "model" => model_name,
      "prompt" => prompt,
      "stream" => true
    }
    |> Map.merge(options)
    |> Jason.encode!()

    case make_stream_request(config, "POST", "/api/generate", payload) do
      {:ok, stream} ->
        {:reply, {:ok, stream}, config}
      {:error, reason} ->
        {:reply, {:error, "Stream generation failed: #{reason}"}, config}
    end
  end

  @impl true
  def handle_call(:check_status, _from, config) do
    case make_request(config, "GET", "/api/version") do
      {:ok, response} ->
        status = %{
          available: true,
          version: response["version"],
          host: config.host,
          last_checked: DateTime.utc_now()
        }
        {:reply, {:ok, status}, config}
      {:error, _reason} ->
        status = %{
          available: false,
          host: config.host,
          last_checked: DateTime.utc_now(),
          error: "Ollama server not responding"
        }
        {:reply, {:ok, status}, config}
    end
  end

  @impl true
  def handle_call({:get_model_info, model_name}, _from, config) do
    case make_request(config, "POST", "/api/show", Jason.encode!(%{"name" => model_name})) do
      {:ok, response} ->
        model_info = %{
          name: response["modelfile"] || model_name,
          size: response["size"] || 0,
          modified_at: response["modified_at"] || "",
          digest: response["digest"] || "",
          details: response["details"] || %{}
        }
        {:reply, {:ok, model_info}, config}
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
        case Jason.decode(chunk) do
          {:ok, data} ->
            if data["done"] do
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

  defp normalize_model_info(model) do
    %{
      name: model["name"],
      size: model["size"] || 0,
      modified_at: model["modified_at"] || "",
      digest: model["digest"] || "",
      details: model["details"] || %{}
    }
  end
end
