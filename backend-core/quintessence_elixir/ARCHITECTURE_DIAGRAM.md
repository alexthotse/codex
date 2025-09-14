# Elixir Backend Architecture Diagram

## System Overview

The new Elixir backend architecture leverages OTP principles to provide a scalable, fault-tolerant system that replaces the Rust backend. The architecture is built around a hierarchical supervisor tree with specialized GenServers for different concerns.

## Supervisor Tree Hierarchy

```
QuintessenceElixir.Application (Top-level Application)
├── QuintessenceElixir.Supervisors.CoreSupervisor
│   ├── Task.Supervisor (QuintessenceElixir.TaskSupervisor)
│   ├── QuintessenceElixir.ConfigManager (GenServer)
│   ├── QuintessenceElixir.SessionManager (GenServer)
│   ├── QuintessenceElixir.TaskManager (GenServer)
│   ├── QuintessenceElixir.TurnProcessor (GenServer)
│   └── QuintessenceElixir.EventBus (GenServer)
└── QuintessenceElixir.Supervisors.ProtocolSupervisor
    ├── QuintessenceElixir.ProtocolServer (GenServer)
    ├── QuintessenceElixir.MessageProcessor (GenServer)
    └── QuintessenceElixir.ConnectionManager (GenServer)
```

## Component Descriptions

### 1. Application Supervisor (QuintessenceElixir.Application)
- **Purpose**: Top-level application supervisor
- **Strategy**: `:one_for_one` - Restart individual failed supervisors
- **Children**: CoreSupervisor and ProtocolSupervisor
- **Responsibilities**:
  - Application lifecycle management
  - High-level fault tolerance
  - Configuration loading coordination

### 2. Core Supervisor (QuintessenceElixir.Supervisors.CoreSupervisor)
- **Purpose**: Manages core business logic components
- **Strategy**: `:one_for_one` - Restart individual failed GenServers
- **Children**:
  - TaskSupervisor: Background task execution
  - ConfigManager: Configuration management
  - SessionManager: Session lifecycle
  - TaskManager: Task orchestration
  - TurnProcessor: AI interaction processing
  - EventBus: Internal communication

### 3. Protocol Supervisor (QuintessenceElixir.Supervisors.ProtocolSupervisor)
- **Purpose**: Manages TUI communication components
- **Strategy**: `:one_for_one` - Restart individual failed GenServers
- **Children**:
  - ProtocolServer: Bidirectional TUI communication
  - MessageProcessor: Message validation and routing
  - ConnectionManager: Connection lifecycle management

## Data Flow Architecture

### Request Processing Pipeline

```
TUI Client → ProtocolServer → MessageProcessor → [Core Components] → Response
```

1. **TUI Client**: Sends JSON messages via protocol
2. **ProtocolServer**: Handles connection management and message serialization
3. **MessageProcessor**: Validates and routes messages to appropriate handlers
4. **Core Components**: Process business logic (Session, Task, Turn management)
5. **Response**: Flows back through the same pipeline

### Internal Communication

```
EventBus ←→ All Core Components
```

- **Pub/Sub Pattern**: Components publish events to EventBus
- **Asynchronous Communication**: Loose coupling between components
- **Event History**: Maintains event history for debugging and replay

## Component Interactions

### Session Management Flow
```
1. TUI → ProtocolServer: {"type": "create_session", "user_id": "user123"}
2. ProtocolServer → MessageProcessor: validate and route
3. MessageProcessor → SessionManager: create_session/2
4. SessionManager → EventBus: publish session.created event
5. EventBus → ProtocolServer: broadcast to TUI
6. Response → TUI: session confirmation
```

### Task Execution Flow
```
1. TUI → ProtocolServer: {"type": "create_task", "session_id": "...", "task_type": "analysis"}
2. ProtocolServer → MessageProcessor: validate and route
3. MessageProcessor → TaskManager: create_task/4
4. TaskManager → TaskSupervisor: start worker process
5. Worker → TaskManager: update status
6. TaskManager → EventBus: publish task events
7. EventBus → ProtocolServer: broadcast updates
8. Response → TUI: task status updates
```

### Turn Processing Flow
```
1. TUI → ProtocolServer: {"type": "process_turn", "session_id": "...", "input": "user query"}
2. ProtocolServer → MessageProcessor: validate and route
3. MessageProcessor → TurnProcessor: process_turn/3
4. TurnProcessor: execute AI interaction (async)
5. TurnProcessor → EventBus: publish turn events
6. EventBus → ProtocolServer: broadcast progress
7. Response → TUI: turn results
```

