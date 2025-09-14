defmodule QuintessenceCLI do
  @moduledoc """
  Quintessence CLI - Minimal interface with state-aware prompts.

  This module provides the main entry point for the CLI interface,
  featuring dynamic prompts that show {[quintessence] >} when loaded
  and {[state_of_program] >} depending on the current operational state.
  """

  @doc """
  Main entry point for the CLI application.
  """
  def main(_args) do
    IO.puts("Starting Quintessence CLI...")
    IO.puts("{[quintessence] >}")

    # Start the CLI loop
    cli_loop()
  end

  defp cli_loop do
    # Read user input
    case IO.gets("{[state_of_program] >} ") do
      :eof ->
        IO.puts("Goodbye!")
        :ok

      {:error, reason} ->
        IO.puts("Error reading input: #{reason}")
        :error

      input ->
        input = String.trim(input)

        case process_command(input) do
          :quit -> :ok
          _ -> cli_loop()
        end
    end
  end

  defp process_command("quit"), do: :quit
  defp process_command("exit"), do: :quit
  defp process_command("help") do
    IO.puts("""
    Available commands:
    - help: Show this help message
    - quit/exit: Exit the CLI
    - status: Show current status
    """)
  end
  defp process_command("status") do
    IO.puts("Quintessence CLI is running...")
    IO.puts("State: Ready")
  end
  defp process_command(command) do
    IO.puts("Unknown command: #{command}")
    IO.puts("Type 'help' for available commands.")
  end
end
