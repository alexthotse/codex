# Quintessence Setup Guide

## Overview

This guide provides comprehensive instructions for setting up the Quintessence Elixir development environment. The setup focuses on creating a reproducible, AI-assisted development workflow using Nix flakes, tmux, and Livebook.

## Prerequisites

### System Requirements

- **Operating System**: Linux (Ubuntu 20.04+), macOS (10.15+), or NixOS
- **CPU**: x86_64 or ARM64 architecture
- **Memory**: Minimum 4GB RAM, recommended 8GB+
- **Storage**: 2GB free space for dependencies

### Required Software

1. **Nix Package Manager**:
   ```bash
   # Install Nix (single-user)
   curl -L https://nixos.org/nix/install | sh

   # For multi-user installation (recommended for teams)
   curl -L https://nixos.org/nix/install | sh -s -- --daemon
   ```

2. **Enable Flakes**:
   ```bash
   # Add to ~/.config/nix/nix.conf or /etc/nix/nix.conf
   experimental-features = nix-command flakes
   ```

3. **Git** (for repository management)

## Quick Setup

### 1. Clone the Repository

```bash
git clone <repository-url>
cd codex
```

### 2. Enter Development Environment

```bash
# Enter the flake-based development environment
nix develop
```

### 3. Start Livebook Servers

```bash
# Start all Livebook instances
./scripts/livebook_setup.sh
```

### 4. Set up Tmux Sessions (Optional)

```bash
# Create AI-optimized tmux sessions
./scripts/tmux_setup.sh
```

## Detailed Setup Instructions

### Development Environment Setup

The project uses Nix flakes to provide a reproducible development environment:

```bash
# List available flake outputs
nix flake show

# Enter development shell for specific project
nix develop .#backend-core
nix develop .#tui-core
nix develop .#tui-features
```

### Project Structure

```
codex/
├── backend-core/              # Core Elixir backend services
│   └── quintessence_elixir/   # Phoenix/Elixir application with OTP
│       ├── lib/               # Application code
│       ├── test/              # Tests
│       ├── livebook/          # Interactive notebooks
│       └── mix.exs            # Project configuration
├── quintessence_cli/          # Minimal CLI interface
│   ├── lib/                   # CLI core logic with Termite
│   ├── config/                # Configuration files
│   ├── test/                  # CLI tests
│   └── mix.exs                # CLI project configuration
├── quintessence_tui/          # Full TUI with AI integrations
│   ├── lib/                   # TUI application logic
│   │   ├── ports/             # Hexagonal architecture ports
│   │   ├── infrastructure/    # AI adapter implementations
│   │   ├── domain/            # Business logic
│   │   ├── application/       # Application services
│   │   └── supervisors/       # Process supervision
│   ├── config/                # Configuration files
│   ├── test/                  # TUI tests
│   └── mix.exs                # TUI project configuration
├── quintessence_gui/          # Advanced GUI development environment
│   ├── lib/                   # GUI application logic
│   ├── livebook/              # Specialized engineering notebooks
│   ├── config/                # Configuration files
│   ├── test/                  # GUI tests
│   └── mix.exs                # GUI project configuration
├── scripts/                   # Development scripts
│   ├── livebook_setup.sh      # Livebook management
│   ├── tmux_setup.sh          # Tmux session setup
│   └── tmux.conf              # Tmux configuration
└── docs/                      # Documentation
```

### Livebook Configuration

#### Starting Livebook

```bash
# Start all Livebook servers
./scripts/livebook_setup.sh

# Check status
./scripts/livebook_status.sh
```

#### Accessing Livebook Interfaces

- **Backend Development**: http://localhost:8080
- **TUI Core Development**: http://localhost:8081
- **TUI Features Development**: http://localhost:8082

#### Available Notebooks

**Backend Core (`/backend-core/quintessence_elixir/livebook/`)**:
- `development.livemd` - Interactive development environment
- `monitoring.livemd` - Real-time system monitoring

**TUI Projects**:
- Interactive component testing
- Performance analysis
- Feature development notebooks

### Tmux Configuration

#### Basic Setup

```bash
# Copy tmux configuration
cp scripts/tmux.conf ~/.tmux.conf

# Install TPM (Tmux Plugin Manager)
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm

# Install plugins (press prefix + I in tmux)
tmux
# Then press: Ctrl-a + I
```

#### AI-Optimized Workflow

```bash
# Create development sessions
./scripts/tmux_setup.sh

# Attach to sessions
tmux attach -t dev-backend-core
tmux attach -t ai-tui-core
```

#### Key Bindings

- `prefix + a`: Open AI chat pane
- `prefix + m`: Open MCP server pane
- `prefix + L`: Open Livebook pane
- `prefix + e`: Run mix test
- `prefix + c`: Run mix compile
- `prefix + S`: Start Phoenix server

## Environment Configuration

### Application Configuration

Each Elixir project uses standard Mix configuration:

```bash
# Development configuration
cp backend-core/quintessence_elixir/config/dev.exs.example config/dev.exs

# Edit configuration as needed
vim backend-core/quintessence_elixir/config/dev.exs
```