## State Management

### ETS Tables Used

1. **sessions** (`:ets.new(:sessions, [:named_table, :set, :protected])`)
   - Stores session data with fast concurrent reads
   - Key: session_id, Value: Session struct

2. **tasks** (`:ets.new(:tasks, [:named_table, :set, :protected])`)
   - Stores task data with fast concurrent reads
   - Key: task_id, Value: Task struct

3. **turns** (`:ets.new(:turns, [:named_table, :set, :protected])`)
   - Stores turn data with fast concurrent reads
   - Key: turn_id, Value: Turn struct

4. **connections** (`:ets.new(:connections, [:named_table, :set, :protected])`)
   - Stores connection data for TUI clients
   - Key: connection_id, Value: Connection struct

5. **event_history** (`:ets.new(:event_history, [:named_table, :ordered_set, :protected])`)
   - Stores event history for debugging
   - Key: {timestamp, event_id}, Value: Event struct

6. **event_subscribers** (`:ets.new(:event_subscribers, [:named_table, :bag, :protected])`)
   - Stores event subscribers for pub/sub
   - Key: event_type, Value: subscriber_pid

## Fault Tolerance Mechanisms

### Supervisor Strategies

1. **Application Level**: `:one_for_one`
   - Core and Protocol supervisors are independent
   - Failure in one doesn't affect the other

2. **Core Level**: `:one_for_one`
   - Individual GenServer failures don't cascade
   - Isolated fault domains

3. **Protocol Level**: `:one_for_one`
   - Communication failures are contained
   - TUI connections are managed independently

### Process Monitoring

1. **Connection Monitoring**: ProtocolServer monitors TUI client processes
2. **Task Monitoring**: TaskManager monitors background task processes
3. **Event Subscriber Monitoring**: EventBus monitors subscriber processes

### Automatic Recovery

1. **Session Cleanup**: Automatic cleanup of expired sessions
2. **Connection Cleanup**: Automatic cleanup of stale connections
3. **Task Recovery**: Retry mechanisms for failed tasks
4. **Event Replay**: Event history for state reconstruction

## Scalability Features

### Horizontal Scaling

1. **Distributed Erlang**: Nodes can be clustered for horizontal scaling
2. **ETS Distribution**: Tables can be distributed across nodes
3. **Load Balancing**: Tasks can be distributed across multiple nodes

### Performance Optimizations

1. **Concurrent ETS**: Read concurrency enabled for high-throughput reads
2. **Message Passing**: Asynchronous communication between components
3. **Process Isolation**: Each operation runs in isolated processes
4. **Garbage Collection**: Per-process GC minimizes pauses

## Security Architecture

### Process Isolation

1. **Sandboxing**: Each task runs in isolated processes
2. **Capability-based Security**: Limited permissions per process
3. **Resource Quotas**: CPU and memory limits per process

### Connection Security

1. **Connection Validation**: All incoming connections are validated
2. **Message Sanitization**: Input messages are sanitized and validated
3. **Rate Limiting**: Connection and message rate limiting

## Monitoring and Observability

### Built-in Metrics

1. **Connection Stats**: Active/total connections, message counts
2. **Task Stats**: Active/completed/failed tasks
3. **Session Stats**: Active sessions, cleanup events
4. **Performance Metrics**: Response times, throughput

### Logging

1. **Structured Logging**: JSON format with correlation IDs
2. **Event Logging**: All significant events are logged
3. **Error Tracking**: Comprehensive error logging with context

### Health Checks

1. **Process Health**: Supervisor tree health monitoring
2. **Component Health**: Individual GenServer health checks
3. **System Health**: Overall system health indicators

## Configuration Management

### Configuration Sources

1. **Environment Variables**: Runtime configuration overrides
2. **Config Files**: External configuration files (future)
3. **Runtime Updates**: Hot configuration reloading

### Configuration Hierarchy

```
Default Config ← Environment Variables ← Runtime Updates
```

## Future Extensibility

### Plugin Architecture

1. **Dynamic Modules**: Runtime module loading
2. **Protocol Extensions**: Pluggable protocol handlers
3. **Task Types**: Extensible task type system

### Distributed Features

1. **Clustering**: Multi-node deployments
2. **Data Replication**: Distributed state consistency
3. **Failover**: Automatic node recovery

This architecture provides a solid foundation for the Elixir backend, offering scalability, fault-tolerance, and maintainability while preserving the existing TUI interface compatibility.