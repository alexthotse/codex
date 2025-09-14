# Tmux AI-Assisted Elixir Development Guide

## Initial Setup

1. **Install tmux** (if not already installed):
   ```bash
   sudo apt install tmux  # Ubuntu/Debian
   # or
   brew install tmux      # macOS
   ```

2. **Install TPM (Tmux Plugin Manager)**:
   ```bash
   git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
   ```

3. **Install additional plugins**:
   ```bash
   # tmux-yank for clipboard integration
   # tmux-open for opening files/links
   ```

4. **Configure tmux**:
   - Copy the provided config: `cp scripts/tmux.conf ~/.tmux.conf`
   - Or source it in your existing config by adding: `source-file /path/to/codex/scripts/tmux.conf`

5. **Install plugins**:
   - Start tmux: `tmux`
   - Press `prefix + I` (capital I) to install plugins

## Creating AI-Optimized Sessions

Run the setup script to create all sessions:
```bash
./scripts/tmux_setup.sh
```

This creates:
- **Development sessions** (4): dev-tui-core, dev-tui-features, dev-backend-core, dev-integration
- **Testing sessions** (4): test-tui-core, test-tui-features, test-backend-core, test-integration
- **AI-focused sessions** (4): ai-tui-core, ai-tui-features, ai-backend-core, ai-integration
- **Livebook session** (1): livebook-dev

Each AI session has a 4-pane layout optimized for AI-assisted development:
- Left pane: Editor/workspace directory
- Top-right pane: Mix dependencies and compilation
- Bottom-right pane: AI chat integration
- Bottom pane: Livebook interactive development

## Connecting to Sessions

- **Attach to a session**: `tmux attach -t <session_name>` or `tmux a -t <session_name>`
- **List all sessions**: `tmux ls`
- **Switch between sessions**: Inside tmux, press `prefix + s`

## AI-Specific Commands

- **Prefix key**: `Ctrl-a` (instead of default `Ctrl-b`)
- **Open AI chat pane**: `prefix + a`
- **Open MCP server pane**: `prefix + m`
- **Open Livebook pane**: `prefix + L`
- **Run mix test**: `prefix + e`
- **Run mix compile**: `prefix + c`
- **Start Phoenix server**: `prefix + S`
- **AI workflow layouts**:
  - `prefix + 1`: Code + AI chat layout
  - `prefix + 2`: Code + Tests + AI layout
  - `prefix + 3`: Full development layout

## Essential Commands

- **Detach from session**: `prefix + d`
- **Reload config**: `prefix + r`
- **Kill session**: `tmux kill-session -t <session_name>`
- **Create new window**: `prefix + c`
- **Switch windows**: `prefix + n` (next), `prefix + p` (previous)
- **Split panes**: `prefix + %` (vertical), `prefix + "` (horizontal)
- **Navigate panes**: `prefix + h/j/k/l` or mouse click

## Session Persistence & AI Integration

- **Auto-restore**: Sessions are automatically saved and restored when tmux restarts
- **Manual save**: `prefix + Ctrl-s`
- **Manual restore**: `prefix + Ctrl-r`
- **Process restoration**: Includes Elixir, IEx, and Mix processes
- **Pane content capture**: Preserves AI chat and development context

## Elixir Development Workflow

Use the workspace switching script:
```bash
./scripts/switch_workspace.sh <workspace_name>
```

Available workspaces:
- tui-core
- tui-features
- backend-core
- integration

Example:
```bash
./scripts/switch_workspace.sh tui-core
cd tui-core  # In tmux panes
```

## AI-Assisted Development Workflow

1. Run `./scripts/tmux_setup.sh` to create all sessions
2. Attach to AI-focused sessions: `tmux a -t ai-tui-core`
3. Use `prefix + a` to open AI chat pane for real-time assistance
4. Use `prefix + L` to open Livebook for interactive development
5. Use `prefix + m` to integrate with MCP servers and context7
6. Sessions persist across restarts for continuous AI-assisted development

## Livebook Integration

The `livebook-dev` session provides:
- **Phoenix server pane**: Runs the web application
- **Livebook pane**: Interactive Elixir development environment
- Access Livebook at `http://localhost:8080` for:
  - Interactive code execution
  - Data visualization
  - Documentation and monitoring
  - Real-time collaboration

## Troubleshooting

- If plugins don't work: Ensure TPM is installed and plugins are loaded with `prefix + I`
- Session not found: Run `./scripts/tmux_setup.sh` again
- Config issues: Check `~/.tmux.conf` and reload with `prefix + r`
- AI integration issues: Verify MCP server is running and accessible
- Livebook not starting: Ensure Elixir and Livebook are properly installed