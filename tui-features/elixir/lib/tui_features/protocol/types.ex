defmodule TUIFeatures.Protocol.Types do
  @moduledoc """
  Protocol type definitions for the Codex TUI communication system.

  This module defines the core data structures used for communication
  between the TUI and the backend, mirroring the Rust protocol definitions.
  """

  # Basic types
  @type conversation_id :: String.t()
  @type submission_id :: String.t()
  @type call_id :: String.t()
  @type request_id :: term()

  # Transport types
  @type transport_type :: :channel | :tcp | :websocket | :stdio

  # Connection states
  @type connection_state :: :disconnected | :connecting | :connected | :reconnecting | :failed

  # Protocol versions
  @type protocol_version :: String.t()

  # Message priority levels
  @type message_priority :: :low | :normal | :high | :critical

  # Error types
  @type protocol_error :: %{
    type: atom(),
    message: String.t(),
    details: map() | nil,
    timestamp: DateTime.t()
  }

  # Core protocol structures

  defmodule Submission do
    @moduledoc "Submission Queue Entry - requests from user"
    @enforce_keys [:id, :op]
    defstruct [:id, :op]

    @type t :: %__MODULE__{
      id: submission_id(),
      op: TUIFeatures.Protocol.Types.Op.t()
    }
  end

  defmodule Event do
    @moduledoc "Event Queue Entry - events from agent"
    @enforce_keys [:id, :msg]
    defstruct [:id, :msg]

    @type t :: %__MODULE__{
      id: submission_id(),
      msg: TUIFeatures.Protocol.Types.EventMsg.t()
    }
  end

  # Operation types (Op enum from Rust)
  defmodule Op do
    @moduledoc "Submission operation types"
    @type t ::
      {:interrupt}
      | {:user_input, TUIFeatures.Protocol.Types.UserInput.t()}
      | {:user_turn, TUIFeatures.Protocol.Types.UserTurn.t()}
      | {:override_turn_context, TUIFeatures.Protocol.Types.OverrideTurnContext.t()}
      | {:exec_approval, TUIFeatures.Protocol.Types.ExecApproval.t()}
      | {:patch_approval, TUIFeatures.Protocol.Types.PatchApproval.t()}
      | {:add_to_history, TUIFeatures.Protocol.Types.AddToHistory.t()}
      | {:get_history_entry, TUIFeatures.Protocol.Types.GetHistoryEntry.t()}
      | {:get_path}
      | {:list_mcp_tools}
      | {:list_custom_prompts}
      | {:compact}
      | {:shutdown}
  end

  # Event message types (EventMsg enum from Rust)
  defmodule EventMsg do
    @moduledoc "Event message types from agent"
    @type t ::
      {:error, TUIFeatures.Protocol.Types.ErrorEvent.t()}
      | {:task_started, TUIFeatures.Protocol.Types.TaskStartedEvent.t()}
      | {:task_complete, TUIFeatures.Protocol.Types.TaskCompleteEvent.t()}
      | {:token_count, TUIFeatures.Protocol.Types.TokenCountEvent.t()}
      | {:agent_message, TUIFeatures.Protocol.Types.AgentMessageEvent.t()}
      | {:user_message, TUIFeatures.Protocol.Types.UserMessageEvent.t()}
      | {:agent_message_delta, TUIFeatures.Protocol.Types.AgentMessageDeltaEvent.t()}
      | {:agent_reasoning, TUIFeatures.Protocol.Types.AgentReasoningEvent.t()}
      | {:agent_reasoning_delta, TUIFeatures.Protocol.Types.AgentReasoningDeltaEvent.t()}
      | {:agent_reasoning_raw_content, TUIFeatures.Protocol.Types.AgentReasoningRawContentEvent.t()}
      | {:agent_reasoning_raw_content_delta, TUIFeatures.Protocol.Types.AgentReasoningRawContentDeltaEvent.t()}
      | {:agent_reasoning_section_break, TUIFeatures.Protocol.Types.AgentReasoningSectionBreakEvent.t()}
      | {:session_configured, TUIFeatures.Protocol.Types.SessionConfiguredEvent.t()}
      | {:mcp_tool_call_begin, TUIFeatures.Protocol.Types.McpToolCallBeginEvent.t()}
      | {:mcp_tool_call_end, TUIFeatures.Protocol.Types.McpToolCallEndEvent.t()}
      | {:web_search_begin, TUIFeatures.Protocol.Types.WebSearchBeginEvent.t()}
      | {:web_search_end, TUIFeatures.Protocol.Types.WebSearchEndEvent.t()}
      | {:exec_command_begin, TUIFeatures.Protocol.Types.ExecCommandBeginEvent.t()}
      | {:exec_command_output_delta, TUIFeatures.Protocol.Types.ExecCommandOutputDeltaEvent.t()}
      | {:exec_command_end, TUIFeatures.Protocol.Types.ExecCommandEndEvent.t()}
      | {:exec_approval_request, TUIFeatures.Protocol.Types.ExecApprovalRequestEvent.t()}
      | {:apply_patch_approval_request, TUIFeatures.Protocol.Types.ApplyPatchApprovalRequestEvent.t()}
      | {:background_event, TUIFeatures.Protocol.Types.BackgroundEventEvent.t()}
      | {:stream_error, TUIFeatures.Protocol.Types.StreamErrorEvent.t()}
      | {:patch_apply_begin, TUIFeatures.Protocol.Types.PatchApplyBeginEvent.t()}
      | {:patch_apply_end, TUIFeatures.Protocol.Types.PatchApplyEndEvent.t()}
      | {:turn_diff, TUIFeatures.Protocol.Types.TurnDiffEvent.t()}
      | {:get_history_entry_response, TUIFeatures.Protocol.Types.GetHistoryEntryResponseEvent.t()}
      | {:mcp_list_tools_response, TUIFeatures.Protocol.Types.McpListToolsResponseEvent.t()}
      | {:list_custom_prompts_response, TUIFeatures.Protocol.Types.ListCustomPromptsResponseEvent.t()}
      | {:plan_update, TUIFeatures.Protocol.Types.UpdatePlanArgs.t()}
      | {:turn_aborted, TUIFeatures.Protocol.Types.TurnAbortedEvent.t()}
      | {:shutdown_complete}
      | {:conversation_path, TUIFeatures.Protocol.Types.ConversationPathResponseEvent.t()}
  end

  # Input and approval types
  defmodule InputItem do
    @moduledoc "User input item types"
    @type t ::
      {:text, String.t()}
      | {:image, String.t()}
      | {:local_image, Path.t()}
  end

  defmodule AskForApproval do
    @moduledoc "Approval policy for command execution"
    @type t :: :unless_trusted | :on_failure | :on_request | :never
  end

  defmodule SandboxPolicy do
    @moduledoc "Sandbox policy for command execution"
    @type t ::
      :danger_full_access
      | :read_only
      | {:workspace_write, TUIFeatures.Protocol.Types.WorkspaceWritePolicy.t()}
  end

  defmodule WorkspaceWritePolicy do
    @moduledoc "Workspace write policy configuration"
    @enforce_keys [:writable_roots, :network_access, :exclude_tmpdir_env_var, :exclude_slash_tmp]
    defstruct [:writable_roots, :network_access, :exclude_tmpdir_env_var, :exclude_slash_tmp]

    @type t :: %__MODULE__{
      writable_roots: [Path.t()],
      network_access: boolean(),
      exclude_tmpdir_env_var: boolean(),
      exclude_slash_tmp: boolean()
    }
  end

  defmodule ReviewDecision do
    @moduledoc "User decision on approval requests"
    @type t :: :approved | :approved_for_session | :denied | :abort
  end

  # Event payload structures
  defmodule ErrorEvent do
    @moduledoc "Error event payload"
    @enforce_keys [:message]
    defstruct [:message]

    @type t :: %__MODULE__{message: String.t()}
  end

  defmodule TaskStartedEvent do
    @moduledoc "Task started event payload"
    @enforce_keys [:model_context_window]
    defstruct [:model_context_window]

    @type t :: %__MODULE__{model_context_window: integer() | nil}
  end

  defmodule TaskCompleteEvent do
    @moduledoc "Task complete event payload"
    @enforce_keys [:last_agent_message]
    defstruct [:last_agent_message]

    @type t :: %__MODULE__{last_agent_message: String.t() | nil}
  end

  defmodule TokenCountEvent do
    @moduledoc "Token count event payload"
    @enforce_keys [:info]
    defstruct [:info]

    @type t :: %__MODULE__{info: TUIFeatures.Protocol.Types.TokenUsageInfo.t() | nil}
  end

  defmodule TokenUsage do
    @moduledoc "Token usage information"
    @enforce_keys [:input_tokens, :cached_input_tokens, :output_tokens, :reasoning_output_tokens, :total_tokens]
    defstruct [:input_tokens, :cached_input_tokens, :output_tokens, :reasoning_output_tokens, :total_tokens]

    @type t :: %__MODULE__{
      input_tokens: integer(),
      cached_input_tokens: integer(),
      output_tokens: integer(),
      reasoning_output_tokens: integer(),
      total_tokens: integer()
    }
  end

  defmodule TokenUsageInfo do
    @moduledoc "Token usage info with session totals"
    @enforce_keys [:total_token_usage, :last_token_usage, :model_context_window]
    defstruct [:total_token_usage, :last_token_usage, :model_context_window]

    @type t :: %__MODULE__{
      total_token_usage: TUIFeatures.Protocol.Types.TokenUsage.t(),
      last_token_usage: TUIFeatures.Protocol.Types.TokenUsage.t(),
      model_context_window: integer() | nil
    }
  end

  defmodule AgentMessageEvent do
    @moduledoc "Agent message event payload"
    @enforce_keys [:message]
    defstruct [:message]

    @type t :: %__MODULE__{message: String.t()}
  end

  defmodule UserMessageEvent do
    @moduledoc "User message event payload"
    @enforce_keys [:message, :kind, :images]
    defstruct [:message, :kind, :images]

    @type t :: %__MODULE__{
      message: String.t(),
      kind: TUIFeatures.Protocol.Types.InputMessageKind.t() | nil,
      images: [String.t()] | nil
    }
  end

  defmodule InputMessageKind do
    @moduledoc "User input message kind"
    @type t :: :plain | :user_instructions | :environment_context
  end

  defmodule AgentMessageDeltaEvent do
    @moduledoc "Agent message delta event payload"
    @enforce_keys [:delta]
    defstruct [:delta]

    @type t :: %__MODULE__{delta: String.t()}
  end

  defmodule AgentReasoningEvent do
    @moduledoc "Agent reasoning event payload"
    @enforce_keys [:text]
    defstruct [:text]

    @type t :: %__MODULE__{text: String.t()}
  end

  defmodule AgentReasoningDeltaEvent do
    @moduledoc "Agent reasoning delta event payload"
    @enforce_keys [:delta]
    defstruct [:delta]

    @type t :: %__MODULE__{delta: String.t()}
  end

  defmodule AgentReasoningRawContentEvent do
    @moduledoc "Agent reasoning raw content event payload"
    @enforce_keys [:text]
    defstruct [:text]

    @type t :: %__MODULE__{text: String.t()}
  end

  defmodule AgentReasoningRawContentDeltaEvent do
    @moduledoc "Agent reasoning raw content delta event payload"
    @enforce_keys [:delta]
    defstruct [:delta]

    @type t :: %__MODULE__{delta: String.t()}
  end

  defmodule AgentReasoningSectionBreakEvent do
    @moduledoc "Agent reasoning section break event payload"
    @enforce_keys []
    defstruct []

    @type t :: %__MODULE__{}
  end

  defmodule SessionConfiguredEvent do
    @moduledoc "Session configured event payload"
    @enforce_keys [:session_id, :model, :reasoning_effort, :history_log_id, :history_entry_count, :rollout_path]
    defstruct [:session_id, :model, :reasoning_effort, :history_log_id, :history_entry_count, :initial_messages, :rollout_path]

    @type t :: %__MODULE__{
      session_id: conversation_id(),
      model: String.t(),
      reasoning_effort: TUIFeatures.Protocol.Types.ReasoningEffort.t(),
      history_log_id: integer(),
      history_entry_count: integer(),
      initial_messages: [TUIFeatures.Protocol.Types.EventMsg.t()] | nil,
      rollout_path: Path.t()
    }
  end

  defmodule ReasoningEffort do
    @moduledoc "Reasoning effort levels"
    @type t :: :low | :medium | :high
  end

  defmodule ReasoningSummary do
    @moduledoc "Reasoning summary preferences"
    @type t :: :concise | :detailed | :none
  end

  # MCP-related types
  defmodule McpToolCallBeginEvent do
    @moduledoc "MCP tool call begin event payload"
    @enforce_keys [:call_id, :invocation]
    defstruct [:call_id, :invocation]

    @type t :: %__MODULE__{
      call_id: call_id(),
      invocation: TUIFeatures.Protocol.Types.McpInvocation.t()
    }
  end

  defmodule McpToolCallEndEvent do
    @moduledoc "MCP tool call end event payload"
    @enforce_keys [:call_id, :invocation, :duration, :result]
    defstruct [:call_id, :invocation, :duration, :result]

    @type t :: %__MODULE__{
      call_id: call_id(),
      invocation: TUIFeatures.Protocol.Types.McpInvocation.t(),
      duration: non_neg_integer(),
      result: {:ok, term()} | {:error, String.t()}
    }
  end

  defmodule McpInvocation do
    @moduledoc "MCP tool invocation details"
    @enforce_keys [:server, :tool, :arguments]
    defstruct [:server, :tool, :arguments]

    @type t :: %__MODULE__{
      server: String.t(),
      tool: String.t(),
      arguments: map() | nil
    }
  end

  # Command execution types
  defmodule ExecCommandBeginEvent do
    @moduledoc "Command execution begin event payload"
    @enforce_keys [:call_id, :command, :cwd, :parsed_cmd]
    defstruct [:call_id, :command, :cwd, :parsed_cmd]

    @type t :: %__MODULE__{
      call_id: call_id(),
      command: [String.t()],
      cwd: Path.t(),
      parsed_cmd: [TUIFeatures.Protocol.Types.ParsedCommand.t()]
    }
  end

  defmodule ExecCommandOutputDeltaEvent do
    @moduledoc "Command output delta event payload"
    @enforce_keys [:call_id, :stream, :chunk]
    defstruct [:call_id, :stream, :chunk]

    @type t :: %__MODULE__{
      call_id: call_id(),
      stream: TUIFeatures.Protocol.Types.ExecOutputStream.t(),
      chunk: binary()
    }
  end

  defmodule ExecCommandEndEvent do
    @moduledoc "Command execution end event payload"
    @enforce_keys [:call_id, :stdout, :stderr, :exit_code, :duration, :formatted_output]
    defstruct [:call_id, :stdout, :stderr, :aggregated_output, :exit_code, :duration, :formatted_output]

    @type t :: %__MODULE__{
      call_id: call_id(),
      stdout: String.t(),
      stderr: String.t(),
      aggregated_output: String.t(),
      exit_code: integer(),
      duration: non_neg_integer(),
      formatted_output: String.t()
    }
  end

  defmodule ExecOutputStream do
    @moduledoc "Command output stream types"
    @type t :: :stdout | :stderr
  end

  defmodule ParsedCommand do
    @moduledoc "Parsed command information"
    @enforce_keys [:command, :args]
    defstruct [:command, :args]

    @type t :: %__MODULE__{
      command: String.t(),
      args: [String.t()]
    }
  end

  # Approval request types
  defmodule ExecApprovalRequestEvent do
    @moduledoc "Command approval request event payload"
    @enforce_keys [:call_id, :command, :cwd, :reason]
    defstruct [:call_id, :command, :cwd, :reason]

    @type t :: %__MODULE__{
      call_id: call_id(),
      command: [String.t()],
      cwd: Path.t(),
      reason: String.t() | nil
    }
  end

  defmodule ApplyPatchApprovalRequestEvent do
    @moduledoc "Patch approval request event payload"
    @enforce_keys [:call_id, :changes, :reason, :grant_root]
    defstruct [:call_id, :changes, :reason, :grant_root]

    @type t :: %__MODULE__{
      call_id: call_id(),
      changes: %{Path.t() => TUIFeatures.Protocol.Types.FileChange.t()},
      reason: String.t() | nil,
      grant_root: Path.t() | nil
    }
  end

  defmodule FileChange do
    @moduledoc "File change types for patches"
    @type t ::
      {:add, String.t()}
      | {:delete, String.t()}
      | {:update, TUIFeatures.Protocol.Types.FileUpdate.t()}
  end

  defmodule FileUpdate do
    @moduledoc "File update information"
    @enforce_keys [:unified_diff, :move_path]
    defstruct [:unified_diff, :move_path]

    @type t :: %__MODULE__{
      unified_diff: String.t(),
      move_path: Path.t() | nil
    }
  end

  # Other event types
  defmodule BackgroundEventEvent do
    @moduledoc "Background event payload"
    @enforce_keys [:message]
    defstruct [:message]

    @type t :: %__MODULE__{message: String.t()}
  end

  defmodule StreamErrorEvent do
    @moduledoc "Stream error event payload"
    @enforce_keys [:message]
    defstruct [:message]

    @type t :: %__MODULE__{message: String.t()}
  end

  defmodule PatchApplyBeginEvent do
    @moduledoc "Patch apply begin event payload"
    @enforce_keys [:call_id, :auto_approved, :changes]
    defstruct [:call_id, :auto_approved, :changes]

    @type t :: %__MODULE__{
      call_id: call_id(),
      auto_approved: boolean(),
      changes: %{Path.t() => TUIFeatures.Protocol.Types.FileChange.t()}
    }
  end

  defmodule PatchApplyEndEvent do
    @moduledoc "Patch apply end event payload"
    @enforce_keys [:call_id, :stdout, :stderr, :success]
    defstruct [:call_id, :stdout, :stderr, :success]

    @type t :: %__MODULE__{
      call_id: call_id(),
      stdout: String.t(),
      stderr: String.t(),
      success: boolean()
    }
  end

  defmodule TurnDiffEvent do
    @moduledoc "Turn diff event payload"
    @enforce_keys [:unified_diff]
    defstruct [:unified_diff]

    @type t :: %__MODULE__{unified_diff: String.t()}
  end

  defmodule GetHistoryEntryResponseEvent do
    @moduledoc "History entry response event payload"
    @enforce_keys [:offset, :log_id, :entry]
    defstruct [:offset, :log_id, :entry]

    @type t :: %__MODULE__{
      offset: integer(),
      log_id: integer(),
      entry: TUIFeatures.Protocol.Types.HistoryEntry.t() | nil
    }
  end

  defmodule HistoryEntry do
    @moduledoc "History entry information"
    @enforce_keys [:timestamp, :content]
    defstruct [:timestamp, :content]

    @type t :: %__MODULE__{
      timestamp: DateTime.t(),
      content: String.t()
    }
  end

  defmodule McpListToolsResponseEvent do
    @moduledoc "MCP list tools response event payload"
    @enforce_keys [:tools]
    defstruct [:tools]

    @type t :: %__MODULE__{tools: %{String.t() => TUIFeatures.Protocol.Types.McpTool.t()}}
  end

  defmodule McpTool do
    @moduledoc "MCP tool definition"
    @enforce_keys [:name, :description, :input_schema]
    defstruct [:name, :description, :input_schema]

    @type t :: %__MODULE__{
      name: String.t(),
      description: String.t(),
      input_schema: map()
    }
  end

  defmodule ListCustomPromptsResponseEvent do
    @moduledoc "List custom prompts response event payload"
    @enforce_keys [:custom_prompts]
    defstruct [:custom_prompts]

    @type t :: %__MODULE__{custom_prompts: [TUIFeatures.Protocol.Types.CustomPrompt.t()]}
  end

  defmodule CustomPrompt do
    @moduledoc "Custom prompt definition"
    @enforce_keys [:name, :description, :template]
    defstruct [:name, :description, :template]

    @type t :: %__MODULE__{
      name: String.t(),
      description: String.t(),
      template: String.t()
    }
  end

  defmodule UpdatePlanArgs do
    @moduledoc "Plan update arguments"
    @enforce_keys [:plan]
    defstruct [:plan]

    @type t :: %__MODULE__{plan: String.t()}
  end

  defmodule TurnAbortedEvent do
    @moduledoc "Turn aborted event payload"
    @enforce_keys [:reason]
    defstruct [:reason]

    @type t :: %__MODULE__{reason: TUIFeatures.Protocol.Types.TurnAbortReason.t()}
  end

  defmodule TurnAbortReason do
    @moduledoc "Turn abort reason types"
    @type t :: :interrupted | :replaced
  end

  defmodule ConversationPathResponseEvent do
    @moduledoc "Conversation path response event payload"
    @enforce_keys [:conversation_id, :path]
    defstruct [:conversation_id, :path]

    @type t :: %__MODULE__{
      conversation_id: conversation_id(),
      path: Path.t()
    }
  end

  # Complex operation types
  defmodule UserInput do
    @moduledoc "User input operation payload"
    @enforce_keys [:items]
    defstruct [:items]

    @type t :: %__MODULE__{items: [TUIFeatures.Protocol.Types.InputItem.t()]}
  end

  defmodule UserTurn do
    @moduledoc "User turn operation payload"
    @enforce_keys [:items, :cwd, :approval_policy, :sandbox_policy, :model, :effort, :summary]
    defstruct [:items, :cwd, :approval_policy, :sandbox_policy, :model, :effort, :summary]

    @type t :: %__MODULE__{
      items: [TUIFeatures.Protocol.Types.InputItem.t()],
      cwd: Path.t(),
      approval_policy: TUIFeatures.Protocol.Types.AskForApproval.t(),
      sandbox_policy: TUIFeatures.Protocol.Types.SandboxPolicy.t(),
      model: String.t(),
      effort: TUIFeatures.Protocol.Types.ReasoningEffort.t(),
      summary: TUIFeatures.Protocol.Types.ReasoningSummary.t()
    }
  end

  defmodule OverrideTurnContext do
    @moduledoc "Override turn context operation payload"
    @enforce_keys []
    defstruct [:cwd, :approval_policy, :sandbox_policy, :model, :effort, :summary]

    @type t :: %__MODULE__{
      cwd: Path.t() | nil,
      approval_policy: TUIFeatures.Protocol.Types.AskForApproval.t() | nil,
      sandbox_policy: TUIFeatures.Protocol.Types.SandboxPolicy.t() | nil,
      model: String.t() | nil,
      effort: TUIFeatures.Protocol.Types.ReasoningEffort.t() | nil,
      summary: TUIFeatures.Protocol.Types.ReasoningSummary.t() | nil
    }
  end

  defmodule ExecApproval do
    @moduledoc "Execution approval operation payload"
    @enforce_keys [:id, :decision]
    defstruct [:id, :decision]

    @type t :: %__MODULE__{
      id: submission_id(),
      decision: TUIFeatures.Protocol.Types.ReviewDecision.t()
    }
  end

  defmodule PatchApproval do
    @moduledoc "Patch approval operation payload"
    @enforce_keys [:id, :decision]
    defstruct [:id, :decision]

    @type t :: %__MODULE__{
      id: submission_id(),
      decision: TUIFeatures.Protocol.Types.ReviewDecision.t()
    }
  end

  defmodule AddToHistory do
    @moduledoc "Add to history operation payload"
    @enforce_keys [:text]
    defstruct [:text]

    @type t :: %__MODULE__{text: String.t()}
  end

  defmodule GetHistoryEntry do
    @moduledoc "Get history entry operation payload"
    @enforce_keys [:offset, :log_id]
    defstruct [:offset, :log_id]

    @type t :: %__MODULE__{
      offset: integer(),
      log_id: integer()
    }
  end

  # Web search types
  defmodule WebSearchBeginEvent do
    @moduledoc "Web search begin event payload"
    @enforce_keys [:call_id]
    defstruct [:call_id]

    @type t :: %__MODULE__{call_id: call_id()}
  end

  defmodule WebSearchEndEvent do
    @moduledoc "Web search end event payload"
    @enforce_keys [:call_id, :query]
    defstruct [:call_id, :query]

    @type t :: %__MODULE__{
      call_id: call_id(),
      query: String.t()
    }
  end
end
