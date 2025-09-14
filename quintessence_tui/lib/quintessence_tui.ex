defmodule QuintessenceTUI do
  @moduledoc """
  Quintessence TUI - Full terminal UI with AI integrations.

  This module provides the main entry point for the TUI interface,
  featuring rich terminal graphics, multi-AI integration, and hexagonal architecture.
  """

  @doc """
  Main entry point for the TUI application.
  """
  def main(_args) do
    IO.puts("Starting Quintessence TUI...")
    IO.puts("Loading AI integrations: Codex, Claude Code, Qwen-CLI, Gemini-CLI, Solo Killer")
    # Start the TUI application
    {:ok, _pid} = QuintessenceTUI.Application.start(:normal, [])
    # Keep the application running
    Process.sleep(:infinity)
  end
end
