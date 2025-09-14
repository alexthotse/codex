defmodule QuintessenceElixir.Security.ApprovalWorkflow do
  @moduledoc """
  Approval Workflow System for managing user approvals for escalated operations.
  Provides risk assessment, approval queue management, and audit tracking.
  """

  use GenServer
  require Logger
  alias QuintessenceElixir.Security.{SecurityMonitor, CommandValidator}

  defmodule ApprovalRequest do
    @moduledoc """
    Structure for approval requests.
    """
    defstruct [
      :id,
      :type,
      :requester,
      :operation,
      :risk_level,
      :reason,
      :metadata,
      :status,
      :created_at,
      :approved_at,
      :approved_by,
      :expires_at,
      :approval_token
    ]
  end

  defmodule ApprovalPolicy do
    @moduledoc """
    Approval policy configuration.
    """
    defstruct [
      :risk_threshold,
      :auto_approve_below,
      :require_manager_approval_above,
      :approval_timeout_minutes,
      :max_concurrent_requests,
      :notification_channels
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Request approval for an operation.
  """
  def request_approval(requester, operation, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:request_approval, requester, operation, metadata})
  end

  @doc """
  Approve a pending request.
  """
  def approve_request(request_id, approver, token) do
    GenServer.call(__MODULE__, {:approve_request, request_id, approver, token})
  end

  @doc """
  Deny a pending request.
  """
  def deny_request(request_id, approver, reason) do
    GenServer.call(__MODULE__, {:deny_request, request_id, approver, reason})
  end

  @doc """
  Get pending approval requests.
  """
  def get_pending_requests do
    GenServer.call(__MODULE__, :get_pending_requests)
  end

  @doc """
  Get approval request status.
  """
  def get_request_status(request_id) do
    GenServer.call(__MODULE__, {:get_request_status, request_id})
  end

  @doc """
  Cancel an approval request.
  """
  def cancel_request(request_id, requester) do
    GenServer.call(__MODULE__, {:cancel_request, request_id, requester})
  end

  @doc """
  Check if an operation is approved.
  """
  def is_operation_approved(operation_id) do
    GenServer.call(__MODULE__, {:is_operation_approved, operation_id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Approval Workflow System")

    # Initialize ETS tables
    :ets.new(:approval_requests, [:named_table, :set, :protected, read_concurrency: true])
    :ets.new(:approved_operations, [:named_table, :set, :protected, read_concurrency: true])

    # Load approval policy
    policy = load_approval_policy()

    # Start cleanup timer for expired requests
    {:ok, timer} = :timer.send_interval(60_000, :cleanup_expired_requests)

    {:ok, %{
      policy: policy,
      requests: %{},
      timer: timer,
      next_request_id: 1
    }}
  end

  @impl true
  def handle_call({:request_approval, requester, operation, metadata}, _from, state) do
    # Assess risk level
    risk_level = assess_operation_risk(operation, metadata)

    # Check if auto-approval is possible
    if risk_level <= state.policy.auto_approve_below do
      # Auto-approve
      operation_id = generate_operation_id()
      approved_operation = %{
        id: operation_id,
        operation: operation,
        approved_at: DateTime.utc_now(),
        approved_by: :auto_approval,
        risk_level: risk_level
      }

      :ets.insert(:approved_operations, {operation_id, approved_operation})

      SecurityMonitor.log_event(:operation_auto_approved, %{
        operation_id: operation_id,
        risk_level: risk_level
      })

      {:reply, {:approved, operation_id}, state}
    else
      # Create approval request
      request_id = generate_request_id(state.next_request_id)

      request = %ApprovalRequest{
        id: request_id,
        type: :operation_approval,
        requester: requester,
        operation: operation,
        risk_level: risk_level,
        reason: metadata[:reason] || "High-risk operation requires approval",
        metadata: metadata,
        status: :pending,
        created_at: DateTime.utc_now(),
        expires_at: DateTime.add(DateTime.utc_now(), state.policy.approval_timeout_minutes * 60, :second),
        approval_token: generate_approval_token()
      }

      # Store request
      :ets.insert(:approval_requests, {request_id, request})

      # Send notifications
      send_approval_notifications(request, state.policy.notification_channels)

      SecurityMonitor.log_event(:approval_request_created, %{
        request_id: request_id,
        requester: requester,
        risk_level: risk_level
      })

      new_state = %{state | next_request_id: state.next_request_id + 1}
      {:reply, {:pending, request_id}, new_state}
    end
  end

  @impl true
  def handle_call({:approve_request, request_id, approver, token}, _from, state) do
    case :ets.lookup(:approval_requests, request_id) do
      [{^request_id, request}] ->
        if request.approval_token == token do
          if request.status == :pending do
            # Check if request has expired
            if DateTime.compare(request.expires_at, DateTime.utc_now()) == :lt do
              {:reply, {:error, :request_expired}, state}
            else
              # Approve the request
              approved_operation_id = generate_operation_id()

              approved_operation = %{
                id: approved_operation_id,
                operation: request.operation,
                approved_at: DateTime.utc_now(),
                approved_by: approver,
                risk_level: request.risk_level,
                request_id: request_id
              }

              :ets.insert(:approved_operations, {approved_operation_id, approved_operation})

              # Update request status
              updated_request = %{request |
                status: :approved,
                approved_at: DateTime.utc_now(),
                approved_by: approver
              }
              :ets.insert(:approval_requests, {request_id, updated_request})

              # Send approval confirmation
              send_approval_confirmation(updated_request)

              SecurityMonitor.log_event(:approval_request_approved, %{
                request_id: request_id,
                approver: approver,
                operation_id: approved_operation_id
              })

              {:reply, {:ok, approved_operation_id}, state}
            end
          else
            {:reply, {:error, :request_not_pending}, state}
          end
        else
          SecurityMonitor.log_event(:invalid_approval_token, %{request_id: request_id, approver: approver})
          {:reply, {:error, :invalid_token}, state}
        end

      [] ->
        {:reply, {:error, :request_not_found}, state}
    end
  end

  @impl true
  def handle_call({:deny_request, request_id, approver, reason}, _from, state) do
    case :ets.lookup(:approval_requests, request_id) do
      [{^request_id, request}] ->
        if request.status == :pending do
          # Deny the request
          updated_request = %{request |
            status: :denied,
            approved_at: DateTime.utc_now(),
            approved_by: approver,
            metadata: Map.put(request.metadata, :denial_reason, reason)
          }
          :ets.insert(:approval_requests, {request_id, updated_request})

          # Send denial notification
          send_denial_notification(updated_request)

          SecurityMonitor.log_event(:approval_request_denied, %{
            request_id: request_id,
            approver: approver,
            reason: reason
          })

          {:reply, :ok, state}
        else
          {:reply, {:error, :request_not_pending}, state}
        end

      [] ->
        {:reply, {:error, :request_not_found}, state}
    end
  end

  @impl true
  def handle_call(:get_pending_requests, _from, state) do
    requests = :ets.match(:approval_requests, {:"$1", %{status: :pending}})
    pending_requests = Enum.map(requests, fn [{id, _}] ->
      case :ets.lookup(:approval_requests, id) do
        [{^id, request}] -> request
        [] -> nil
      end
    end) |> Enum.reject(&is_nil/1)

    {:reply, {:ok, pending_requests}, state}
  end

  @impl true
  def handle_call({:get_request_status, request_id}, _from, state) do
    case :ets.lookup(:approval_requests, request_id) do
      [{^request_id, request}] ->
        {:reply, {:ok, request}, state}
      [] ->
        {:reply, {:error, :request_not_found}, state}
    end
  end

  @impl true
  def handle_call({:cancel_request, request_id, requester}, _from, state) do
    case :ets.lookup(:approval_requests, request_id) do
      [{^request_id, request}] ->
        if request.requester == requester && request.status == :pending do
          updated_request = %{request | status: :cancelled}
          :ets.insert(:approval_requests, {request_id, updated_request})

          SecurityMonitor.log_event(:approval_request_cancelled, %{
            request_id: request_id,
            requester: requester
          })

          {:reply, :ok, state}
        else
          {:reply, {:error, :cannot_cancel_request}, state}
        end

      [] ->
        {:reply, {:error, :request_not_found}, state}
    end
  end

  @impl true
  def handle_call({:is_operation_approved, operation_id}, _from, state) do
    case :ets.lookup(:approved_operations, operation_id) do
      [{^operation_id, operation}] ->
        # Check if approval is still valid (not expired)
        approval_age = DateTime.diff(DateTime.utc_now(), operation.approved_at)
        max_age = 3600  # 1 hour

        if approval_age > max_age do
          :ets.delete(:approved_operations, operation_id)
          {:reply, {:error, :approval_expired}, state}
        else
          {:reply, {:ok, operation}, state}
        end

      [] ->
        {:reply, {:error, :operation_not_approved}, state}
    end
  end

  @impl true
  def handle_info(:cleanup_expired_requests, state) do
    # Find and remove expired requests
    requests = :ets.match(:approval_requests, {:"$1", :"$2"})

    Enum.each(requests, fn [{request_id, request}] ->
      if request.status == :pending && DateTime.compare(request.expires_at, DateTime.utc_now()) == :lt do
        # Mark as expired
        updated_request = %{request | status: :expired}
        :ets.insert(:approval_requests, {request_id, updated_request})

        SecurityMonitor.log_event(:approval_request_expired, %{request_id: request_id})

        Logger.info("Approval request #{request_id} expired")
      end
    end)

    {:noreply, state}
  end

  # Helper Functions

  defp assess_operation_risk(operation, metadata) do
    # Assess risk based on operation type and metadata
    base_risk = case operation do
      %{type: :command, command: cmd} ->
        CommandValidator.assess_risk_level(cmd, operation[:args] || [])
      %{type: :file_operation} ->
        case operation[:operation] do
          "delete" -> :high
          "write" -> :medium
          _ -> :low
        end
      _ -> :medium
    end

    # Adjust based on metadata
    risk_multiplier = cond do
      metadata[:system_files] -> 1.5
      metadata[:recursive] -> 1.3
      metadata[:network_access] -> 1.4
      true -> 1.0
    end

    case base_risk do
      :high -> min(10, round(8 * risk_multiplier))
      :medium -> min(10, round(5 * risk_multiplier))
      :low -> min(10, round(2 * risk_multiplier))
      _ -> 1
    end
  end

  defp generate_request_id(next_id) do
    timestamp = System.system_time(:millisecond)
    "req_#{timestamp}_#{next_id}"
  end

  defp generate_operation_id do
    timestamp = System.system_time(:millisecond)
    "op_#{timestamp}_#{:rand.uniform(1000)}"
  end

  defp generate_approval_token do
    :crypto.strong_rand_bytes(32) |> Base.encode64()
  end

  defp send_approval_notifications(request, channels) do
    # Send notifications to configured channels
    # This would integrate with email, Slack, etc.
    Logger.info("Sending approval notifications for request #{request.id}")
  end

  defp send_approval_confirmation(request) do
    # Send confirmation to requester
    Logger.info("Sending approval confirmation for request #{request.id}")
  end

  defp send_denial_notification(request) do
    # Send denial notification to requester
    Logger.info("Sending denial notification for request #{request.id}")
  end

  defp load_approval_policy do
    # Load policy from configuration
    %ApprovalPolicy{
      risk_threshold: 7,
      auto_approve_below: 3,
      require_manager_approval_above: 8,
      approval_timeout_minutes: 30,
      max_concurrent_requests: 10,
      notification_channels: [:email, :slack]
    }
  end
end
