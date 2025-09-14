# Quintessence Hexagonal Architecture Implementation Specification

## Executive Summary

This document provides a comprehensive plan to implement consistent hexagonal architecture across the entire Quintessence codebase. The current architecture shows significant inconsistencies between the well-structured backend-core and the fragmented TUI layers. This specification addresses these issues through a systematic approach that maintains existing functionality while establishing architectural consistency.

## Current Architecture Analysis

### Backend-Core (QuintessenceElixir) - ✅ Well-Structured
```
lib/quintessence_elixir/
├── ports/           # Clean port definitions
├── infrastructure/  # Adapter implementations
├── domain/          # Business logic
├── application/     # Application services
└── supervisors/     # Process supervision
```

### TUI-Core - ❌ Inconsistent Structure
```
lib/
├── tui_core/       # Core rendering components
│   ├── handlers/
│   ├── renderers/
│   ├── indicators/
│   ├── overlays/
│   └── widgets/
└── tui_features/   # Feature-specific modules
    ├── commands/
    ├── input/
    └── search/
```

### TUI-Features - ❌ MVC-Style Structure
```
lib/tui_features/
├── application.ex
├── core_supervisor.ex
├── protocol_supervisor.ex
├── controllers/
├── core/
├── models/
├── protocol/
├── view_models/
└── views/
```

## Architectural Inconsistencies Identified

1. **Naming Inconsistency**: Mix of `TUIFeatures`, `tui_core`, and `QuintessenceElixir` prefixes
2. **Structural Fragmentation**: TUI layers don't follow hexagonal pattern
3. **Missing Ports**: TUI components lack clean port definitions
4. **Dependency Inversion**: Business logic depends on infrastructure rather than abstractions
5. **Module Organization**: Inconsistent directory structures across layers

## Proposed Hexagonal Architecture

### Standardized Structure
```
lib/quintessence_tui/
├── ports/              # Port definitions (interfaces)
│   ├── rendering.ex
│   ├── input_handling.ex
│   ├── file_operations.ex
│   ├── command_processing.ex
│   └── ui_state_management.ex
├── infrastructure/     # Adapters (implementations)
│   ├── termite_renderer.ex
│   ├── keyboard_adapter.ex
│   ├── filesystem_adapter.ex
│   ├── command_executor.ex
│   └── state_persistence.ex
├── domain/            # Business logic
│   ├── ui_state.ex
│   ├── input_processor.ex
│   ├── command_interpreter.ex
│   └── file_search_engine.ex
├── application/       # Application services
│   ├── ui_coordinator.ex
│   ├── feature_manager.ex
│   └── session_handler.ex
└── supervisors/       # Process supervision
    ├── ui_supervisor.ex
    ├── feature_supervisor.ex
    └── rendering_supervisor.ex
```

## Port Definitions

### 1. Rendering Port
```elixir
defmodule QuintessenceTUI.Ports.Rendering do
  @moduledoc "Port for UI rendering operations"

  @type render_context :: map()
  @type render_result :: {:ok, term()} | {:error, term()}

  @callback render_component(component :: atom(), context :: render_context()) :: render_result()
  @callback update_display(area :: atom(), content :: term()) :: render_result()
  @callback handle_resize(width :: integer(), height :: integer()) :: render_result()
  @callback get_display_info() :: map()
end
```

### 2. Input Handling Port
```elixir
defmodule QuintessenceTUI.Ports.InputHandling do
  @moduledoc "Port for user input processing"

  @type input_event :: {:key, term()} | {:mouse, term()} | {:paste, term()}
  @type input_result :: {:ok, term()} | {:error, term()}

  @callback process_input(event :: input_event()) :: input_result()
  @callback register_handler(type :: atom(), handler :: function()) :: :ok
  @callback get_input_mode() :: atom()
  @callback set_input_mode(mode :: atom()) :: :ok
end
```

### 3. File Operations Port
```elixir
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
```

### 4. Command Processing Port
```elixir
defmodule QuintessenceTUI.Ports.CommandProcessing do
  @moduledoc "Port for command interpretation and execution"

  @type command :: String.t()
  @type command_result :: {:ok, term()} | {:error, term()}

  @callback parse_command(input :: String.t()) :: {:ok, command()} | {:error, term()}
  @callback execute_command(command :: command(), context :: map()) :: command_result()
  @callback get_available_commands() :: [String.t()]
  @callback get_command_help(command :: String.t()) :: String.t()
end
```

