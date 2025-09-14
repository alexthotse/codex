defmodule TUIFeatures.Models.ChatModel do
  @moduledoc """
  Chat model for managing chat messages and conversation state.
  """

  use TUIFeatures.Models.BaseModel

  @doc """
  Creates a new chat model.
  """
  def new(opts \\ []) do
    start_link(opts)
  end

  @doc """
  Adds a new message to the chat.
  """
  def add_message(model_pid, message) do
    current_data = get_data(model_pid)
    messages = Map.get(current_data, "messages", [])
    new_messages = messages ++ [Map.put(message, :timestamp, DateTime.utc_now())]

    update_data(model_pid, %{"messages" => new_messages})
  end

  @doc """
  Gets all messages.
  """
  def get_messages(model_pid) do
    current_data = get_data(model_pid)
    Map.get(current_data, "messages", [])
  end

  @doc """
  Clears all messages.
  """
  def clear_messages(model_pid) do
    update_data(model_pid, %{"messages" => []})
  end

  @doc """
  Sets the current input text.
  """
  def set_input_text(model_pid, text) do
    update_data(model_pid, %{"input_text" => text})
  end

  @doc """
  Gets the current input text.
  """
  def get_input_text(model_pid) do
    current_data = get_data(model_pid)
    Map.get(current_data, "input_text", "")
  end

  @doc """
  Sets the connection status.
  """
  def set_connection_status(model_pid, status) do
    update_data(model_pid, %{"connection_status" => status})
  end

  @doc """
  Gets the connection status.
  """
  def get_connection_status(model_pid) do
    current_data = get_data(model_pid)
    Map.get(current_data, "connection_status", :disconnected)
  end
end
