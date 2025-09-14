defmodule TUIFeatures.Search.FileSearch do
  @moduledoc """
  FileSearch module for fuzzy filename search with @ trigger.

  Provides real-time fuzzy search through the file system with caching,
  supporting Tab/Enter selection and Esc cancellation.
  """

  use GenServer

  alias TUIFeatures.Search.FileSearch

  defstruct [
    :search_term,
    :results,
    :selected_index,
    :cache,
    :search_task,
    :active
  ]

  @doc """
  Starts the FileSearch GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initializes the FileSearch state.
  """
  def init(_opts) do
    {:ok, %FileSearch{
      search_term: "",
      results: [],
      selected_index: 0,
      cache: %{},
      search_task: nil,
      active: false
    }}
  end

  @doc """
  Activates file search with the given trigger character.
  """
  def activate(trigger \\ "@") do
    GenServer.call(__MODULE__, {:activate, trigger})
  end

  @doc """
  Updates the search term and triggers fuzzy search.
  """
  def update_search(term) do
    GenServer.call(__MODULE__, {:update_search, term})
  end

  @doc """
  Selects the current result and returns the file path.
  """
  def select_current do
    GenServer.call(__MODULE__, :select_current)
  end

  @doc """
  Moves selection up.
  """
  def select_up do
    GenServer.call(__MODULE__, :select_up)
  end

  @doc """
  Moves selection down.
  """
  def select_down do
    GenServer.call(__MODULE__, :select_down)
  end

  @doc """
  Cancels the search.
  """
  def cancel do
    GenServer.call(__MODULE__, :cancel)
  end

  @doc """
  Gets the current search state.
  """
  def get_state do
    GenServer.call(__MODULE__, :get_state)
  end

  # Server callbacks

  def handle_call({:activate, _trigger}, _from, state) do
    new_state = %FileSearch{state | active: true, search_term: "", results: [], selected_index: 0}
    {:reply, :ok, new_state}
  end

  def handle_call({:update_search, term}, _from, state) do
    # Cancel existing search task
    if state.search_task do
      Task.shutdown(state.search_task, :brutal_kill)
    end

    new_state = %FileSearch{state | search_term: term, selected_index: 0}

    if String.length(term) >= 2 do
      # Start new search task
      task = Task.async(fn -> perform_search(term, state.cache) end)
      new_state = %FileSearch{new_state | search_task: task}
    else
      new_state = %FileSearch{new_state | results: []}
    end

    {:reply, :ok, new_state}
  end

  def handle_call(:select_current, _from, state) do
    if state.results != [] and state.selected_index < length(state.results) do
      selected = Enum.at(state.results, state.selected_index)
      {:reply, selected, %FileSearch{state | active: false}}
    else
      {:reply, nil, state}
    end
  end

  def handle_call(:select_up, _from, state) do
    new_index = max(0, state.selected_index - 1)
    {:reply, :ok, %FileSearch{state | selected_index: new_index}}
  end

  def handle_call(:select_down, _from, state) do
    max_index = length(state.results) - 1
    new_index = min(max_index, state.selected_index + 1)
    {:reply, :ok, %FileSearch{state | selected_index: new_index}}
  end

  def handle_call(:cancel, _from, state) do
    # Cancel search task
    if state.search_task do
      Task.shutdown(state.search_task, :brutal_kill)
    end
    {:reply, :ok, %FileSearch{state | active: false, search_term: "", results: []}}
  end

  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state) do
    # Search task completed
    {:noreply, %FileSearch{state | search_task: nil}}
  end

  def handle_info({task_ref, results}, state) when is_reference(task_ref) do
    # Search results received
    new_state = %FileSearch{state | results: results, search_task: nil}
    {:noreply, new_state}
  end

  # Private functions

  @doc """
  Performs fuzzy search through the file system.
  """
  defp perform_search(term, cache) do
    # Get current directory
    cwd = System.cwd!()

    # Check cache first
    cache_key = {cwd, term}
    case Map.get(cache, cache_key) do
      nil ->
        # Perform search
        results = search_files(cwd, term)
        # Update cache (in a real implementation, you'd want to limit cache size)
        # For now, just return results
        results
      cached_results ->
        cached_results
    end
  end

  @doc """
  Searches for files matching the fuzzy term.
  """
  defp search_files(root_dir, term) do
    # Simple recursive file search
    do_search_files(root_dir, term, [])
    |> Enum.take(50)  # Limit results
  end

  defp do_search_files(dir, term, acc) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.reduce(entries, acc, fn entry, acc ->
          full_path = Path.join(dir, entry)

          cond do
            File.dir?(full_path) and not hidden?(entry) ->
              # Recurse into directory
              do_search_files(full_path, term, acc)
            File.regular?(full_path) and fuzzy_match?(entry, term) ->
              [full_path | acc]
            true ->
              acc
          end
        end)
      {:error, _} ->
        acc
    end
  end

  @doc """
  Checks if a filename matches the search term using fuzzy matching.
  """
  defp fuzzy_match?(filename, term) do
    # Simple fuzzy match: check if all characters in term appear in order
    term_chars = String.graphemes(term)
    filename_chars = String.graphemes(filename)

    do_fuzzy_match?(filename_chars, term_chars)
  end

  defp do_fuzzy_match?(_filename_chars, []), do: true
  defp do_fuzzy_match?([], _term_chars), do: false
  defp do_fuzzy_match?([f | filename_rest], [t | term_rest]) when f == t do
    do_fuzzy_match?(filename_rest, term_rest)
  end
  defp do_fuzzy_match?([_f | filename_rest], term_chars) do
    do_fuzzy_match?(filename_rest, term_chars)
  end

  @doc """
  Checks if a directory/file is hidden.
  """
  defp hidden?(name) do
    String.starts_with?(name, ".")
  end
end
