defmodule QuintessenceElixir.Security.SecurityMonitor do
  @moduledoc """
  Security Monitoring module for comprehensive audit logging, anomaly detection, and real-time alerting.
  """

  use GenServer
  require Logger
  alias QuintessenceElixir.Security.ResourceManager

  defmodule SecurityEvent do
    @moduledoc """
    Structure for security events.
    """
    defstruct [
      :id,
      :type,
      :severity,
      :timestamp,
      :source,
      :user,
      :operation,
      :result,
      :metadata,
      :anomaly_score
    ]
  end

  defmodule AlertRule do
    @moduledoc """
    Alert rule configuration.
    """
    defstruct [
      :id,
      :name,
      :condition,
      :severity,
      :threshold,
      :cooldown_minutes,
      :notification_channels,
      :enabled
    ]
  end

  defmodule AnomalyDetector do
    @moduledoc """
    Anomaly detection state.
    """
    defstruct [
      :baseline_metrics,
      :recent_events,
      :anomaly_threshold,
      :learning_period_minutes
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Log a security event.
  """
  def log_event(event_type, metadata \\ %{}) do
    event = %SecurityEvent{
      id: generate_event_id(),
      type: event_type,
      severity: determine_severity(event_type),
      timestamp: DateTime.utc_now(),
      source: self(),
      user: metadata[:user] || :system,
      operation: metadata[:operation],
      result: metadata[:result],
      metadata: metadata,
      anomaly_score: 0.0
    }

    GenServer.cast(__MODULE__, {:log_event, event})
    event
  end

  @doc """
  Get recent security events.
  """
  def get_recent_events(limit \\ 100) do
    GenServer.call(__MODULE__, {:get_recent_events, limit})
  end

  @doc """
  Get events by type.
  """
  def get_events_by_type(event_type, limit \\ 50) do
    GenServer.call(__MODULE__, {:get_events_by_type, event_type, limit})
  end

  @doc """
  Get security statistics.
  """
  def get_security_stats do
    GenServer.call(__MODULE__, :get_security_stats)
  end

  @doc """
  Check for anomalies in recent activity.
  """
  def detect_anomalies do
    GenServer.call(__MODULE__, :detect_anomalies)
  end

  @doc """
  Add an alert rule.
  """
  def add_alert_rule(rule) do
    GenServer.call(__MODULE__, {:add_alert_rule, rule})
  end

  @doc """
  Get active alerts.
  """
  def get_active_alerts do
    GenServer.call(__MODULE__, :get_active_alerts)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Security Monitor")

    # Initialize ETS tables
    :ets.new(:security_events, [:named_table, :ordered_set, :protected, read_concurrency: true])
    :ets.new(:alert_rules, [:named_table, :set, :protected])
    :ets.new(:active_alerts, [:named_table, :set, :protected])

    # Initialize anomaly detector
    anomaly_detector = %AnomalyDetector{
      baseline_metrics: %{},
      recent_events: [],
      anomaly_threshold: 0.8,
      learning_period_minutes: 60
    }

    # Load default alert rules
    load_default_alert_rules()

    # Start periodic tasks
    {:ok, anomaly_timer} = :timer.send_interval(60_000, :check_anomalies)  # Every minute
    {:ok, cleanup_timer} = :timer.send_interval(300_000, :cleanup_old_events)  # Every 5 minutes

    {:ok, %{
      anomaly_detector: anomaly_detector,
      anomaly_timer: anomaly_timer,
      cleanup_timer: cleanup_timer,
      event_counter: 0,
      stats: %{total_events: 0, alerts_triggered: 0, anomalies_detected: 0}
    }}
  end

  @impl true
  def handle_cast({:log_event, event}, state) do
    # Store event
    :ets.insert(:security_events, {event.timestamp, event})

    # Update anomaly detector
    updated_detector = update_anomaly_detector(state.anomaly_detector, event)

    # Check alert rules
    check_alert_rules(event)

    # Update statistics
    updated_stats = Map.update!(state.stats, :total_events, &(&1 + 1))

    # Log high-severity events
    if event.severity in [:high, :critical] do
      Logger.warn("Security Event: #{event.type} - #{inspect(event.metadata)}")
    end

    {:noreply, %{state |
      anomaly_detector: updated_detector,
      stats: updated_stats,
      event_counter: state.event_counter + 1
    }}
  end

  @impl true
  def handle_call({:get_recent_events, limit}, _from, state) do
    events = :ets.match(:security_events, {:"$1", :"$2"})
    recent_events = events
      |> Enum.sort_by(fn {timestamp, _} -> timestamp end, &>=/2)
      |> Enum.take(limit)
      |> Enum.map(fn {_, event} -> event end)

    {:reply, {:ok, recent_events}, state}
  end

  @impl true
  def handle_call({:get_events_by_type, event_type, limit}, _from, state) do
    events = :ets.match(:security_events, {:"$1", %{type: event_type}})
    filtered_events = events
      |> Enum.sort_by(fn {timestamp, _} -> timestamp end, &>=/2)
      |> Enum.take(limit)
      |> Enum.map(fn {_, event} -> event end)

    {:reply, {:ok, filtered_events}, state}
  end

  @impl true
  def handle_call(:get_security_stats, _from, state) do
    # Calculate additional stats
    events_today = get_events_since(DateTime.add(DateTime.utc_now(), -24, :hour))
    high_severity_events = get_events_by_severity([:high, :critical])

    stats = Map.merge(state.stats, %{
      events_today: length(events_today),
      high_severity_events: length(high_severity_events),
      active_alerts: :ets.info(:active_alerts, :size),
      anomaly_score: calculate_current_anomaly_score(state.anomaly_detector)
    })

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:detect_anomalies, _from, state) do
    anomalies = detect_anomalies_in_recent_events(state.anomaly_detector)
    {:reply, {:ok, anomalies}, state}
  end

  @impl true
  def handle_call({:add_alert_rule, rule}, _from, state) do
    rule_id = generate_rule_id()
    alert_rule = %{rule | id: rule_id}
    :ets.insert(:alert_rules, {rule_id, alert_rule})

    Logger.info("Added alert rule: #{rule.name}")
    {:reply, {:ok, rule_id}, state}
  end

  @impl true
  def handle_call(:get_active_alerts, _from, state) do
    alerts = :ets.match(:active_alerts, {:"$1", :"$2"})
    active_alerts = Enum.map(alerts, fn {_, alert} -> alert end)
    {:reply, {:ok, active_alerts}, state}
  end

  @impl true
  def handle_info(:check_anomalies, state) do
    # Perform anomaly detection
    anomalies = detect_anomalies_in_recent_events(state.anomaly_detector)

    # Update anomaly scores
    updated_detector = %{state.anomaly_detector |
      recent_events: Enum.take(state.anomaly_detector.recent_events ++ anomalies, 1000)
    }

    # Trigger alerts for high anomaly scores
    Enum.each(anomalies, fn anomaly ->
      if anomaly.anomaly_score > state.anomaly_detector.anomaly_threshold do
        trigger_anomaly_alert(anomaly)
        updated_stats = Map.update!(state.stats, :anomalies_detected, &(&1 + 1))
        {:noreply, %{state | stats: updated_stats, anomaly_detector: updated_detector}}
      else
        {:noreply, %{state | anomaly_detector: updated_detector}}
      end
    end)
  end

  @impl true
  def handle_info(:cleanup_old_events, state) do
    # Remove events older than 7 days
    cutoff_time = DateTime.add(DateTime.utc_now(), -7, :day)

    events_to_remove = :ets.match(:security_events, {:"$1", :"$2"})
    old_events = Enum.filter(events_to_remove, fn {timestamp, _} ->
      DateTime.compare(timestamp, cutoff_time) == :lt
    end)

    Enum.each(old_events, fn {timestamp, _} ->
      :ets.delete(:security_events, timestamp)
    end)

    if length(old_events) > 0 do
      Logger.info("Cleaned up #{length(old_events)} old security events")
    end

    {:noreply, state}
  end

  # Helper Functions

  defp generate_event_id do
    timestamp = System.system_time(:millisecond)
    "evt_#{timestamp}_#{:rand.uniform(10000)}"
  end

  defp generate_rule_id do
    timestamp = System.system_time(:millisecond)
    "rule_#{timestamp}"
  end

  defp determine_severity(event_type) do
    case event_type do
      type when type in [:command_blocked, :path_traversal_detected, :shell_injection_detected] -> :high
      type when type in [:resource_limit_exceeded, :execution_timeout] -> :medium
      type when type in [:operation_auto_approved, :execution_completed] -> :low
      type when type in [:sandbox_created, :approval_request_created] -> :info
      _ -> :low
    end
  end

  defp update_anomaly_detector(detector, event) do
    # Update baseline metrics
    updated_baseline = update_baseline_metrics(detector.baseline_metrics, event)

    # Calculate anomaly score for this event
    anomaly_score = calculate_anomaly_score(event, updated_baseline)

    # Update event with anomaly score
    updated_event = %{event | anomaly_score: anomaly_score}

    %{detector |
      baseline_metrics: updated_baseline,
      recent_events: [updated_event | Enum.take(detector.recent_events, 999)]
    }
  end

  defp update_baseline_metrics(baseline, event) do
    # Update baseline with event patterns
    key = {event.type, event.severity}

    Map.update(baseline, key, %{count: 1, last_seen: event.timestamp}, fn existing ->
      %{existing | count: existing.count + 1, last_seen: event.timestamp}
    end)
  end

  defp calculate_anomaly_score(event, baseline) do
    # Simple anomaly scoring based on deviation from baseline
    key = {event.type, event.severity}

    case Map.get(baseline, key) do
      nil -> 1.0  # New pattern
      %{count: count} ->
        # Lower score for common patterns
        max(0.0, 1.0 - (count / 100.0))
    end
  end

  defp calculate_current_anomaly_score(detector) do
    if length(detector.recent_events) == 0 do
      0.0
    else
      scores = Enum.map(detector.recent_events, & &1.anomaly_score)
      Enum.sum(scores) / length(scores)
    end
  end

  defp detect_anomalies_in_recent_events(detector) do
    # Detect patterns that deviate from baseline
    detector.recent_events
    |> Enum.filter(&(&1.anomaly_score > detector.anomaly_threshold))
    |> Enum.take(10)  # Limit to top anomalies
  end

  defp check_alert_rules(event) do
    rules = :ets.match(:alert_rules, {:"$1", :"$2"})

    Enum.each(rules, fn [{_, rule}] ->
      if rule.enabled && should_trigger_alert?(rule, event) do
        trigger_alert(rule, event)
      end
    end)
  end

  defp should_trigger_alert?(rule, event) do
    # Check if event matches rule condition
    case rule.condition do
      %{event_type: event_type} when event_type == event.type -> true
      %{severity: severity} when severity == event.severity -> true
      %{anomaly_score_above: threshold} when event.anomaly_score > threshold -> true
      _ -> false
    end
  end

  defp trigger_alert(rule, event) do
    alert_id = generate_event_id()

    alert = %{
      id: alert_id,
      rule_id: rule.id,
      rule_name: rule.name,
      event: event,
      triggered_at: DateTime.utc_now(),
      severity: rule.severity
    }

    :ets.insert(:active_alerts, {alert_id, alert})

    # Send notifications
    send_alert_notifications(alert, rule.notification_channels)

    Logger.warn("Alert triggered: #{rule.name} - #{event.type}")
  end

  defp trigger_anomaly_alert(anomaly) do
    Logger.warn("Anomaly detected: #{anomaly.type} (score: #{anomaly.anomaly_score})")
  end

  defp send_alert_notifications(alert, channels) do
    # Send notifications to configured channels
    Enum.each(channels, fn channel ->
      case channel do
        :log -> Logger.error("ALERT: #{alert.rule_name} - #{alert.event.type}")
        :email -> send_email_alert(alert)
        :slack -> send_slack_alert(alert)
        _ -> :ok
      end
    end)
  end

  defp send_email_alert(_alert) do
    # Implement email notification
    :ok
  end

  defp send_slack_alert(_alert) do
    # Implement Slack notification
    :ok
  end

  defp get_events_since(since_time) do
    events = :ets.match(:security_events, {:"$1", :"$2"})
    Enum.filter(events, fn {timestamp, _} ->
      DateTime.compare(timestamp, since_time) == :gt
    end)
    |> Enum.map(fn {_, event} -> event end)
  end

  defp get_events_by_severity(severities) do
    events = :ets.match(:security_events, {:"$1", :"$2"})
    Enum.filter(events, fn {_, event} ->
      event.severity in severities
    end)
    |> Enum.map(fn {_, event} -> event end)
  end

  defp load_default_alert_rules do
    default_rules = [
      %AlertRule{
        name: "High Risk Command Execution",
        condition: %{event_type: :command_validation_failed},
        severity: :high,
        threshold: 1,
        cooldown_minutes: 5,
        notification_channels: [:log, :email],
        enabled: true
      },
      %AlertRule{
        name: "Resource Limit Exceeded",
        condition: %{event_type: :resource_limit_exceeded},
        severity: :medium,
        threshold: 1,
        cooldown_minutes: 10,
        notification_channels: [:log],
        enabled: true
      },
      %AlertRule{
        name: "Security Anomaly",
        condition: %{anomaly_score_above: 0.9},
        severity: :high,
        threshold: 1,
        cooldown_minutes: 15,
        notification_channels: [:log, :email, :slack],
        enabled: true
      }
    ]

    Enum.each(default_rules, fn rule ->
      rule_id = generate_rule_id()
      :ets.insert(:alert_rules, {rule_id, %{rule | id: rule_id}})
    end)
  end
end
