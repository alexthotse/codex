defmodule TUIFeatures.Commands.SlashCommands do
  @moduledoc """
  SlashCommands module for handling slash commands in the TUI.

  Supports various commands like /clear, /model, /help, /quit with
  parsing, execution, and auto-completion.
  """

  defstruct [
    :available_commands,
    :current_command,
    :suggestions,
    :history
  ]

  @commands %{
    "clear" => %{
      description: "Clear conversation history",
      usage: "/clear",
      handler: :handle_clear
    },
    "model" => %{
      description: "Change model selection",
      usage: "/model <model_name>",
      handler: :handle_model,
      args: [:model_name]
    },
    "help" => %{
      description: "Show available commands",
      usage: "/help [command]",
      handler: :handle_help,
      args: [:optional_command]
    },
    "quit" => %{
      description: "Exit application",
      usage: "/quit",
      handler: :handle_quit
    }
  }

  @doc """
  Creates a new SlashCommands instance.
  """
  def new do
    %__MODULE__{
      available_commands: @commands,
      current_command: nil,
      suggestions: [],
      history: []
    }
  end

  @doc """
  Parses and executes a slash command.
  """
  def execute_command(state, input, context \\ %{}) do
    case parse_command(input) do
      {:ok, command, args} ->
        case Map.get(@commands, command) do
          nil ->
            {:error, :unknown_command, "Unknown command: #{command}"}
          cmd_def ->
            # Add to history
            new_history = [input | state.history] |> Enum.take(50)
            new_state = %__MODULE__{state | history: new_history}

            # Execute command
            result = execute_handler(cmd_def.handler, args, context)
            {result, new_state}
        end
      {:error, reason} ->
        {:error, reason, state}
    end
  end

  @doc """
  Gets auto-completion suggestions for partial command input.
  """
  def get_suggestions(state, partial_input) do
    if String.starts_with?(partial_input, "/") do
      command_part = String.trim_leading(partial_input, "/")

      suggestions = @commands
                    |> Map.keys()
                    |> Enum.filter(&String.starts_with?(&1, command_part))
                    |> Enum.map(&"/#{&1}")

      %__MODULE__{state | suggestions: suggestions}
    else
      %__MODULE__{state | suggestions: []}
    end
  end

  @doc """
  Gets the current suggestions.
  """
  def get_current_suggestions(state) do
    state.suggestions
  end

  @doc """
  Completes the current command with the first suggestion.
  """
  def complete_command(state, current_input) do
    case state.suggestions do
      [first | _] ->
        {first, %__MODULE__{state | suggestions: []}}
      [] ->
        {current_input, state}
    end
  end

  @doc """
  Gets help text for all commands or a specific command.
  """
  def get_help(state, command \\ nil) do
    case command do
      nil ->
        help_text = @commands
                    |> Enum.map(fn {name, def} ->
                      "  /#{name} - #{def.description}\n    Usage: #{def.usage}"
                    end)
                    |> Enum.join("\n\n")

        """
        Available commands:

        #{help_text}

        Type /help <command> for detailed help on a specific command.
        """
      specific ->
        case Map.get(@commands, specific) do
          nil ->
            "Unknown command: #{specific}"
          cmd_def ->
            """
            /#{specific}
            #{cmd_def.description}

            Usage: #{cmd_def.usage}
            """
        end
    end
  end

  @doc """
  Gets command history.
  """
  def get_history(state) do
    state.history
  end

  # Private functions

  @doc """
  Parses a command string into command and arguments.
  """
  defp parse_command(input) do
    trimmed = String.trim(input)

    if String.starts_with?(trimmed, "/") do
      parts = trimmed
              |> String.trim_leading("/")
              |> String.split()
              |> Enum.map(&String.trim/1)

      case parts do
        [] ->
          {:error, :empty_command}
        [command | args] ->
          {:ok, command, args}
      end
    else
      {:error, :not_a_command}
    end
  end

  @doc """
  Executes the appropriate handler for a command.
  """
  defp execute_handler(handler, args, context) do
    case handler do
      :handle_clear ->
        handle_clear(context)
      :handle_model ->
        handle_model(args, context)
      :handle_help ->
        handle_help(args, context)
      :handle_quit ->
        handle_quit(context)
      _ ->
        {:error, :unknown_handler}
    end
  end

  @doc """
  Handles the /clear command.
  """
  defp handle_clear(context) do
    # In a real implementation, this would clear the conversation history
    # For now, just return success
    {:ok, :conversation_cleared, "Conversation history cleared."}
  end

  @doc """
  Handles the /model command.
  """
  defp handle_model(args, context) do
    case args do
      [model_name] ->
        # In a real implementation, this would change the model
        {:ok, :model_changed, "Model changed to: #{model_name}"}
      [] ->
        {:error, :missing_argument, "Please specify a model name. Usage: /model <model_name>"}
      _ ->
        {:error, :too_many_arguments, "Too many arguments. Usage: /model <model_name>"}
    end
  end

  @doc """
  Handles the /help command.
  """
  defp handle_help(args, context) do
    help_text = case args do
      [] ->
        get_help(%__MODULE__{available_commands: @commands}, nil)
      [command] ->
        get_help(%__MODULE__{available_commands: @commands}, command)
      _ ->
        "Usage: /help [command]"
    end

    {:ok, :help_displayed, help_text}
  end

  @doc """
  Handles the /quit command.
  """
  defp handle_quit(context) do
    # In a real implementation, this would initiate application shutdown
    {:ok, :quit_requested, "Quit requested. Press Ctrl+C again to confirm."}
  end
end
