# TUI Features - Elixir Protocol Implementation

This directory contains the Elixir implementation of the protocol communication and event handling system for the Codex TUI. It provides a robust, fault-tolerant bridge between the TUI frontend and the backend services.

## Overview

The implementation follows OTP design patterns and provides:

- **Bidirectional Communication**: Full-duplex messaging between TUI and backend
- **Event-Driven Architecture**: Comprehensive event handling and routing
- **Session Management**: Lifecycle management for user sessions
- **MCP Integration**: Model Context Protocol client functionality
- **Message Routing**: Intelligent message prioritization and routing
- **Error Handling**: Comprehensive error recovery and user notifications
- **Transport Agnostic**: Support for multiple transport mechanisms
- **Protocol Evolution**: Support for non_exhaustive protocol changes

## Architecture

### Core Components

```
TUIFeatures.Application
├── TUIFeatures.ProtocolSupervisor
│   ├── TUIFeatures.Protocol.MessageRouter
│   ├── TUIFeatures.Protocol.ProtocolClient
│   ├── TUIFeatures.Protocol.EventHandler
│   ├── TUIFeatures.Protocol.MCPIntegration
│   └── TUIFeatures.Protocol.SessionManager
└── TUIFeatures.CoreSupervisor
    ├── TUIFeatures.Core.ConfigManager
    ├── TUIFeatures.Core.TaskManager
    └── TUIFeatures.Core.SandboxManager
```

### Key Modules

#### 1. Protocol Types (`TUIFeatures.Protocol.Types`)
Defines all protocol data structures and message types, mirroring the Rust protocol definitions.

**Key Features:**
- Complete type system for all protocol messages
- Event and operation type definitions
- Input/output validation structures
- MCP-related type definitions

#### 2. Protocol Client (`TUIFeatures.Protocol.ProtocolClient`)
Manages bidirectional communication with the backend.

**Key Features:**
- Transport-agnostic communication (channels, TCP, WebSocket, stdio)
- Connection management and automatic reconnection
- Message queuing and retry logic
- Connection state monitoring
- Performance statistics

#### 3. Event Handler (`TUIFeatures.Protocol.EventHandler`)
Processes all protocol events and maps them to TUI state updates.

**Key Features:**
- Comprehensive event type handling
- Pluggable event routing system
- Error handling and user notifications
- Event filtering and prioritization
- Performance monitoring

#### 4. Session Manager (`TUIFeatures.Protocol.SessionManager`)
Manages session lifecycle and configuration.

**Key Features:**
- Session initialization and configuration
- Operation submission (UserInput, Interrupt, ExecApproval, etc.)
- Session state tracking
- Configuration overrides
- Session statistics

#### 5. MCP Integration (`TUIFeatures.Protocol.MCPIntegration`)
Handles Model Context Protocol client functionality.

**Key Features:**
- MCP server discovery and connection
- Tool discovery and caching
- Tool call execution and result processing
- Resource access and management
- Lazy loading and connection pooling

#### 6. Message Router (`TUIFeatures.Protocol.MessageRouter`)
Routes messages with prioritization and performance monitoring.

**Key Features:**
- Message prioritization (critical, high, normal, low)
- Route registration and management
- Protocol version compatibility checking
- Performance monitoring and statistics
- Message queuing and batching

#### 7. Core Services

##### Config Manager (`TUIFeatures.Core.ConfigManager`)
- Centralized configuration with hot-reloading
- Multiple configuration sources (files, env, system)
- Configuration validation and schema checking
- File watching for automatic reloads

##### Task Manager (`TUIFeatures.Core.TaskManager`)
- Background task execution and monitoring
- Task prioritization and queuing
- Progress tracking and callbacks
- Resource limits and timeout handling
- Task statistics and performance monitoring

##### Sandbox Manager (`TUIFeatures.Core.SandboxManager`)
- Secure command execution environments
- Resource limits (CPU, memory, time)
- Command validation and security policies
- Execution monitoring and statistics
- Security event logging

## Usage Examples

### Basic Session Management

```elixir
# Initialize a session
{:ok, session_id} = TUIFeatures.Protocol.SessionManager.init_session(%{
  model: "codex-mini-latest",
  approval_policy: :on_request,
  sandbox_policy: :workspace_write
})

# Submit user input
:ok = TUIFeatures.Protocol.SessionManager.submit_user_input([
  {:text, "Help me analyze this codebase"}
])

# Get session status
{:ok, status} = TUIFeatures.Protocol.SessionManager.get_session_state()
```

### Event Handling

```elixir
# Register an event handler
:ok = TUIFeatures.Protocol.EventHandler.register_handler(:agent_message, self())

# Handle incoming events
def handle_info({:protocol_event, event}, state) do
  case event.msg do
    {:agent_message, message_event} ->
      # Update UI with new message
      update_chat_display(message_event.message)
      {:noreply, state}

    {:task_complete, _} ->
      # Update task status
      update_task_status(:completed)
      {:noreply, state}

    _ ->
      {:noreply, state}
  end
end
```

### MCP Tool Usage

```elixir
# Discover available tools
{:ok, tools} = TUIFeatures.Protocol.MCPIntegration.discover_tools()

# Execute a tool
{:ok, result} = TUIFeatures.Protocol.MCPIntegration.call_tool(
  "filesystem",
  "read_file",
  %{"path" => "/path/to/file.txt"}
)

# Access a resource
{:ok, resource} = TUIFeatures.Protocol.MCPIntegration.access_resource(
  "filesystem",
  "file:///path/to/file.txt"
)
```

### Configuration Management

