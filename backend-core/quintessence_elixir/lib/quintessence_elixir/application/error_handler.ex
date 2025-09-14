defmodule QuintessenceElixir.ErrorHandler do
  @moduledoc """
  Global error handler for the QuintessenceElixir application.
  Provides centralized error handling and logging.
  """

  require Logger

  @doc """
  Handle process errors and exceptions.
  """
  def handle_error(reason, stacktrace) do
    Logger.error("Process error: #{inspect(reason)}")
    Logger.error("Stacktrace: #{inspect(stacktrace)}")

    # Could send to monitoring system here
    :ok
  end

  @doc """
  Handle supervisor child termination.
  """
  def handle_child_termination(child_id, reason) do
    Logger.warning("Child process terminated: #{inspect(child_id)}, reason: #{inspect(reason)}")

    # Could implement restart strategies or alerts here
    :ok
  end
end