### 5. UI State Management Port
```elixir
defmodule QuintessenceTUI.Ports.UIStateManagement do
  @moduledoc "Port for UI state persistence and retrieval"

  @type state :: map()
  @type state_result :: {:ok, state()} | {:error, term()}

  @callback save_state(key :: String.t(), state :: state()) :: state_result()
  @callback load_state(key :: String.t()) :: state_result()
  @callback delete_state(key :: String.t()) :: state_result()
  @callback list_states() :: [String.t()]
end
```

## Adapter Implementations

### 1. Termite Renderer Adapter
```elixir
defmodule QuintessenceTUI.Infrastructure.TermiteRenderer do
  @moduledoc "Termite-based rendering adapter"
  @behaviour QuintessenceTUI.Ports.Rendering

  def render_component(component, context) do
    # Implementation using Termite library
    Termite.render(component, context)
  end

  def update_display(area, content) do
    # Update specific display area
    Termite.update_area(area, content)
  end

  def handle_resize(width, height) do
    # Handle terminal resize
    Termite.resize(width, height)
  end

  def get_display_info() do
    # Get current display information
    Termite.get_info()
  end
end
```

### 2. Keyboard Input Adapter
```elixir
defmodule QuintessenceTUI.Infrastructure.KeyboardAdapter do
  @moduledoc "Keyboard input processing adapter"
  @behaviour QuintessenceTUI.Ports.InputHandling

  def process_input({:key, key}) do
    # Process keyboard input
    normalized_key = normalize_key(key)
    {:ok, {:keyboard, normalized_key}}
  end

  def register_handler(type, handler) do
    # Register input handler
    InputRegistry.register(type, handler)
  end

  def get_input_mode() do
    # Get current input mode
    InputState.get_mode()
  end

  def set_input_mode(mode) do
    # Set input mode
    InputState.set_mode(mode)
  end
end
```

### 3. Filesystem Adapter
```elixir
defmodule QuintessenceTUI.Infrastructure.FilesystemAdapter do
  @moduledoc "Filesystem operations adapter"
  @behaviour QuintessenceTUI.Ports.FileOperations

  def search_files(pattern, directory) do
    # Perform fuzzy file search
    FileSearch.fuzzy_search(pattern, directory)
  end

  def read_file(path) do
    # Read file contents
    case File.read(path) do
      {:ok, content} -> {:ok, content}
      {:error, reason} -> {:error, reason}
    end
  end

  def get_file_info(path) do
    # Get file metadata
    case File.stat(path) do
      {:ok, stat} -> {:ok, format_file_info(path, stat)}
      {:error, reason} -> {:error, reason}
    end
  end

  def list_directory(path) do
    # List directory contents
    case File.ls(path) do
      {:ok, files} -> {:ok, files}
      {:error, reason} -> {:error, reason}
    end
  end
end
```

## Module Renaming Strategy

### Current → Proposed Mapping

#### TUI-Core Modules
```
TUICore.Handlers.BacktrackHandler     → QuintessenceTUI.Domain.BacktrackHandler
TUICore.Renderers.MarkdownRenderer    → QuintessenceTUI.Domain.MarkdownRenderer
TUICore.Indicators.StatusIndicator    → QuintessenceTUI.Domain.StatusIndicator
TUICore.Overlays.PagerOverlay         → QuintessenceTUI.Domain.PagerOverlay
TUICore.Widgets.ChatWidget            → QuintessenceTUI.Domain.ChatWidget
```

#### TUI-Features Modules
```
TUIFeatures.Search.FileSearch          → QuintessenceTUI.Domain.FileSearch
TUIFeatures.Input.ImageInput           → QuintessenceTUI.Domain.ImageInput
TUIFeatures.Commands.SlashCommands     → QuintessenceTUI.Domain.SlashCommands
TUIFeatures.Input.InputHandler         → QuintessenceTUI.Domain.InputHandler
```

#### Application Services
```
TUIFeatures.Application                → QuintessenceTUI.Application.UICoordinator
TUIFeatures.CoreSupervisor             → QuintessenceTUI.Supervisors.UISupervisor
TUIFeatures.ProtocolSupervisor         → QuintessenceTUI.Supervisors.ProtocolSupervisor
```

