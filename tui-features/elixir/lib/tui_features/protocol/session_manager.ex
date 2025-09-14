defmodule TUIFeatures.Protocol.SessionManager do
  @moduledoc """
  Session manager for handling session lifecycle and configuration.

  This module manages session initialization, configuration loading and overrides,
  operation submission, and session state tracking.
  """

  use GenServer
  require Logger

  alias TUIFeatures.Protocol.Types
  alias TUIFeatures.Protocol.ProtocolClient

  # Client API

  @doc """
  Starts the session manager.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initializes a new session with the given configuration.
  """
  @spec init_session(map()) :: {:ok, Types.conversation_id()} | {:error, term()}
  def init_session(config) do
    GenServer.call(__MODULE__, {:init_session, config})
  end

  @doc """
  Gets the current session state.
  """
  @spec get_session_state() :: map()
  def get_session_state do
    GenServer.call(__MODULE__, :get_session_state)
  end

  @doc """
  Submits a user input operation.
  """
  @spec submit_user_input([Types.InputItem.t()], keyword()) :: :ok | {:error, term()}
  def submit_user_input(items, opts \\ []) do
    GenServer.call(__MODULE__, {:submit_user_input, items, opts})
  end

  @doc """
  Submits an interrupt operation.
  """
  @spec submit_interrupt() :: :ok | {:error, term()}
  def submit_interrupt do
    GenServer.call(__MODULE__, :submit_interrupt)
  end

  @doc """
  Submits an approval decision.
  """
  @spec submit_approval(String.t(), Types.ReviewDecision.t()) :: :ok | {:error, term()}
  def submit_approval(submission_id, decision) do
    GenServer.call(__MODULE__, {:submit_approval, submission_id, decision})
  end

  @doc """
  Updates session configuration.
  """
  @spec update_config(map()) :: :ok | {:error, term()}
  def update_config(config) do
    GenServer.call(__MODULE__, {:update_config, config})
  end

  @doc """
  Gets the current session configuration.
  """
  @spec get_config() :: map()
  def get_config do
    GenServer.call(__MODULE__, :get_config)
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    state = %{
      session_id: nil,
      config: %{
        model: "codex-mini-latest",
        approval_policy: :on_request,
        sandbox_policy: :workspace_write,
        reasoning_effort: :medium,
        reasoning_summary: :concise,
        cwd: File.cwd!()
      },
      session_state: :uninitialized,
      pending_submissions: %{},
      submission_counter: 0,
      last_activity: nil
    }

    Logger.info("SessionManager initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:init_session, config}, _from, state) do
    case state.session_state do
      :uninitialized ->
        session_id = generate_session_id()
        merged_config = Map.merge(state.config, config)

        # Create session initialization submission
        submission = %Types.Submission{
          id: generate_submission_id(state),
          op: {:user_turn, %Types.UserTurn{
            items: [],
            cwd: merged_config.cwd,
            approval_policy: merged_config.approval_policy,
            sandbox_policy: merged_config.sandbox_policy,
            model: merged_config.model,
            effort: merged_config.reasoning_effort,
            summary: merged_config.reasoning_summary
          }}
        }

        case ProtocolClient.send_submission(submission) do
          :ok ->
            new_state = %{state |
              session_id: session_id,
              config: merged_config,
              session_state: :initializing,
              last_activity: DateTime.utc_now(),
              submission_counter: state.submission_counter + 1,
              pending_submissions: Map.put(state.pending_submissions, submission.id, submission)
            }
            Logger.info("Session initialized: #{session_id}")
            {:reply, {:ok, session_id}, new_state}

          {:error, reason} ->
            Logger.error("Failed to initialize session: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      _ ->
        {:reply, {:error, :session_already_initialized}, state}
    end
  end

  @impl true
  def handle_call(:get_session_state, _from, state) do
    session_info = %{
      session_id: state.session_id,
      state: state.session_state,
      config: state.config,
      pending_submissions: map_size(state.pending_submissions),
      last_activity: state.last_activity
    }
    {:reply, session_info, state}
  end

  @impl true
  def handle_call({:submit_user_input, items, opts}, _from, state) do
    case state.session_state do
      :active ->
        cwd = Keyword.get(opts, :cwd, state.config.cwd)
        approval_policy = Keyword.get(opts, :approval_policy, state.config.approval_policy)
        sandbox_policy = Keyword.get(opts, :sandbox_policy, state.config.sandbox_policy)
        model = Keyword.get(opts, :model, state.config.model)
        effort = Keyword.get(opts, :effort, state.config.reasoning_effort)
        summary = Keyword.get(opts, :summary, state.config.reasoning_summary)

        submission = %Types.Submission{
          id: generate_submission_id(state),
          op: {:user_input, %Types.UserInput{items: items}}
        }

        case ProtocolClient.send_submission(submission) do
          :ok ->
            new_state = %{state |
              last_activity: DateTime.utc_now(),
              submission_counter: state.submission_counter + 1,
              pending_submissions: Map.put(state.pending_submissions, submission.id, submission)
            }
            {:reply, :ok, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      _ ->
        {:reply, {:error, :session_not_active}, state}
    end
  end

  @impl true
  def handle_call(:submit_interrupt, _from, state) do
    submission = %Types.Submission{
      id: generate_submission_id(state),
      op: :interrupt
    }

    case ProtocolClient.send_submission(submission) do
      :ok ->
        new_state = %{state |
          last_activity: DateTime.utc_now(),
          submission_counter: state.submission_counter + 1,
          pending_submissions: Map.put(state.pending_submissions, submission.id, submission)
        }
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:submit_approval, submission_id, decision}, _from, state) do
    # Find the original submission to determine approval type
    case Map.get(state.pending_submissions, submission_id) do
      nil ->
        {:reply, {:error, :submission_not_found}, state}

      submission ->
        approval_op = case submission.op do
          {:exec_approval, _} ->
            {:exec_approval, %Types.ExecApproval{id: submission_id, decision: decision}}

          {:patch_approval, _} ->
            {:patch_approval, %Types.PatchApproval{id: submission_id, decision: decision}}

          _ ->
            nil
        end

        if approval_op do
          approval_submission = %Types.Submission{
            id: generate_submission_id(state),
            op: approval_op
          }

          case ProtocolClient.send_submission(approval_submission) do
            :ok ->
              new_state = %{state |
                last_activity: DateTime.utc_now(),
                submission_counter: state.submission_counter + 1,
                pending_submissions: Map.delete(state.pending_submissions, submission_id)
              }
              {:reply, :ok, new_state}

            {:error, reason} ->
              {:reply, {:error, reason}, state}
          end
        else
          {:reply, {:error, :invalid_approval_type}, state}
        end
    end
  end

  @impl true
  def handle_call({:update_config, new_config}, _from, state) do
    merged_config = Map.merge(state.config, new_config)

    # Send configuration override if session is active
    if state.session_state == :active do
      override_op = {:override_turn_context, %Types.OverrideTurnContext{
        cwd: Map.get(new_config, :cwd),
        approval_policy: Map.get(new_config, :approval_policy),
        sandbox_policy: Map.get(new_config, :sandbox_policy),
        model: Map.get(new_config, :model),
        effort: Map.get(new_config, :reasoning_effort),
        summary: Map.get(new_config, :reasoning_summary)
      }}

      submission = %Types.Submission{
        id: generate_submission_id(state),
        op: override_op
      }

      case ProtocolClient.send_submission(submission) do
        :ok ->
          new_state = %{state |
            config: merged_config,
            last_activity: DateTime.utc_now(),
            submission_counter: state.submission_counter + 1,
            pending_submissions: Map.put(state.pending_submissions, submission.id, submission)
          }
          {:reply, :ok, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    else
      # Just update config locally
      {:reply, :ok, %{state | config: merged_config}}
    end
  end

  @impl true
  def handle_call(:get_config, _from, state) do
    {:reply, state.config, state}
  end

  @impl true
  def handle_info({:protocol_event, event}, state) do
    # Handle protocol events that affect session state
    new_state = handle_protocol_event(event, state)
    {:noreply, new_state}
  end

  # Private functions

  defp generate_session_id do
    # Generate a UUID for session identification
    UUID.uuid4()
  end

  defp generate_submission_id(state) do
    # Generate unique submission IDs
    "#{state.session_id || "unknown"}-#{state.submission_counter + 1}"
  end

  defp handle_protocol_event(event, state) do
    case event.msg do
      {:session_configured, session_event} ->
        Logger.info("Session configured: #{session_event.session_id}")
        %{state |
          session_state: :active,
          session_id: session_event.session_id,
          config: %{state.config |
            model: session_event.model,
            reasoning_effort: session_event.reasoning_effort
          }
        }

      {:task_started, _} ->
        %{state | session_state: :busy}

      {:task_complete, _} ->
        %{state | session_state: :active}

      {:error, error_event} ->
        Logger.error("Session error: #{error_event.message}")
        state

      {:shutdown_complete} ->
        %{state | session_state: :shutdown}

      _ ->
        state
    end
  end
end
