defmodule TUIFeatures.ViewModels.ChatViewModel do
  @moduledoc """
  Chat view model for managing chat UI state and business logic.
  """

  use TUIFeatures.ViewModels.BaseViewModel

  @doc """
  Creates a new chat view model.
  """
  def new(model_pid, view_pid) do
    start_link(model_pid: model_pid, view_pid: view_pid)
  end

  @doc """
  Sends a message.
  """
  def send_message(view_model_pid, text) do
    execute_command(view_model_pid, :send_message, [text])
  end

  @doc """
  Updates input text.
  """
  def update_input(view_model_pid, text) do
    execute_command(view_model_pid, :update_input, [text])
  end

  @doc """
  Clears the chat.
  """
  def clear_chat(view_model_pid) do
    execute_command(view_model_pid, :clear_chat, [])
  end

  # Command handlers
  def handle_command(:send_message, [text], view_model) do
    if String.trim(text) != "" do
      message = %{
        id: generate_message_id(),
        text: text,
        sender: :user,
        type: :text
      }

      TUIFeatures.Models.ChatModel.add_message(view_model.model_pid, message)

      # Clear input after sending
      TUIFeatures.Models.ChatModel.set_input_text(view_model.model_pid, "")

      # Here you would typically send to backend
      # TUIFeatures.Protocol.Client.send_message(message)

      :ok
    else
      {:error, :empty_message}
    end
  end

  def handle_command(:update_input, [text], view_model) do
    TUIFeatures.Models.ChatModel.set_input_text(view_model.model_pid, text)
    :ok
  end

  def handle_command(:clear_chat, [], view_model) do
    TUIFeatures.Models.ChatModel.clear_messages(view_model.model_pid)
    :ok
  end

  # Model update handlers
  def handle_model_update(_model_id, model_data, view_model) do
    # Transform model data for view
    messages = Map.get(model_data, "messages", [])
    input_text = Map.get(model_data, "input_text", "")
    connection_status = Map.get(model_data, "connection_status", :disconnected)

    new_state = %{
      "messages" => messages,
      "input_text" => input_text,
      "connection_status" => connection_status,
      "message_count" => length(messages)
    }

    %{view_model | state: Map.merge(view_model.state, new_state)}
  end

  # Private functions
  defp generate_message_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end