### Naming Conventions
- **Ports**: `QuintessenceTUI.Ports.{Domain}Port`
- **Infrastructure**: `QuintessenceTUI.Infrastructure.{AdapterName}`
- **Domain**: `QuintessenceTUI.Domain.{Entity}`
- **Application**: `QuintessenceTUI.Application.{Service}`
- **Supervisors**: `QuintessenceTUI.Supervisors.{SupervisorName}`

## Directory Restructuring Plan

### Phase 1: Create New Structure
```
tui-core/lib/
├── quintessence_tui/          # New unified structure
│   ├── ports/
│   ├── infrastructure/
│   ├── domain/
│   ├── application/
│   └── supervisors/
├── tui_core/                 # Legacy (to be migrated)
└── tui_features/             # Legacy (to be migrated)
```

### Phase 2: Migrate Core Components
```
tui-core/lib/
├── quintessence_tui/          # Active structure
└── legacy/                    # Archived legacy code
    ├── tui_core/
    └── tui_features/
```

### Phase 3: Clean Up
```
tui-core/lib/
└── quintessence_tui/          # Final structure
```

## Dependency Flow Architecture

### Current Issues
- Business logic directly depends on infrastructure
- Tight coupling between UI components
- Mixed concerns in single modules

### Proposed Flow
```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Application   │────│     Domain      │────│    Ports       │
│   Services      │    │  Business Logic │    │  Interfaces    │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         └───────────────────────┼───────────────────────┘
                                 │
                    ┌─────────────────┐
                    │ Infrastructure  │
                    │   Adapters      │
                    └─────────────────┘
```

### Dependency Inversion Benefits
- **Testability**: Easy mocking of infrastructure
- **Flexibility**: Swap implementations without changing business logic
- **Maintainability**: Clear separation of concerns
- **Scalability**: Independent evolution of layers

## Phased Implementation Plan

### Phase 1: Foundation (Weeks 1-2)
**Objective**: Establish architectural foundation

**Tasks**:
- [ ] Create `quintessence_tui` directory structure
- [ ] Define all port interfaces
- [ ] Create skeleton adapter implementations
- [ ] Set up basic supervisor hierarchy
- [ ] Create configuration for dependency injection

**Milestones**:
- [ ] All ports defined with proper behaviours
- [ ] Basic adapter skeletons implemented
- [ ] Supervisor tree compiles successfully
- [ ] Configuration system for adapters established

### Phase 2: Core Migration (Weeks 3-4)
**Objective**: Migrate core TUI functionality

**Tasks**:
- [ ] Migrate `TUICore` modules to domain layer
- [ ] Implement rendering and input adapters
- [ ] Create application services for UI coordination
- [ ] Update supervisor configurations
- [ ] Test basic functionality preservation

**Milestones**:
- [ ] All core rendering works through ports
- [ ] Input handling functions via adapters
- [ ] UI coordination services operational
- [ ] Basic integration tests pass

### Phase 3: Features Migration (Weeks 5-6)
**Objective**: Migrate TUI features to new architecture

**Tasks**:
- [ ] Migrate `TUIFeatures` modules to domain layer
- [ ] Implement file operations and command processing adapters
- [ ] Create feature management application services
- [ ] Update protocol handling
- [ ] Comprehensive integration testing

**Milestones**:
- [ ] File search works through ports
- [ ] Command processing functional
- [ ] Image input handling operational
- [ ] All features integrated successfully

### Phase 4: Optimization & Cleanup (Weeks 7-8)
**Objective**: Optimize and clean up the implementation

**Tasks**:
- [ ] Performance optimization of adapters
- [ ] Remove legacy code references
- [ ] Update documentation
- [ ] Comprehensive testing
- [ ] Code cleanup and formatting

**Milestones**:
- [ ] Performance meets or exceeds original
- [ ] All legacy code removed
- [ ] Documentation updated
- [ ] Full test coverage achieved

## Testing Strategy