### Environment Variables

```bash
# Set environment variables
export MIX_ENV=dev
export DATABASE_URL=postgresql://localhost/codex_dev
export SECRET_KEY_BASE=$(mix phx.gen.secret)
```

## Development Workflow

### 1. Choose Your Development Interface

#### CLI Mode (Minimal Interface)
```bash
# Enter CLI development environment
nix develop .#quintessence-cli

# Run the CLI
cd quintessence_cli
mix run --no-halt
# Shows: {[quintessence] > }
```

#### TUI Mode (AI-Assisted Development)
```bash
# Enter TUI development environment
nix develop .#quintessence-tui

# Run the TUI with AI integrations
cd quintessence_tui
mix run --no-halt
# Full terminal UI with Codex, Claude Code, Qwen-CLI, etc.
```

#### GUI Mode (Advanced Engineering)
```bash
# Enter GUI development environment
nix develop .#quintessence-gui

# Start Livebook for advanced engineering
cd quintessence_gui
./scripts/livebook_setup.sh
# Visit http://localhost:8080 for super engineering environment
```

### 2. AI-Assisted Development

```bash
# For TUI mode, AI integrations are built-in
# For GUI mode, use Livebook with advanced notebooks
# For CLI mode, focus on essential operations
```

### 3. Testing and Debugging

```bash
# Run tests
cd backend-core/quintessence_elixir
mix test

# Run with coverage
mix test --cover

# Interactive testing in Livebook
# Use the development notebook for exploratory testing
```

### 4. Performance Monitoring

```bash
# Access monitoring dashboard
# Visit http://localhost:8080 and open monitoring.livemd

# Or use tmux monitoring
tmux attach -t dev-backend-core
# Use monitoring commands in tmux
```

## Troubleshooting

### Common Issues

#### Nix/Flakes Issues

```bash
# Update flake lock file
nix flake update

# Clear nix cache
nix store gc

# Debug flake evaluation
nix flake check
```

#### Livebook Issues

```bash
# Kill existing Livebook processes
pkill -f livebook

# Check port availability
lsof -i :8080

# Restart Livebook
./scripts/livebook_setup.sh
```

#### Tmux Issues

```bash
# Reload tmux configuration
tmux source ~/.tmux.conf

# Kill all tmux sessions
tmux kill-server

# Restart tmux setup
./scripts/tmux_setup.sh
```

### Getting Help

1. **Check Documentation**:
   - [Livebook Integration Guide](./docs/LIVEBOOK_INTEGRATION.md)
   - [TMUX Team Guide](./scripts/TMUX_TEAM_GUIDE.md)
   - [Architecture Documentation](./docs/ARCHITECTURE_ELIXIR.md)

2. **Development Notebooks**:
   - Use Livebook notebooks for interactive debugging
   - Check monitoring dashboards for system diagnostics

3. **Community Resources**:
   - Elixir Forum: https://elixirforum.com
   - Livebook Discussions: https://github.com/livebook-dev/livebook/discussions

## Advanced Configuration

### Custom Nix Environment

Create custom development environments:

```nix
# flake.nix - Add custom packages
{
  inputs = { ... };

  outputs = { ... }: {
    devShells.x86_64-linux.custom = pkgs.mkShell {
      buildInputs = with pkgs; [
        elixir
        erlang
        postgresql
        # Add custom packages here
      ];
    };
  };
}
```

### CI/CD Integration

The flake-based setup works seamlessly with CI/CD:

```yaml
# .github/workflows/ci.yml
name: CI
on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - uses: cachix/install-nix-action@v20
      - run: nix develop --command mix test
```

## Performance Optimization

### Development Environment

- Use SSD storage for better performance
- Allocate sufficient RAM (8GB+ recommended)
- Use latest Nix version for better caching

### Livebook Optimization

- Limit notebook cell execution for large datasets
- Use appropriate sampling for monitoring
- Clean up unused notebooks regularly

### Tmux Optimization

- Configure appropriate history limits
- Use efficient pane layouts
- Monitor resource usage of long-running sessions

## Security Considerations

### Development Environment

- Use separate databases for development/testing
- Avoid committing sensitive configuration
- Use environment variables for secrets

### Livebook Security

- Livebook servers run locally by default
- Configure authentication for team access
- Use HTTPS in production environments

## Next Steps

1. **Explore the Codebase**: Use Livebook notebooks to understand the system
2. **Run Tests**: Execute the full test suite
3. **Monitor Performance**: Set up continuous monitoring
4. **Customize Environment**: Adapt the setup for your workflow
5. **Contribute**: Follow the contributing guidelines

## Support

For issues and questions:
- Check existing documentation
- Use Livebook notebooks for debugging
- Create issues in the project repository
- Join community discussions

---

**🎉 Welcome to AI-assisted Elixir development with Quintessence!**

This setup provides a modern, reproducible development environment optimized for Elixir development with AI assistance. The combination of Nix flakes, Livebook, and tmux creates an efficient workflow for building robust Elixir applications.