```elixir
# Set configuration values
:ok = TUIFeatures.Core.ConfigManager.set([:protocol, :host], "localhost")
:ok = TUIFeatures.Core.ConfigManager.set([:protocol, :port], 8080)

# Get configuration values
host = TUIFeatures.Core.ConfigManager.get([:protocol, :host])
port = TUIFeatures.Core.ConfigManager.get([:protocol, :port])

# Reload configuration
:ok = TUIFeatures.Core.ConfigManager.reload()
```

### Task Management

```elixir
# Start a background task
{:ok, task_id} = TUIFeatures.Core.TaskManager.start_task(
  "analyze_code",
  fn -> perform_code_analysis() end,
  priority: :normal,
  timeout: 60_000
)

# Register progress callback
:ok = TUIFeatures.Core.TaskManager.register_progress_callback(task_id, self())

# Get task status
{:ok, status} = TUIFeatures.Core.TaskManager.get_task_status(task_id)

# Cancel task if needed
:ok = TUIFeatures.Core.TaskManager.cancel_task(task_id)
```

### Sandbox Execution

```elixir
# Execute command in sandbox
{:ok, result} = TUIFeatures.Core.SandboxManager.execute_command(
  ["ls", "-la"],
  %{
    max_execution_time: 5000,
    max_memory_mb: 50
  }
)

# Validate command safety
case TUIFeatures.Core.SandboxManager.validate_command(["rm", "-rf", "/"]) do
  {:ok, :safe} -> :execute
  {:error, reason} -> {:block, reason}
end
```

## Transport Configuration

The system supports multiple transport mechanisms:

### Channel Transport (Default)
```elixir
config = [
  transport: :channel,
  channel_name: :codex_backend
]
```

### TCP Transport
```elixir
config = [
  transport: :tcp,
  host: "localhost",
  port: 8080
]
```

### WebSocket Transport
```elixir
config = [
  transport: :websocket,
  url: "ws://localhost:8080/ws"
]
```

### Stdio Transport
```elixir
config = [
  transport: :stdio,
  command: "codex-backend"
]
```

## Error Handling

The implementation provides comprehensive error handling:

- **Connection Errors**: Automatic reconnection with exponential backoff
- **Protocol Errors**: Graceful degradation and user notification
- **Validation Errors**: Input validation with detailed error messages
- **Timeout Errors**: Configurable timeouts with fallback behavior
- **Security Errors**: Command validation and sandbox violations

## Performance Characteristics

- **Low Latency**: Sub-millisecond local message routing
- **High Throughput**: Thousands of messages per second
- **Memory Efficient**: Bounded queues and resource limits
- **Fault Tolerant**: Process isolation and supervision trees
- **Scalable**: Horizontal scaling through node clustering

## Testing

The implementation includes comprehensive testing:

```bash
# Run all tests
mix test

# Run specific test modules
mix test test/protocol/
mix test test/core/

# Run with coverage
mix test --cover

# Run integration tests
mix test --only integration
```

## Configuration

Configuration can be provided through multiple sources:

1. **Application Environment**:
```elixir
config :tui_features,
  protocol: [
    transport: :tcp,
    host: "localhost",
    port: 8080
  ],
  mcp: [
    servers: [
      %{
        name: "filesystem",
        type: "stdio",
        command: "mcp-filesystem"
      }
    ]
  ]
```

2. **Configuration Files**:
```json
{
  "protocol": {
    "transport": "tcp",
    "host": "localhost",
    "port": 8080
  },
  "mcp": {
    "servers": [
      {
        "name": "filesystem",
        "type": "stdio",
        "command": "mcp-filesystem"
      }
    ]
  }
}
```

3. **Environment Variables**:
```bash
export TUI_FEATURES_PROTOCOL_TRANSPORT=tcp
export TUI_FEATURES_PROTOCOL_HOST=localhost
export TUI_FEATURES_PROTOCOL_PORT=8080
```

## Monitoring and Observability

The system provides comprehensive monitoring:

- **Connection Health**: Real-time connection status
- **Message Statistics**: Routing performance and throughput
- **Error Rates**: Error tracking and alerting
- **Resource Usage**: Memory and CPU monitoring
- **Security Events**: Audit logging and anomaly detection

## Protocol Evolution

The implementation supports protocol evolution:

- **Version Negotiation**: Automatic version compatibility checking
- **Backward Compatibility**: Support for older protocol versions
- **Feature Detection**: Runtime feature availability checking
- **Graceful Degradation**: Fallback behavior for unsupported features

## Security Considerations

- **Input Validation**: All inputs validated against schemas
- **Command Sandboxing**: Secure execution environments
- **Access Control**: Configurable permission systems
- **Audit Logging**: Comprehensive security event logging
- **Resource Limits**: CPU, memory, and network restrictions

## Future Extensions

The architecture supports future extensions:

- **Plugin System**: Dynamic module loading
- **Protocol Extensions**: Pluggable protocol handlers
- **UI Components**: Extensible component system
- **Multi-tenant**: Session isolation and resource sharing
- **Distributed**: Multi-node deployments and clustering

## Getting Started

1. **Install Dependencies**:
```bash
mix deps.get
```

2. **Configure the Application**:
```elixir
# config/config.exs
import Config

config :tui_features,
  protocol: [
    transport: :channel
  ]
```

3. **Start the Application**:
```elixir
# Start the supervision tree
TUIFeatures.Application.start(:normal, [])
```

4. **Use the API**:
```elixir
# Initialize session and start communicating
{:ok, session_id} = TUIFeatures.Protocol.SessionManager.init_session(%{})
```

This implementation provides a solid foundation for the Elixir-based TUI with robust protocol communication, comprehensive error handling, and excellent performance characteristics.