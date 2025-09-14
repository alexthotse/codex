defmodule QuintessenceTUI.Ports.FileOperations do
  @moduledoc "Port for file system operations"

  @type file_info :: %{path: String.t(), size: integer(), type: atom()}
  @type search_result :: [file_info()]
  @type operation_result :: {:ok, term()} | {:error, term()}

  @callback search_files(pattern :: String.t(), directory :: String.t()) :: operation_result()
  @callback read_file(path :: String.t()) :: operation_result()
  @callback get_file_info(path :: String.t()) :: operation_result()
  @callback list_directory(path :: String.t()) :: operation_result()
end
