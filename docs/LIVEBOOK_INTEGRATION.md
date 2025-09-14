# Livebook Integration Guide

## Overview

Livebook has been integrated into the Codex Elixir development environment to provide interactive development, monitoring, and debugging capabilities. This document explains how to use Livebook effectively within the flake-based development environment.

## Setup

### Prerequisites

- Nix with flakes enabled
- Access to the project flake environment
- Basic familiarity with Elixir

### Starting Livebook

Use the provided setup script to start Livebook servers for all projects:

```bash
./scripts/livebook_setup.sh
```

This will start three Livebook instances:
- **Backend Core**: http://localhost:8080
- **TUI Core**: http://localhost:8081
- **TUI Features**: http://localhost:8082

### Checking Status

Check the status of running Livebook servers:

```bash
./scripts/livebook_status.sh
```

## Available Notebooks

### Backend Core Notebooks

Located in `backend-core/quintessence_elixir/livebook/`:

#### `development.livemd`
Interactive development environment featuring:
- System health monitoring
- Application status tracking
- Process monitoring
- Telemetry integration
- AI/ML model testing
- Performance benchmarking
- Interactive code exploration

#### `monitoring.livemd`
Real-time monitoring dashboard with:
- Memory usage analysis
- Process monitoring
- Application health status
- Telemetry events
- Performance metrics
- Error tracking
- Alert configuration

### TUI Core Notebooks

Located in `tui-core/livebook/`:
- Interactive TUI component testing
- Rendering performance analysis
- User interaction simulation

### TUI Features Notebooks

Located in `tui-features/elixir/livebook/`:
- MCP protocol testing
- Message processing simulation
- Feature integration testing

## Using Livebook Effectively

### Development Workflow

1. **Start Livebook**: Run `./scripts/livebook_setup.sh`
2. **Open Development Notebook**: Navigate to http://localhost:8080 and open `development.livemd`
3. **Interactive Coding**: Use code cells for experimentation
4. **Monitor System**: Switch to `monitoring.livemd` for real-time insights
5. **Debug Issues**: Use error simulation and tracking features

### Key Features

#### Real-time Monitoring
```elixir
# Get current system health
health_check = fn ->
  %{
    timestamp: DateTime.utc_now(),
    memory_usage: :erlang.memory() |> Enum.into(%{}),
    process_count: length(Process.list()),
    uptime: :erlang.statistics(:wall_clock) |> elem(0)
  }
end

health_check.()
```

#### Process Analysis
```elixir
# Monitor top processes by memory
Process.list()
|> Enum.map(fn pid ->
  Process.info(pid, [:registered_name, :memory, :reductions])
end)
|> Enum.reject(&is_nil/1)
|> Enum.sort_by(& &1[:memory], :desc)
|> Enum.take(10)
```

#### Telemetry Integration
```elixir
# Attach telemetry handlers
:telemetry.attach("livebook-monitor", [:codex, :request], fn event, measurements, metadata, _config ->
  IO.inspect({event, measurements, metadata}, label: "Codex Event")
end)
```

### Performance Benchmarking

```elixir
# Quick performance tests
Benchee.run(
  %{
    "simple_calculation" => fn -> Enum.sum(1..10000) end,
    "string_processing" => fn -> Enum.join(1..10000, ",") end
  },
  time: 2,
  memory_time: 1
)
```

## Best Practices

### Environment Management

- Always use the flake-based setup for consistent environments
- Avoid Mix.install in notebooks for production use
- Use the project's dependencies through the flake environment

### Notebook Organization

- Keep notebooks focused on specific tasks
- Use descriptive cell names and comments
- Save important results and configurations
- Document custom functions and their purposes

### Performance Considerations

- Limit process monitoring to reasonable sample sizes
- Use appropriate timing for continuous monitoring
- Clean up telemetry handlers when done
- Monitor memory usage of long-running notebooks

## Integration with AI Tools

### Context7 MCP Server

Livebook integrates with the Context7 MCP server for enhanced AI assistance:

```elixir
# Example: Get library documentation
# This would integrate with the MCP server
# to fetch up-to-date documentation
```

### AI Chat Integration

Use tmux integration for AI chat:
- Press `prefix + a` in tmux to open AI chat pane
- Discuss code with AI while working in Livebook
- Get real-time assistance with debugging

## Troubleshooting

### Common Issues

#### Livebook Won't Start
- Ensure nix and flakes are properly configured
- Check that the project flake is valid
- Verify port availability (8080, 8081, 8082)

#### Notebook Errors
- Check that the application is properly loaded
- Verify dependencies are available in the flake environment
- Ensure proper working directory

#### Performance Issues
- Reduce monitoring frequency
- Limit data collection scope
- Use appropriate sampling rates

### Getting Help

1. Check the monitoring notebook for system diagnostics
2. Review error logs in the monitoring dashboard
3. Use the development notebook for interactive debugging
4. Consult the main project documentation

## Advanced Usage

### Custom Monitoring

Create custom monitoring functions:

```elixir
defmodule CustomMonitor do
  def track_metric(name, value) do
    # Custom metric tracking logic
    IO.inspect({name, value}, label: "Custom Metric")
  end

  def alert_on_threshold(metric, threshold, action) do
    # Alert logic
    if metric > threshold do
      IO.puts("ALERT: #{metric} exceeded threshold #{threshold}")
      apply_action(action)
    end
  end
end
```

### Automated Testing

Set up automated test suites:

```elixir
# Continuous testing setup
test_loop = fn ->
  for _ <- 1..10 do
    # Run test suite
    {output, status} = System.cmd("mix", ["test"], cd: "backend-core/quintessence_elixir")
    IO.inspect({status, output}, label: "Test Results")
    Process.sleep(30000)  # 30 second intervals
  end
end

# Uncomment to start automated testing
# Task.async(test_loop)
```

### Data Export

Export monitoring data for analysis:

```elixir
# Export system data
export_data = fn ->
  data = %{
    timestamp: DateTime.utc_now(),
    system_info: health_check.(),
    processes: Process.list() |> length(),
    memory: :erlang.memory()
  }

  filename = "export_#{DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(["-", ":", "."], "_")}.json"
  File.write!(filename, Jason.encode!(data, pretty: true))
  IO.puts("Data exported to #{filename}")
end

export_data.()
```

## Conclusion

Livebook integration provides a powerful interactive development environment for the Codex Elixir system. By following this guide and leveraging the flake-based setup, developers can:

- Monitor system health in real-time
- Debug issues interactively
- Test code snippets safely
- Collaborate effectively with AI tools
- Maintain consistent development environments

The combination of Livebook, tmux, and the flake-based environment creates an optimal AI-assisted development workflow for Elixir projects.