defmodule TUIFeatures.Input.InputHandler do
  @moduledoc """
  Enhanced InputHandler module for coordinating all input methods.

  Integrates text input, file search, image input, slash commands,
  with validation, sanitization, and history navigation.
  """

  alias TUIFeatures.Search.FileSearch
  alias TUIFeatures.Input.ImageInput
  alias TUIFeatures.Commands.SlashCommands

  defstruct [
    :buffer,
    :cursor_position,
    :history,
    :history_index,
    :file_search,
    :image_input,
    :slash_commands,
    :mode,
    :suggestions
  ]

  @modes [:normal, :file_search, :command_completion]

  @doc """
  Creates a new InputHandler instance.
  """
  def new do
    %__MODULE__{
      buffer: "",
      cursor_position: 0,
      history: [],
      history_index: -1,
      file_search: FileSearch.new(),
      image_input: ImageInput.new(),
      slash_commands: SlashCommands.new(),
      mode: :normal,
      suggestions: []
    }
  end

  @doc """
  Handles keyboard input.
  """
  def handle_input(state, input) do
    case {state.mode, input} do
      {:normal, "@"} ->
        # Activate file search
        {:ok, _} = FileSearch.activate("@")
        %__MODULE__{state | mode: :file_search}

      {:file_search, "\t"} ->
        # Tab completion for file search
        case FileSearch.select_current() do
          nil -> state
          path ->
            # Replace @ with selected path
            new_buffer = String.replace(state.buffer, "@", path)
            %__MODULE__{state |
              buffer: new_buffer,
              mode: :normal,
              cursor_position: String.length(new_buffer)
            }
        end

      {:file_search, "\e"} ->
        # Escape to cancel file search
        FileSearch.cancel()
        %__MODULE__{state | mode: :normal}

      {:normal, "/"} ->
        # Start command completion
        %__MODULE__{state | mode: :command_completion}

      {:command_completion, "\t"} ->
        # Tab completion for commands
        {completed, new_slash_commands} = SlashCommands.complete_command(state.slash_commands, state.buffer)
        %__MODULE__{state |
          buffer: completed,
          slash_commands: new_slash_commands,
          mode: :normal,
          cursor_position: String.length(completed)
        }

      {:normal, "\e[A"} ->
        # Up arrow - navigate history
        navigate_history_up(state)

      {:normal, "\e[B"} ->
        # Down arrow - navigate history
        navigate_history_down(state)

      {:normal, "\r"} ->
        # Enter - submit input
        submit_input(state)

      {:normal, "\b"} ->
        # Backspace
        delete_character(state)

      {:normal, "\e[D"} ->
        # Left arrow
        move_cursor_left(state)

      {:normal, "\e[C"} ->
        # Right arrow
        move_cursor_right(state)

      {:normal, char} when is_binary(char) and String.length(char) == 1 ->
        # Regular character input
        insert_character(state, char)

      _ ->
        # Handle other inputs or pass through
        state
    end
  end

  @doc """
  Updates the input buffer.
  """
  def update_buffer(state, new_buffer) do
    sanitized = sanitize_input(new_buffer)
    %__MODULE__{state |
      buffer: sanitized,
      cursor_position: String.length(sanitized)
    }
  end

  @doc """
  Gets the current input buffer.
  """
  def get_buffer(state) do
    state.buffer
  end

  @doc """
  Gets the current cursor position.
  """
  def get_cursor_position(state) do
    state.cursor_position
  end

  @doc """
  Gets the current mode.
  """
  def get_mode(state) do
    state.mode
  end

  @doc """
  Gets current suggestions based on mode.
  """
  def get_suggestions(state) do
    case state.mode do
      :file_search ->
        FileSearch.get_state().results
      :command_completion ->
        SlashCommands.get_current_suggestions(state.slash_commands)
      _ ->
        []
    end
  end

  @doc """
  Attaches an image to the input.
  """
  def attach_image(state, image_path) do
    case ImageInput.attach_file(state.image_input, image_path) do
      %ImageInput{} = new_image_input ->
        %__MODULE__{state | image_input: new_image_input}
      {:error, reason} ->
        # Could add error handling here
        state
    end
  end

  @doc """
  Gets attached images' base64 data.
  """
  def get_attached_images(state) do
    ImageInput.get_all_base64_data(state.image_input)
  end

  @doc """
  Processes CLI arguments for images.
  """
  def process_cli_images(state, args) do
    new_image_input = ImageInput.process_cli_args(state.image_input, args)
    %__MODULE__{state | image_input: new_image_input}
  end

  @doc """
  Gets input metadata for display.
  """
  def get_metadata(state) do
    %{
      buffer_length: String.length(state.buffer),
      cursor_position: state.cursor_position,
      mode: state.mode,
      attached_images: length(ImageInput.get_all_base64_data(state.image_input)),
      history_size: length(state.history)
    }
  end

  # Private functions

  @doc """
  Submits the current input.
  """
  defp submit_input(state) do
    input = String.trim(state.buffer)

    cond do
      String.starts_with?(input, "/") ->
        # Handle slash command
        {result, new_slash_commands} = SlashCommands.execute_command(state.slash_commands, input)
        handle_command_result(%__MODULE__{state | slash_commands: new_slash_commands}, result)

      true ->
        # Regular message submission
        new_history = [input | state.history] |> Enum.take(100)
        %__MODULE__{state |
          buffer: "",
          cursor_position: 0,
          history: new_history,
          history_index: -1
        }
    end
  end

  @doc """
  Handles command execution results.
  """
  defp handle_command_result(state, result) do
    case result do
      {:ok, :conversation_cleared, _message} ->
        %__MODULE__{state |
          buffer: "",
          cursor_position: 0,
          history: []
        }
      {:ok, :quit_requested, _message} ->
        # In a real implementation, this would trigger app shutdown
        state
      {:ok, _, _message} ->
        %__MODULE__{state | buffer: "", cursor_position: 0}
      {:error, _, _message} ->
        # Could add error display here
        state
    end
  end

  @doc """
  Inserts a character at the cursor position.
  """
  defp insert_character(state, char) do
    {left, right} = String.split_at(state.buffer, state.cursor_position)
    new_buffer = left <> char <> right
    %__MODULE__{state |
      buffer: new_buffer,
      cursor_position: state.cursor_position + 1
    }
  end

  @doc """
  Deletes a character at the cursor position.
  """
  defp delete_character(state) do
    if state.cursor_position > 0 do
      {left, right} = String.split_at(state.buffer, state.cursor_position)
      new_left = String.slice(left, 0..-2)
      new_buffer = new_left <> right
      %__MODULE__{state |
        buffer: new_buffer,
        cursor_position: state.cursor_position - 1
      }
    else
      state
    end
  end

  @doc """
  Moves cursor left.
  """
  defp move_cursor_left(state) do
    new_position = max(0, state.cursor_position - 1)
    %__MODULE__{state | cursor_position: new_position}
  end

  @doc """
  Moves cursor right.
  """
  defp move_cursor_right(state) do
    new_position = min(String.length(state.buffer), state.cursor_position + 1)
    %__MODULE__{state | cursor_position: new_position}
  end

  @doc """
  Navigates up in history.
  """
  defp navigate_history_up(state) do
    if state.history_index < length(state.history) - 1 do
      new_index = state.history_index + 1
      history_item = Enum.at(state.history, new_index)
      %__MODULE__{state |
        buffer: history_item,
        cursor_position: String.length(history_item),
        history_index: new_index
      }
    else
      state
    end
  end

  @doc """
  Navigates down in history.
  """
  defp navigate_history_down(state) do
    if state.history_index > 0 do
      new_index = state.history_index - 1
      history_item = Enum.at(state.history, new_index)
      %__MODULE__{state |
        buffer: history_item,
        cursor_position: String.length(history_item),
        history_index: new_index
      }
    else
      # Back to empty buffer
      %__MODULE__{state |
        buffer: "",
        cursor_position: 0,
        history_index: -1
      }
    end
  end

  @doc """
  Sanitizes input to prevent injection attacks.
  """
  defp sanitize_input(input) do
    input
    |> String.replace(~r/[\x00-\x1F\x7F]/, "")  # Remove control characters
    |> String.trim()
  end
end
