{
  description = "Quintessence - AI-Assisted Elixir Development Environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, flake-utils, rust-overlay, ... }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
        };
        pkgsWithRust = import nixpkgs {
          inherit system;
          overlays = [ rust-overlay.overlays.default ];
        };

        # Elixir and Erlang versions with Beam optimizations
        elixir = pkgs.elixir_1_18;
        erlang = pkgs.erlang;

        # Beam VM optimized packages
        beamPackages = pkgs.beam.packages.erlang;
        elixir_ls = beamPackages.elixir_ls;
        rebar3 = beamPackages.rebar3;

        # Development dependencies with Beam VM optimizations
        devDeps = with pkgs; [
          # Elixir/Erlang with Beam optimizations
          elixir
          erlang
          beamPackages.elixir-ls
          beamPackages.rebar3

          # Development tools
          tmux
          git
          jj
          livebook

          # Build tools
          gcc
          gnumake
          cmake

          # Utilities
          curl
          wget
          jq
          yq
          ripgrep
          fd
          bat
          fzf

          # Local AI Model Runners
          ollama
          # python3Packages.vllm  # Temporarily disabled due to Python 3.13 compatibility
          # python3Packages.jai   # Temporarily disabled
          python3Packages.transformers
          python3Packages.torch
          python3Packages.tokenizers
          python3Packages.accelerate
          python3Packages.safetensors

          # Node.js for frontend tooling
          nodejs
          pnpm

          # Python for scripts
          python3
          python3Packages.pip

          # Database (if needed)
          postgresql

          # Monitoring and debugging
          htop
          iotop
          strace
          ltrace

          # Container tools
          docker
          podman
          buildah

          # System monitoring for Beam VM
          # Note: observer_cli and runtime_tools may not be available in all Erlang versions
        ];

        # Rust development environment
        rustDeps = with pkgsWithRust; [
          rustc
          cargo
          rustfmt
          clippy
          rust-analyzer
        ];

        # Workspace switcher application
        switchWorkspaceApp = pkgs.writeShellApplication {
          name = "quintessence-switch-workspace";
          runtimeInputs = [ pkgs.jj ];
          text = ''
            # Script to switch to a jj workspace directory
            # Usage: quintessence-switch-workspace <workspace_name>

            if [ $# -eq 0 ]; then
              echo "Usage: $0 <workspace_name>"
              echo "Available workspaces:"
              jj workspace list
              exit 1
            fi

            WORKSPACE="$1"

            if [ -d "$WORKSPACE" ]; then
              cd "$WORKSPACE"
              echo "Switched to workspace: $WORKSPACE"
              echo "Current directory: $(pwd)"
              echo "JJ status:"
              jj status
            else
              echo "Workspace directory '$WORKSPACE' does not exist."
              echo "Available workspaces:"
              jj workspace list
              exit 1
            fi
          '';
        };

        # Tmux setup application
        tmuxSetupApp = pkgs.writeShellApplication {
          name = "quintessence-tmux-setup";
          runtimeInputs = [ pkgs.tmux ];
          text = ''
            # Script to set up tmux sessions for AI-assisted Elixir development
            # Creates optimized sessions for Elixir projects with AI integration

            # Function to create a session with AI-optimized layout
            create_session() {
              local session_name=$1
              local workspace=$2

              tmux new-session -d -s "$session_name" -n editor
              tmux split-window -h -t "$session_name":0
              tmux split-window -v -t "$session_name":0.1
              tmux select-pane -t "$session_name":0.0
              tmux send-keys -t "$session_name":0.0 "cd $workspace && clear" C-m
              tmux send-keys -t "$session_name":0.1 "cd $workspace && git status" C-m
              tmux send-keys -t "$session_name":0.2 "cd $workspace && ls -la" C-m
            }

            # Function to create AI-enhanced session with Livebook integration
            create_ai_session() {
              local session_name=$1
              local workspace=$2

              tmux new-session -d -s "$session_name" -n editor
              tmux split-window -h -t "$session_name":0
              tmux split-window -v -t "$session_name":0.1
              tmux split-window -v -t "$session_name":0.2
              tmux select-pane -t "$session_name":0.0
              tmux send-keys -t "$session_name":0.0 "cd $workspace && clear" C-m
              tmux send-keys -t "$session_name":0.1 "cd $workspace && mix deps.get" C-m
              tmux send-keys -t "$session_name":0.2 "cd $workspace && echo 'AI Chat - Use prefix+a to open AI pane'" C-m
              tmux send-keys -t "$session_name":0.3 "cd $workspace && echo 'Livebook - Use prefix+L to open Livebook pane'" C-m
            }

            # Development sessions with AI integration
            create_ai_session "dev-tui-core" "tui-core"
            create_ai_session "dev-tui-features" "tui-features"
            create_ai_session "dev-backend-core" "backend-core"
            create_ai_session "dev-integration" "integration"

            # Testing sessions
            create_session "test-tui-core" "tui-core"
            create_session "test-tui-features" "tui-features"
            create_session "test-backend-core" "backend-core"
            create_session "test-integration" "integration"

            # AI-focused sessions
            create_ai_session "ai-tui-core" "tui-core"
            create_ai_session "ai-tui-features" "tui-features"
            create_ai_session "ai-backend-core" "backend-core"
            create_ai_session "ai-integration" "integration"

            # Livebook development session
            tmux new-session -d -s "livebook-dev" -n livebook
            tmux split-window -h -t "livebook-dev":0
            tmux send-keys -t "livebook-dev":0.0 "cd backend-core && mix phx.server" C-m
            tmux send-keys -t "livebook-dev":0.1 "cd backend-core && livebook server --port 8080" C-m

            echo "Created AI-optimized tmux sessions for Elixir development:"
            tmux list-sessions
          '';
        };

        # Livebook setup application
        livebookSetupApp = pkgs.writeShellApplication {
          name = "quintessence-livebook-setup";
          runtimeInputs = [ pkgs.livebook elixir ];
          text = ''
            # Livebook setup script for flake-based environment
            # Ensures consistent and reproducible Livebook development environment

            set -e

            # Colors for output
            RED='\033[0;31m'
            GREEN='\033[0;32m'
            YELLOW='\033[1;33m'
            BLUE='\033[0;34m'
            NC='\033[0m' # No Color

            # Function to print colored output
            print_status() {
                echo -e "''${BLUE}[INFO]''${NC} $1"
            }

            print_success() {
                echo -e "''${GREEN}[SUCCESS]''${NC} $1"
            }

            print_warning() {
                echo -e "''${YELLOW}[WARNING]''${NC} $1"
            }

            print_error() {
                echo -e "''${RED}[ERROR]''${NC} $1"
            }

            print_status "Setting up Livebook environment with flakes..."

            # Create livebook directory if it doesn't exist
            mkdir -p backend-core/quintessence_elixir/livebook
            mkdir -p tui-core/livebook
            mkdir -p tui-features/elixir/livebook

            # Function to start Livebook for a specific project
            start_livebook() {
                local project_name=$1
                local project_path=$2
                local port=$3

                print_status "Starting Livebook for $project_name on port $port..."

                # Use nix to run livebook with proper environment
                livebook server \
                    --port "$port" \
                    --home "$project_path/livebook" \
                    --name "quintessence-$project_name" \
                    --open \
                    &
            }

            # Start Livebook instances for each project
            print_status "Starting Livebook servers..."

            # Backend Core
            start_livebook "backend-core" "backend-core/quintessence_elixir" "8080"

            # TUI Core
            start_livebook "tui-core" "tui-core" "8081"

            # TUI Features
            start_livebook "tui-features" "tui-features/elixir" "8082"

            print_success "Livebook servers started!"
            print_status "Access URLs:"
            print_status "  Backend Core: http://localhost:8080"
            print_status "  TUI Core:     http://localhost:8081"
            print_status "  TUI Features: http://localhost:8082"

            print_warning "Note: Livebook servers are running in background"
            print_status "To stop them, use: pkill -f livebook"

            # Create a simple monitoring script
            cat > scripts/livebook_status.sh << 'EOF'
            #!/bin/bash
            echo "Livebook Server Status:"
            echo "======================"
            ps aux | grep livebook | grep -v grep | while read line; do
                echo "$line"
            done
            echo ""
            echo "Access URLs:"
            echo "  Backend Core: http://localhost:8080"
            echo "  TUI Core:     http://localhost:8081"
            echo "  TUI Features: http://localhost:8082"
            EOF

            chmod +x scripts/livebook_status.sh

            print_success "Livebook setup complete!"
            print_status "Use './scripts/livebook_status.sh' to check server status"
            print_status "Notebooks are located in each project's livebook/ directory"
          '';
        };

      in
      {
        # Development shells
        devShells = {
          # Main Elixir development environment
          default = pkgs.mkShell {
            buildInputs = devDeps ++ rustDeps;
            shellHook = ''
              echo "🌟 Welcome to Quintessence Development Environment"
              echo "=================================================="
              echo "Available commands:"
              echo "  quintessence-switch-workspace <name>  - Switch jj workspace"
              echo "  quintessence-tmux-setup              - Setup tmux sessions"
              echo "  quintessence-livebook-setup          - Setup Livebook servers"
              echo "  mix                                   - Elixir build tool"
              echo "  livebook                              - Interactive notebooks"
              echo "  jj                                    - Jujutsu version control"
              echo "  observer_cli                          - Beam VM monitoring"
              echo ""
              echo "Project structure:"
              echo "  backend-core/     - Main Elixir backend"
              echo "  tui-core/         - Terminal UI core"
              echo "  tui-features/     - TUI features & MCP"
              echo "  integration/      - Integration tests"
              echo ""
              export MIX_HOME="$PWD/.mix"
              export HEX_HOME="$PWD/.hex"
              export PATH="$MIX_HOME/bin:$HEX_HOME/bin:$PATH"

              # Beam VM optimizations for high-performance Elixir development
              export ERL_AFLAGS="-kernel shell_history enabled +P 1000000 +K true"
              export ELIXIR_ERL_OPTIONS="+P 1000000 +K true +SDio 128"
              export BEAM_SET_SCHEDULER_COUNT="auto"
              export ERL_FULLSWEEP_AFTER=0
              export ERL_MAX_PORTS=65536

              echo "Beam VM optimized for high concurrency and performance"
            '';
          };

          # Elixir-only environment
          elixir = pkgs.mkShell {
            buildInputs = devDeps;
            shellHook = ''
              echo "🧪 Elixir Development Environment"
              echo "=================================="
              export MIX_HOME="$PWD/.mix"
              export HEX_HOME="$PWD/.hex"
              export PATH="$MIX_HOME/bin:$HEX_HOME/bin:$PATH"

              # Beam VM optimizations
              export ERL_AFLAGS="-kernel shell_history enabled +P 1000000"
              export ELIXIR_ERL_OPTIONS="+P 1000000 +K true"
              export BEAM_SET_SCHEDULER_COUNT="auto"

              echo "Beam VM optimized for high concurrency"
            '';
          };


          # Rust development environment
          rust = pkgs.mkShell {
            buildInputs = rustDeps ++ [ pkgs.gcc ];
            shellHook = ''
              echo "🦀 Rust Development Environment"
              echo "==============================="
            '';
          };
        };

        # Applications
        apps = {
          # Workspace switcher
          switch-workspace = {
            type = "app";
            program = "${switchWorkspaceApp}/bin/quintessence-switch-workspace";
          };

          # Tmux setup
          tmux-setup = {
            type = "app";
            program = "${tmuxSetupApp}/bin/quintessence-tmux-setup";
          };

          # Livebook setup
          livebook-setup = {
            type = "app";
            program = "${livebookSetupApp}/bin/quintessence-livebook-setup";
          };

          # Local AI Model Applications
          ollama-server = {
            type = "app";
            program = "${pkgs.ollama}/bin/ollama";
          };

          # vllm-server temporarily disabled due to Python compatibility
          # vllm-server = {
          #   type = "app";
          #   program = "${pkgs.python3Packages.vllm}/bin/vllm";
          # };

          # Default app
          default = {
            type = "app";
            program = "${switchWorkspaceApp}/bin/quintessence-switch-workspace";
          };
        };

        # Packages (for any build artifacts)
        packages = {
          inherit switchWorkspaceApp tmuxSetupApp livebookSetupApp;
        };


      }
    );
}