### Unit Testing
```elixir
# Port testing with mocks
defmodule QuintessenceTUI.Ports.RenderingTest do
  use ExUnit.Case
  import Mox

  test "renders component successfully" do
    expect(MockRenderer, :render_component, fn :chat, _ -> {:ok, "rendered"} end)

    assert {:ok, "rendered"} = RenderingPort.render_component(:chat, %{})
  end
end

# Domain testing with port mocks
defmodule QuintessenceTUI.Domain.ChatWidgetTest do
  use ExUnit.Case
  import Mox

  test "handles user input" do
    expect(MockInputHandler, :process_input, fn input -> {:ok, processed} end)

    widget = ChatWidget.new()
    assert {:ok, updated} = ChatWidget.handle_input(widget, "test")
  end
end
```

### Integration Testing
```elixir
# Full stack testing
defmodule QuintessenceTUI.Integration.UITest do
  use ExUnit.Case

  test "complete user interaction flow" do
    # Start full application
    {:ok, _pid} = QuintessenceTUI.Application.start()

    # Simulate user interactions
    # Verify state changes
    # Assert UI updates
  end
end
```

### Adapter Testing
```elixir
# Test adapters with real dependencies
defmodule QuintessenceTUI.Infrastructure.TermiteRendererTest do
  use ExUnit.Case

  test "renders with real Termite" do
    renderer = TermiteRenderer.new()
    context = %{width: 80, height: 24}

    assert {:ok, _} = TermiteRenderer.render_component(:chat, context)
  end
end
```

## Rollback Procedures

### Phase-Level Rollback
If issues arise in any phase, rollback follows this pattern:

1. **Stop Application**: Gracefully shut down running processes
2. **Restore Configuration**: Revert to previous configuration files
3. **Switch Dependencies**: Update mix.exs to use legacy modules
4. **Restart Services**: Bring up legacy implementation
5. **Verify Functionality**: Ensure original features work

### Emergency Rollback Script
```bash
#!/bin/bash
# emergency_rollback.sh

echo "Starting emergency rollback..."

# Stop current application
mix stop

# Restore backup configuration
cp config/backup/mix.exs.backup mix.exs
cp config/backup/config.exs.backup config/config.exs

# Remove new structure
rm -rf lib/quintessence_tui

# Restore legacy structure
mv lib/legacy/* lib/
rmdir lib/legacy

# Restart with legacy code
mix compile
mix start
```

### Data Preservation
- **Configuration**: Automatic backup before changes
- **State**: Export current state before migration
- **Logs**: Preserve all logs during transition
- **Metrics**: Continue monitoring during rollback

## Success Criteria

### Functional Requirements
- [ ] All existing TUI features preserved
- [ ] Performance meets or exceeds current levels
- [ ] No breaking changes to user experience
- [ ] Backward compatibility maintained

### Architectural Requirements
- [ ] Clean hexagonal architecture implemented
- [ ] Proper dependency inversion achieved
- [ ] Consistent naming conventions applied
- [ ] Modular, testable code structure

### Quality Requirements
- [ ] Test coverage >90% for new architecture
- [ ] Documentation updated and accurate
- [ ] Code formatting and style consistent
- [ ] Performance benchmarks established

## Risk Mitigation

### Technical Risks
- **Port Definition Errors**: Comprehensive port testing before implementation
- **Adapter Performance**: Performance testing at each phase
- **Integration Issues**: Incremental migration with thorough testing

### Operational Risks
- **Downtime**: Zero-downtime deployment strategy
- **Data Loss**: Comprehensive backup procedures
- **User Impact**: Feature flags for gradual rollout

### Mitigation Strategies
- **Automated Testing**: Extensive test suite for all components
- **Gradual Rollout**: Feature flags for controlled deployment
- **Monitoring**: Comprehensive metrics and alerting
- **Documentation**: Detailed rollback and recovery procedures

## Conclusion

This specification provides a comprehensive roadmap for implementing consistent hexagonal architecture across the Quintessence codebase. The phased approach ensures minimal disruption while establishing a solid architectural foundation for future development. The focus on ports and adapters enables clean separation of concerns, improved testability, and maintainability.

The implementation prioritizes:
- **Consistency**: Unified architectural patterns across all layers
- **Maintainability**: Clean separation of concerns and dependency inversion
- **Testability**: Comprehensive testing strategy with mocked dependencies
- **Reliability**: Robust rollback procedures and error handling
- **Performance**: Optimized adapters that meet or exceed current performance

This architectural transformation will position Quintessence for sustainable long-term development while preserving all existing functionality.