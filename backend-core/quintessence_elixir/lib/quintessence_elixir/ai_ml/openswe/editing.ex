defmodule QuintessenceElixir.AI.ML.OpenSWE.Editing do
  @moduledoc """
  Advanced Editing Features for OpenSWE framework.

  Provides sophisticated code editing capabilities including:
  - Multi-file code modifications
  - Refactoring across modules
  - AI-powered search and replace
  - Automated code formatting
  - Intelligent code transformations
  """

  use GenServer
  require Logger

  defmodule EditOperation do
    @moduledoc "Structure for edit operations"
    defstruct [
      :type,
      :file_path,
      :line_number,
      :old_content,
      :new_content,
      :context,
      :metadata
    ]
  end

  defmodule EditResult do
    @moduledoc "Structure for edit results"
    defstruct [
      :operations,
      :affected_files,
      :changes_summary,
      :warnings,
      :errors,
      :rollback_info,
      :edited_at
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Apply multiple edit operations across files.
  """
  def apply_operations(operations, opts \\ []) do
    GenServer.call(__MODULE__, {:apply_operations, operations, opts}, :infinity)
  end

  @doc """
  Perform AI-powered search and replace.
  """
  def ai_search_replace(search_pattern, replacement, files, opts \\ []) do
    GenServer.call(__MODULE__, {:ai_search_replace, search_pattern, replacement, files, opts}, :infinity)
  end

  @doc """
  Refactor code across multiple files.
  """
  def refactor_across_files(refactoring_type, files, opts \\ []) do
    GenServer.call(__MODULE__, {:refactor_across_files, refactoring_type, files, opts}, :infinity)
  end

  @doc """
  Format code in multiple files.
  """
  def format_files(files, language \\ :auto, opts \\ []) do
    GenServer.call(__MODULE__, {:format_files, files, language, opts})
  end

  @doc """
  Apply intelligent code transformations.
  """
  def transform_code(transformations, files, opts \\ []) do
    GenServer.call(__MODULE__, {:transform_code, transformations, files, opts}, :infinity)
  end

  @doc """
  Create a backup before editing.
  """
  def create_backup(files, opts \\ []) do
    GenServer.call(__MODULE__, {:create_backup, files, opts})
  end

  @doc """
  Rollback changes from a backup.
  """
  def rollback_changes(backup_id, opts \\ []) do
    GenServer.call(__MODULE__, {:rollback_changes, backup_id, opts})
  end

  @doc """
  Get editing history.
  """
  def get_edit_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_edit_history, opts})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting Advanced Editing Engine")

    # Initialize edit history and backup storage
    :ets.new(:edit_history, [:named_table, :ordered_set, :protected])
    :ets.new(:edit_backups, [:named_table, :set, :protected])

    {:ok, %{
      backup_dir: Keyword.get(opts, :backup_dir, "/tmp/codex_backups"),
      max_history: Keyword.get(opts, :max_history, 1000),
      ai_enabled: Keyword.get(opts, :ai_enabled, true)
    }}
  end

  @impl true
  def handle_call({:apply_operations, operations, opts}, _from, state) do
    result = execute_operations(operations, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:ai_search_replace, search_pattern, replacement, files, opts}, _from, state) do
    result = perform_ai_search_replace(search_pattern, replacement, files, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:refactor_across_files, refactoring_type, files, opts}, _from, state) do
    result = perform_cross_file_refactoring(refactoring_type, files, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:format_files, files, language, opts}, _from, state) do
    result = format_multiple_files(files, language, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:transform_code, transformations, files, opts}, _from, state) do
    result = apply_code_transformations(transformations, files, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:create_backup, files, opts}, _from, state) do
    backup_id = create_file_backups(files, opts, state)
    {:reply, {:ok, backup_id}, state}
  end

  @impl true
  def handle_call({:rollback_changes, backup_id, opts}, _from, state) do
    result = restore_from_backup(backup_id, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_edit_history, opts}, _from, state) do
    history = retrieve_edit_history(opts, state)
    {:reply, {:ok, history}, state}
  end

  # Edit Operation Functions

  defp execute_operations(operations, opts, state) do
    Logger.info("Executing #{length(operations)} edit operations")

    # Create backup if requested
    backup_id = if opts[:create_backup], do: create_file_backups(get_unique_files(operations), opts, state)

    # Group operations by file
    operations_by_file = Enum.group_by(operations, & &1.file_path)

    # Execute operations file by file
    results = Enum.map(operations_by_file, fn {file_path, file_operations} ->
      execute_file_operations(file_path, file_operations, opts)
    end)

    # Collect results
    successful_ops = Enum.flat_map(results, & &1.successful || [])
    failed_ops = Enum.flat_map(results, & &1.failed || [])
    warnings = Enum.flat_map(results, & &1.warnings || [])

    # Record in history
    record_edit_history(operations, results, state)

    %EditResult{
      operations: %{successful: successful_ops, failed: failed_ops},
      affected_files: get_unique_files(operations),
      changes_summary: generate_changes_summary(successful_ops),
      warnings: warnings,
      errors: if(length(failed_ops) > 0, do: ["#{length(failed_ops)} operations failed"], else: []),
      rollback_info: if(backup_id, do: %{backup_id: backup_id}, else: nil),
      edited_at: DateTime.utc_now()
    }
  end

  defp execute_file_operations(file_path, operations, opts) do
    case File.read(file_path) do
      {:ok, content} ->
        # Sort operations by line number
        sorted_ops = Enum.sort_by(operations, & &1.line_number)

        # Apply operations to content
        {new_content, successful, failed} = apply_operations_to_content(content, sorted_ops, file_path)

        # Write back to file if there are changes
        if new_content != content do
          case File.write(file_path, new_content) do
            :ok ->
              Logger.info("Successfully edited #{file_path}")
              %{successful: successful, failed: failed, warnings: []}
            {:error, reason} ->
              Logger.error("Failed to write #{file_path}: #{inspect(reason)}")
              %{successful: [], failed: operations ++ [%{file: file_path, error: reason}], warnings: []}
          end
        else
          %{successful: successful, failed: failed, warnings: ["No changes made to #{file_path}"]}
        end

      {:error, reason} ->
        Logger.error("Failed to read #{file_path}: #{inspect(reason)}")
        %{successful: [], failed: operations, warnings: ["Could not read file: #{reason}"]}
    end
  end

  defp apply_operations_to_content(content, operations, file_path) do
    lines = String.split(content, "\n")

    {new_lines, successful, failed} = Enum.reduce(operations, {lines, [], []}, fn operation, {lines_acc, success_acc, fail_acc} ->
      case apply_single_operation(lines_acc, operation) do
        {:ok, updated_lines} ->
          {updated_lines, [operation | success_acc], fail_acc}
        {:error, reason} ->
          Logger.warning("Failed to apply operation in #{file_path}: #{inspect(reason)}")
          {lines_acc, success_acc, [Map.put(operation, :error, reason) | fail_acc]}
      end
    end)

    {Enum.join(new_lines, "\n"), successful, failed}
  end

  defp apply_single_operation(lines, operation) do
    case operation.type do
      :replace ->
        replace_operation(lines, operation)
      :insert ->
        insert_operation(lines, operation)
      :delete ->
        delete_operation(lines, operation)
      :modify ->
        modify_operation(lines, operation)
      _ ->
        {:error, {:unknown_operation_type, operation.type}}
    end
  end

  defp replace_operation(lines, operation) do
    line_idx = operation.line_number - 1

    if line_idx >= 0 and line_idx < length(lines) do
      old_line = Enum.at(lines, line_idx)

      # Check if old content matches (if specified)
      if operation.old_content == nil or String.contains?(old_line, operation.old_content) do
        new_lines = List.replace_at(lines, line_idx, operation.new_content)
        {:ok, new_lines}
      else
        {:error, {:content_mismatch, old_line, operation.old_content}}
      end
    else
      {:error, :line_out_of_bounds}
    end
  end

  defp insert_operation(lines, operation) do
    line_idx = operation.line_number - 1

    if line_idx >= 0 and line_idx <= length(lines) do
      new_lines = List.insert_at(lines, line_idx, operation.new_content)
      {:ok, new_lines}
    else
      {:error, :line_out_of_bounds}
    end
  end

  defp delete_operation(lines, operation) do
    line_idx = operation.line_number - 1

    if line_idx >= 0 and line_idx < length(lines) do
      old_line = Enum.at(lines, line_idx)

      # Check if old content matches (if specified)
      if operation.old_content == nil or String.contains?(old_line, operation.old_content) do
        new_lines = List.delete_at(lines, line_idx)
        {:ok, new_lines}
      else
        {:error, {:content_mismatch, old_line, operation.old_content}}
      end
    else
      {:error, :line_out_of_bounds}
    end
  end

  defp modify_operation(lines, operation) do
    # Generic modification - delegate to replace for now
    replace_operation(lines, operation)
  end

  # AI-Powered Search and Replace

  defp perform_ai_search_replace(search_pattern, replacement, files, opts, state) do
    Logger.info("Performing AI-powered search and replace across #{length(files)} files")

    if state.ai_enabled do
      # Use AI to understand the search pattern and generate intelligent replacements
      ai_context = """
      Analyze this search and replace request:

      Search Pattern: #{search_pattern}
      Replacement: #{replacement}
      Files: #{Enum.join(files, ", ")}

      Generate specific edit operations for each file that match the search pattern.
      Consider context, syntax, and potential side effects.
      """

      case QuintessenceElixir.AI.ML.generate_text(ai_context, model: "gpt-4") do
        {:ok, response} ->
          # Parse AI response to extract operations
          operations = parse_ai_operations(response.content, files)
          execute_operations(operations, opts, state)

        {:error, reason} ->
          Logger.error("AI search-replace failed: #{inspect(reason)}")
          perform_fallback_search_replace(search_pattern, replacement, files, opts, state)
      end
    else
      perform_fallback_search_replace(search_pattern, replacement, files, opts, state)
    end
  end

  defp parse_ai_operations(ai_response, files) do
    # Parse AI response to extract edit operations
    # This is a simplified implementation
    Enum.flat_map(files, fn file ->
      # For each file, create operations based on AI analysis
      [%EditOperation{
        type: :replace,
        file_path: file,
        line_number: 1,  # Would be determined by AI
        old_content: "old content",  # Would be determined by AI
        new_content: "new content",  # Would be determined by AI
        context: %{ai_generated: true},
        metadata: %{ai_response: ai_response}
      }]
    end)
  end

  defp perform_fallback_search_replace(search_pattern, replacement, files, opts, state) do
    Logger.info("Using fallback search and replace")

    operations = Enum.flat_map(files, fn file_path ->
      case File.read(file_path) do
        {:ok, content} ->
          lines = String.split(content, "\n")

          # Find lines containing the search pattern
          Enum.with_index(lines)
          |> Enum.filter(fn {line, _idx} -> String.contains?(line, search_pattern) end)
          |> Enum.map(fn {line, idx} ->
            %EditOperation{
              type: :replace,
              file_path: file_path,
              line_number: idx + 1,
              old_content: line,
              new_content: String.replace(line, search_pattern, replacement),
              context: %{fallback: true},
              metadata: %{}
            }
          end)

        {:error, _reason} ->
          []
      end
    end)

    execute_operations(operations, opts, state)
  end

  # Cross-file Refactoring

  defp perform_cross_file_refactoring(refactoring_type, files, opts, state) do
    Logger.info("Performing cross-file refactoring: #{refactoring_type}")

    case refactoring_type do
      :rename_function ->
        perform_rename_function_refactoring(files, opts, state)
      :extract_module ->
        perform_extract_module_refactoring(files, opts, state)
      :move_function ->
        perform_move_function_refactoring(files, opts, state)
      :update_imports ->
        perform_update_imports_refactoring(files, opts, state)
      _ ->
        %EditResult{
          operations: %{successful: [], failed: []},
          affected_files: [],
          changes_summary: "Unknown refactoring type: #{refactoring_type}",
          warnings: ["Unsupported refactoring type"],
          errors: ["Unknown refactoring type"],
          rollback_info: nil,
          edited_at: DateTime.utc_now()
        }
    end
  end

  defp perform_rename_function_refactoring(files, opts, state) do
    old_name = opts[:old_name]
    new_name = opts[:new_name]

    if old_name && new_name do
      operations = Enum.flat_map(files, fn file_path ->
        case File.read(file_path) do
          {:ok, content} ->
            # Find all occurrences of the function name
            occurrences = Regex.scan(~r/\b#{Regex.escape(old_name)}\b/, content)

            if length(occurrences) > 0 do
              lines = String.split(content, "\n")

              # Create operations for each occurrence
              Enum.with_index(lines)
              |> Enum.filter(fn {line, _idx} -> String.contains?(line, old_name) end)
              |> Enum.map(fn {line, idx} ->
                %EditOperation{
                  type: :replace,
                  file_path: file_path,
                  line_number: idx + 1,
                  old_content: line,
                  new_content: String.replace(line, old_name, new_name),
                  context: %{refactoring: :rename_function},
                  metadata: %{old_name: old_name, new_name: new_name}
                }
              end)
            else
              []
            end

          {:error, _reason} -> []
        end
      end)

      execute_operations(operations, opts, state)
    else
      %EditResult{
        operations: %{successful: [], failed: []},
        affected_files: [],
        changes_summary: "Missing old_name or new_name for rename function refactoring",
        warnings: ["Required parameters missing"],
        errors: ["Invalid refactoring parameters"],
        rollback_info: nil,
        edited_at: DateTime.utc_now()
      }
    end
  end

  defp perform_extract_module_refactoring(files, opts, state) do
    # Implementation for extracting code into a new module
    %EditResult{
      operations: %{successful: [], failed: []},
      affected_files: files,
      changes_summary: "Extract module refactoring not yet implemented",
      warnings: ["Feature not implemented"],
      errors: [],
      rollback_info: nil,
      edited_at: DateTime.utc_now()
    }
  end

  defp perform_move_function_refactoring(files, opts, state) do
    # Implementation for moving functions between files
    %EditResult{
      operations: %{successful: [], failed: []},
      affected_files: files,
      changes_summary: "Move function refactoring not yet implemented",
      warnings: ["Feature not implemented"],
      errors: [],
      rollback_info: nil,
      edited_at: DateTime.utc_now()
    }
  end

  defp perform_update_imports_refactoring(files, opts, state) do
    # Implementation for updating import statements
    %EditResult{
      operations: %{successful: [], failed: []},
      affected_files: files,
      changes_summary: "Update imports refactoring not yet implemented",
      warnings: ["Feature not implemented"],
      errors: [],
      rollback_info: nil,
      edited_at: DateTime.utc_now()
    }
  end

  # Code Formatting

  defp format_multiple_files(files, language, opts, state) do
    Logger.info("Formatting #{length(files)} files")

    results = Enum.map(files, fn file_path ->
      format_single_file(file_path, language, opts)
    end)

    successful = Enum.filter(results, & &1.success)
    failed = Enum.filter(results, & &1.error)

    %EditResult{
      operations: %{successful: successful, failed: failed},
      affected_files: files,
      changes_summary: "Formatted #{length(successful)} files successfully",
      warnings: [],
      errors: Enum.map(failed, & &1.error),
      rollback_info: nil,
      edited_at: DateTime.utc_now()
    }
  end

  defp format_single_file(file_path, language, opts) do
    detected_language = detect_language_from_file(file_path, language)

    case detected_language do
      :elixir ->
        format_elixir_file(file_path, opts)
      :python ->
        format_python_file(file_path, opts)
      :javascript ->
        format_javascript_file(file_path, opts)
      :rust ->
        format_rust_file(file_path, opts)
      _ ->
        %{success: false, error: "Unsupported language for formatting: #{detected_language}"}
    end
  end

  defp format_elixir_file(file_path, opts) do
    # Use mix format for Elixir files
    case System.cmd("mix", ["format", file_path]) do
      {_, 0} -> %{success: true, file: file_path}
      {error, _} -> %{success: false, error: error, file: file_path}
    end
  end

  defp format_python_file(file_path, opts) do
    # Use black for Python files
    case System.cmd("black", [file_path]) do
      {_, 0} -> %{success: true, file: file_path}
      {error, _} -> %{success: false, error: error, file: file_path}
    end
  end

  defp format_javascript_file(file_path, opts) do
    # Use prettier for JavaScript files
    case System.cmd("prettier", ["--write", file_path]) do
      {_, 0} -> %{success: true, file: file_path}
      {error, _} -> %{success: false, error: error, file: file_path}
    end
  end

  defp format_rust_file(file_path, opts) do
    # Use rustfmt for Rust files
    case System.cmd("rustfmt", [file_path]) do
      {_, 0} -> %{success: true, file: file_path}
      {error, _} -> %{success: false, error: error, file: file_path}
    end
  end

  # Code Transformations

  defp apply_code_transformations(transformations, files, opts, state) do
    Logger.info("Applying #{length(transformations)} code transformations")

    operations = Enum.flat_map(transformations, fn transformation ->
      apply_single_transformation(transformation, files, opts)
    end)

    execute_operations(operations, opts, state)
  end

  defp apply_single_transformation(transformation, files, opts) do
    case transformation.type do
      :add_logging ->
        generate_logging_operations(files, transformation, opts)
      :add_error_handling ->
        generate_error_handling_operations(files, transformation, opts)
      :optimize_performance ->
        generate_performance_operations(files, transformation, opts)
      :add_type_hints ->
        generate_type_hint_operations(files, transformation, opts)
      _ ->
        []
    end
  end

  # Backup and Rollback

  defp create_file_backups(files, opts, state) do
    backup_id = generate_backup_id()
    backup_path = Path.join(state.backup_dir, backup_id)

    # Create backup directory
    File.mkdir_p!(backup_path)

    # Copy files to backup
    Enum.each(files, fn file_path ->
      backup_file = Path.join(backup_path, Path.basename(file_path))
      case File.cp(file_path, backup_file) do
        :ok -> :ok
        {:error, reason} ->
          Logger.error("Failed to backup #{file_path}: #{inspect(reason)}")
      end
    end)

    # Store backup info
    :ets.insert(:edit_backups, {backup_id, %{
      files: files,
      backup_path: backup_path,
      created_at: DateTime.utc_now(),
      opts: opts
    }})

    backup_id
  end

  defp restore_from_backup(backup_id, opts, state) do
    case :ets.lookup(:edit_backups, backup_id) do
      [{^backup_id, backup_info}] ->
        results = Enum.map(backup_info.files, fn original_file ->
          backup_file = Path.join(backup_info.backup_path, Path.basename(original_file))

          case File.cp(backup_file, original_file) do
            :ok ->
              Logger.info("Restored #{original_file} from backup")
              %{success: true, file: original_file}
            {:error, reason} ->
              Logger.error("Failed to restore #{original_file}: #{inspect(reason)}")
              %{success: false, file: original_file, error: reason}
          end
        end)

        successful = Enum.filter(results, & &1.success)
        failed = Enum.filter(results, &!&1.success)

        if length(failed) == 0 do
          {:ok, "Successfully restored #{length(successful)} files"}
        else
          {:error, "Failed to restore #{length(failed)} files"}
        end

      [] ->
        {:error, "Backup not found: #{backup_id}"}
    end
  end

  # History Management

  defp record_edit_history(operations, results, state) do
    history_entry = %{
      id: generate_history_id(),
      operations: operations,
      results: results,
      timestamp: DateTime.utc_now()
    }

    :ets.insert(:edit_history, {history_entry.id, history_entry})

    # Clean up old history entries
    cleanup_old_history(state.max_history)
  end

  defp retrieve_edit_history(opts, state) do
    limit = opts[:limit] || 50

    :ets.tab2list(:edit_history)
    |> Enum.sort_by(fn {_id, entry} -> entry.timestamp end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {_id, entry} -> entry end)
  end

  # Utility Functions

  defp get_unique_files(operations) do
    operations
    |> Enum.map(& &1.file_path)
    |> Enum.uniq()
  end

  defp generate_changes_summary(operations) do
    files_affected = length(get_unique_files(operations))
    operations_count = length(operations)

    "Modified #{operations_count} operations across #{files_affected} files"
  end

  defp detect_language_from_file(file_path, :auto) do
    ext = Path.extname(file_path)

    case ext do
      ".ex" -> :elixir
      ".exs" -> :elixir
      ".py" -> :python
      ".js" -> :javascript
      ".ts" -> :typescript
      ".rs" -> :rust
      ".go" -> :go
      ".java" -> :java
      _ -> :unknown
    end
  end

  defp detect_language_from_file(_file_path, language), do: language

  defp generate_backup_id do
    timestamp = System.system_time(:millisecond)
    "backup_#{timestamp}_#{:rand.uniform(10000)}"
  end

  defp generate_history_id do
    timestamp = System.system_time(:millisecond)
    "history_#{timestamp}_#{:rand.uniform(10000)}"
  end

  defp cleanup_old_history(max_history) do
    history_count = :ets.info(:edit_history, :size)

    if history_count > max_history do
      # Remove oldest entries
      entries_to_remove = history_count - max_history

      :ets.tab2list(:edit_history)
      |> Enum.sort_by(fn {_id, entry} -> entry.timestamp end)
      |> Enum.take(entries_to_remove)
      |> Enum.each(fn {id, _entry} ->
        :ets.delete(:edit_history, id)
      end)
    end
  end

  # Placeholder implementations for transformation generators

  defp generate_logging_operations(_files, _transformation, _opts), do: []
  defp generate_error_handling_operations(_files, _transformation, _opts), do: []
  defp generate_performance_operations(_files, _transformation, _opts), do: []
  defp generate_type_hint_operations(_files, _transformation, _opts), do: []
end
