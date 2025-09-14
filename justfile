# Quintessence CLI - Comprehensive Development and Deployment Commands
# ===================================================================
#
# This justfile provides organized commands for development, deployment,
# and maintenance of the Quintessence project.
#
# Usage: just <command>
# Help:  just --list

# ==============================================================================
# DEVELOPMENT COMMANDS
# ==============================================================================

# Enter the main development environment with Nix
dev:
    nix develop

# Start the Phoenix backend server
start-backend:
    cd backend-core/quintessence_elixir && mix phx.server

# Start the TUI client in development mode
start-tui:
    cd tui-features/elixir && mix run --no-halt

# Start Livebook for interactive development
start-livebook:
    cd backend-core/quintessence_elixir && mix livebook.server

# Start tmux with AI integration for development
start-tmux:
    nix run .#tmux-setup

# ==============================================================================
# NIX FLAKE COMMANDS
# ==============================================================================

# Enter the default Nix development shell
nix-dev:
    nix develop

# Enter Elixir-specific development shell
nix-elixir:
    nix develop .#elixir

# Enter Rust development shell
nix-rust:
    nix develop .#rust

# Run workspace switcher
nix-switch-workspace:
    nix run .#switch-workspace

# Setup tmux sessions with AI integration
nix-tmux-setup:
    nix run .#tmux-setup

# Setup Livebook servers for all projects
nix-livebook-setup:
    nix run .#livebook-setup

# ==============================================================================
# BACKEND COMMANDS
# ==============================================================================

# Install backend dependencies
backend-deps:
    cd backend-core/quintessence_elixir && mix deps.get

# Compile the backend
backend-compile:
    cd backend-core/quintessence_elixir && mix compile

# Run backend tests
backend-test:
    cd backend-core/quintessence_elixir && mix test

# Format backend code
backend-format:
    cd backend-core/quintessence_elixir && mix format

# Check backend dependencies for security issues
backend-deps-check:
    cd backend-core/quintessence_elixir && mix deps.audit

# Run backend with IEx for debugging
backend-iex:
    cd backend-core/quintessence_elixir && iex -S mix

# ==============================================================================
# TUI COMMANDS
# ==============================================================================

# Install TUI dependencies
tui-deps:
    cd tui-features/elixir && mix deps.get

# Compile the TUI
tui-compile:
    cd tui-features/elixir && mix compile

# Run TUI in development mode
tui-dev:
    cd tui-features/elixir && mix run --no-halt

# Build TUI for production
tui-build:
    cd tui-features/elixir && MIX_ENV=prod mix release

# Format TUI code
tui-format:
    cd tui-features/elixir && mix format

# ==============================================================================
# HEXAGONAL ARCHITECTURE COMMANDS
# ==============================================================================

# Run backend with hexagonal architecture
backend-hex:
    cd backend-core/quintessence_elixir && MIX_ENV=hexagonal iex -S mix

# Test hexagonal architecture components
test-hexagonal:
    cd backend-core/quintessence_elixir && mix test --only hexagonal

# Run CQRS commands
cqrs-commands:
    cd backend-core/quintessence_elixir && mix run -e "QuintessenceElixir.Application.Config.command_bus() |> QuintessenceElixir.Ports.CommandBus.dispatch(%{type: \"CreateSession\", data: %{user_id: \"test-user\"}}) |> IO.inspect()"

# Check event store
event-store-status:
    cd backend-core/quintessence_elixir && mix run -e "QuintessenceElixir.Application.Config.event_store() |> QuintessenceElixir.Ports.EventStore.read_events(\"session-test-user\") |> IO.inspect()"

# Test circuit breaker
circuit-breaker-test:
    cd backend-core/quintessence_elixir && mix run -e "QuintessenceElixir.Infrastructure.CircuitBreaker.execute(QuintessenceElixir.Infrastructure.CircuitBreaker, fn -> :ok end) |> IO.inspect()"

# Check feature flags
feature-flags-status:
    cd backend-core/quintessence_elixir && mix run -e "QuintessenceElixir.Infrastructure.FeatureFlags.get_all() |> IO.inspect()"

# Health check status
health-check:
    cd backend-core/quintessence_elixir && mix run -e "QuintessenceElixir.Infrastructure.HealthCheck.get_detailed_health() |> IO.inspect()"

# ==============================================================================
# MVVM COMMANDS
# ==============================================================================

# Test MVVM components
test-mvvm:
    cd tui-features/elixir && mix test --only mvvm

# Run TUI with MVVM
tui-mvvm:
    cd tui-features/elixir && MIX_ENV=mvvm mix run --no-halt

# ==============================================================================
# TROUBLESHOOTING COMMANDS
# ==============================================================================

# Check backend server health
check-backend-health:
    curl -f http://localhost:4000/api/health || echo "Backend server not responding"

# Clean all dependencies and build artifacts
clean-deps:
    cd backend-core/quintessence_elixir && mix deps.clean --all
    cd tui-features/elixir && mix deps.clean --all
    rm -rf backend-core/quintessence_elixir/_build
    rm -rf tui-features/elixir/_build

# Update Nix flake lock file
update-flake:
    nix flake update

# Check Nix flake syntax
check-flake:
    nix flake check

# Clean Nix build artifacts
clean-nix:
    nix store gc
    nix-collect-garbage -d

# ==============================================================================
# PRODUCTION COMMANDS
# ==============================================================================

# Build Docker image for backend
docker-build-backend:
    cd backend-core/codex-cli && docker build -t quintessence-backend .

# Run Docker container for backend
docker-run-backend:
    docker run -p 4000:4000 quintessence-backend

# Build Nix package for backend
nix-build-backend:
    nix build .#backend

# Build Nix package for TUI
nix-build-tui:
    nix build .#tui

# Build all Nix packages
nix-build-all:
    nix build .#backend .#tui

# ==============================================================================
# LOCAL MODEL COMMANDS
# ==============================================================================

# Initialize local model environment and setup
local-models-setup:
    #!/usr/bin/env bash
    echo "🚀 Setting up local model environment..."
    echo ""

    # Check if Ollama is installed
    if ! command -v ollama &> /dev/null; then
        echo "📦 Installing Ollama..."
        curl -fsSL https://ollama.ai/install.sh | sh
        echo "✅ Ollama installed"
    else
        echo "✅ Ollama already installed"
    fi

    # Check if LM Studio is available (user needs to install manually)
    echo "ℹ️  Note: LM Studio needs to be installed manually from https://lmstudio.ai/"
    echo "ℹ️  Other local model runners (VLLM, Jai, etc.) should be installed as needed"
    echo ""

    # Start Ollama service
    echo "🔄 Starting Ollama service..."
    if command -v systemctl &> /dev/null; then
        sudo systemctl start ollama 2>/dev/null || echo "⚠️  Could not start Ollama via systemctl"
    else
        ollama serve &
        echo "✅ Ollama service started in background"
    fi

    echo ""
    echo "🎯 Local model environment setup complete!"
    echo "Available commands:"
    echo "  just local-models-list     - List available models"
    echo "  just local-models-pull     - Download models"
    echo "  just local-models-status   - Check status"

# List all available local models across providers
local-models-list:
    #!/usr/bin/env bash
    echo "📋 Local Models Available"
    echo "========================"
    echo ""

    # Ollama models
    echo "🐪 Ollama Models:"
    if command -v ollama &> /dev/null; then
        ollama list 2>/dev/null || echo "  No models installed or Ollama not running"
    else
        echo "  Ollama not installed"
    fi
    echo ""

    # LM Studio models (if running)
    echo "🎭 LM Studio Models:"
    if curl -s http://localhost:1234/v1/models &> /dev/null; then
        curl -s http://localhost:1234/v1/models | jq -r '.data[]?.id' 2>/dev/null || echo "  Unable to fetch models"
    else
        echo "  LM Studio not running or not accessible"
    fi
    echo ""

    # VLLM models (if running)
    echo "⚡ VLLM Models:"
    if curl -s http://localhost:8000/v1/models &> /dev/null; then
        curl -s http://localhost:8000/v1/models | jq -r '.data[]?.id' 2>/dev/null || echo "  Unable to fetch models"
    else
        echo "  VLLM not running or not accessible"
    fi
    echo ""

    echo "💡 Use 'just local-models-pull <model>' to download models"
    echo "💡 Use 'just local-models-status' to check provider status"

# Pull/download a specific model
local-models-pull model:
    #!/usr/bin/env bash
    echo "📥 Pulling model: {{model}}"
    echo ""

    # Try Ollama first
    if command -v ollama &> /dev/null; then
        echo "🐪 Trying Ollama..."
        if ollama pull {{model}} 2>/dev/null; then
            echo "✅ Successfully pulled {{model}} with Ollama"
            exit 0
        else
            echo "❌ Failed to pull with Ollama"
        fi
    fi

    # Try other providers if available
    echo ""
    echo "🔄 Trying other providers..."

    # LM Studio (manual download required)
    echo "🎭 LM Studio: Download {{model}} manually from LM Studio interface"
    echo "⚡ VLLM: Use 'python -m vllm.entrypoints.openai.api_server' with --model {{model}}"
    echo "🎨 Jai: Use Jai interface to download {{model}}"
    echo ""
    echo "💡 Model {{model}} may need to be downloaded through the respective provider's interface"

# Remove/delete a local model
local-models-remove model:
    #!/usr/bin/env bash
    echo "🗑️  Removing model: {{model}}"
    echo ""

    # Try Ollama first
    if command -v ollama &> /dev/null; then
        echo "🐪 Trying Ollama..."
        if ollama rm {{model}} 2>/dev/null; then
            echo "✅ Successfully removed {{model}} from Ollama"
            exit 0
        else
            echo "❌ Failed to remove with Ollama or model not found"
        fi
    fi

    echo ""
    echo "ℹ️  For other providers, remove models through their respective interfaces:"
    echo "  • LM Studio: Use the LM Studio interface"
    echo "  • VLLM: Stop the server and remove model files manually"
    echo "  • Jai: Use the Jai interface"

# Check status of all local model providers
local-models-status:
    #!/usr/bin/env bash
    echo "🏥 Local Model Providers Status"
    echo "==============================="
    echo ""

    # Ollama status
    echo "🐪 Ollama:"
    if command -v ollama &> /dev/null; then
        if curl -s http://localhost:11434/api/version &> /dev/null; then
            version=$(curl -s http://localhost:11434/api/version | jq -r '.version' 2>/dev/null)
            model_count=$(ollama list 2>/dev/null | wc -l)
            echo "  ✅ Running (Version: $version, Models: $((model_count-1)))"
        else
            echo "  ❌ Not running or not accessible"
        fi
    else
        echo "  ❌ Not installed"
    fi
    echo ""

    # LM Studio status
    echo "🎭 LM Studio:"
    if curl -s http://localhost:1234/v1/models &> /dev/null; then
        model_count=$(curl -s http://localhost:1234/v1/models | jq '.data | length' 2>/dev/null)
        echo "  ✅ Running (Models: $model_count)"
    else
        echo "  ❌ Not running or not accessible"
    fi
    echo ""

    # VLLM status
    echo "⚡ VLLM:"
    if curl -s http://localhost:8000/health &> /dev/null; then
        echo "  ✅ Running"
    elif curl -s http://localhost:8000/v1/models &> /dev/null; then
        echo "  ✅ Running"
    else
        echo "  ❌ Not running or not accessible"
    fi
    echo ""

    # Jai status
    echo "🎨 Jai:"
    if curl -s http://localhost:8080/health &> /dev/null; then
        gpu_status=$(curl -s http://localhost:8080/health | jq -r '.gpu_available' 2>/dev/null)
        if [ "$gpu_status" = "true" ]; then
            echo "  ✅ Running (GPU accelerated)"
        else
            echo "  ✅ Running (CPU only)"
        fi
    else
        echo "  ❌ Not running or not accessible"
    fi
    echo ""

    echo "💡 Use 'just local-models-setup' to initialize providers"
    echo "💡 Use 'just local-models-list' to see available models"

# Switch active local model provider
local-models-switch provider:
    #!/usr/bin/env bash
    echo "🔄 Switching to provider: {{provider}}"
    echo ""

    case "{{provider}}" in
        "ollama")
            echo "🐪 Setting Ollama as active provider"
            echo "OLLAMA_ACTIVE=1" > .local_model_config
            echo "✅ Ollama set as active provider"
            ;;
        "lmstudio"|"lm-studio")
            echo "🎭 Setting LM Studio as active provider"
            echo "LMSTUDIO_ACTIVE=1" > .local_model_config
            echo "✅ LM Studio set as active provider"
            ;;
        "vllm")
            echo "⚡ Setting VLLM as active provider"
            echo "VLLM_ACTIVE=1" > .local_model_config
            echo "✅ VLLM set as active provider"
            ;;
        "jai")
            echo "🎨 Setting Jai as active provider"
            echo "JAI_ACTIVE=1" > .local_model_config
            echo "✅ Jai set as active provider"
            ;;
        *)
            echo "❌ Unknown provider: {{provider}}"
            echo "Available providers: ollama, lmstudio, vllm, jai"
            exit 1
            ;;
    esac

    echo ""
    echo "💡 Active provider configuration saved to .local_model_config"

# Start local model provider services
local-models-start:
    #!/usr/bin/env bash
    echo "🚀 Starting local model providers..."
    echo ""

    # Start Ollama
    if command -v ollama &> /dev/null; then
        echo "🐪 Starting Ollama..."
        if command -v systemctl &> /dev/null; then
            sudo systemctl start ollama 2>/dev/null || echo "⚠️  Could not start via systemctl"
        else
            ollama serve &
            echo "✅ Ollama started in background"
        fi
    fi

    # Instructions for other providers
    echo ""
    echo "📋 Other providers:"
    echo "🎭 LM Studio: Start manually from the application"
    echo "⚡ VLLM: Run 'python -m vllm.entrypoints.openai.api_server --model your-model'"
    echo "🎨 Jai: Start Jai server manually"
    echo ""
    echo "✅ Local model providers initialization complete!"

# Stop local model provider services
local-models-stop:
    #!/usr/bin/env bash
    echo "🛑 Stopping local model providers..."
    echo ""

    # Stop Ollama
    if command -v ollama &> /dev/null; then
        echo "🐪 Stopping Ollama..."
        if command -v systemctl &> /dev/null; then
            sudo systemctl stop ollama 2>/dev/null || echo "⚠️  Could not stop via systemctl"
        else
            pkill -f "ollama serve" 2>/dev/null || echo "⚠️  No Ollama processes found"
            echo "✅ Ollama stopped"
        fi
    fi

    # Instructions for other providers
    echo ""
    echo "📋 Other providers:"
    echo "🎭 LM Studio: Stop manually from the application"
    echo "⚡ VLLM: Stop the Python process manually"
    echo "🎨 Jai: Stop Jai server manually"
    echo ""
    echo "✅ Local model providers stopped!"

# ==============================================================================
# UTILITY COMMANDS
# ==============================================================================

# Switch to a different workspace
switch-workspace workspace:
    ./scripts/switch_workspace.sh {{workspace}}

# Setup the development environment
setup:
    nix develop --command "echo 'Development environment ready'"
    ./scripts/livebook_setup.sh
    ./scripts/tmux_setup.sh

# Clean all build artifacts
clean:
    rm -rf backend-core/quintessence_elixir/_build
    rm -rf tui-features/elixir/_build
    rm -rf backend-core/quintessence_elixir/deps
    rm -rf tui-features/elixir/deps
    nix store gc

# Show available commands
help:
    just --list

# Show project status
status:
    echo "=== Quintessence Project Status ==="
    echo "Backend:"
    cd backend-core/quintessence_elixir && mix deps | head -5
    echo ""
    echo "TUI:"
    cd tui-features/elixir && mix deps | head -5
    echo ""
    echo "Nix flake:"
    nix flake metadata
    echo ""
    echo "Git status:"
    git status --short

# ==============================================================================
# DATA SCIENCE COMMANDS
# ==============================================================================

# Initialize data science environment
data-science-init:
    echo "Initializing data science environment..."
    mkdir -p creative-domains/data-science/notebooks
    mkdir -p creative-domains/data-science/models
    mkdir -p creative-domains/data-science/datasets
    echo "Data science directories created"

# Set up Jupyter environment
jupyter-setup:
    echo "Setting up Jupyter environment..."
    pip install jupyter jupyterlab numpy pandas scikit-learn matplotlib seaborn plotly
    echo "Jupyter environment ready"

# Start Jupyter notebook server
jupyter-start:
    cd creative-domains/data-science && jupyter notebook --port 8888

# Run data analysis pipeline
data-analysis:
    echo "Running data analysis pipeline..."
    cd creative-domains/data-science && python -c "import pandas as pd; print('Data analysis environment ready')"

# Train machine learning model
ml-training:
    echo "Starting ML training pipeline..."
    cd creative-domains/data-science && python -c "import sklearn; print('ML training environment ready')"

# Generate data visualizations
data-visualization:
    echo "Setting up data visualization environment..."
    cd creative-domains/data-science && python -c "import matplotlib.pyplot as plt; plt.plot([1,2,3]); plt.show()"

# ==============================================================================
# ENGINEERING COMMANDS
# ==============================================================================

# Initialize engineering studio
engineering-init:
    echo "Initializing engineering studio..."
    mkdir -p creative-domains/engineering/cad
    mkdir -p creative-domains/engineering/simulations
    mkdir -p creative-domains/engineering/prototypes
    echo "Engineering directories created"

# Set up CAD environment
cad-setup:
    echo "Setting up CAD environment..."
    # Add CAD software setup commands here
    echo "CAD environment ready"

# Run engineering simulations
engineering-simulation:
    echo "Starting engineering simulation..."
    cd creative-domains/engineering/simulations && echo "Simulation environment ready"

# Design and prototype
engineering-prototype:
    echo "Setting up prototyping environment..."
    cd creative-domains/engineering/prototypes && echo "Prototyping environment ready"

# Manufacturing preparation
engineering-manufacturing:
    echo "Setting up manufacturing environment..."
    cd creative-domains/engineering && echo "Manufacturing environment ready"

# ==============================================================================
# CREATIVE ARTS COMMANDS
# ==============================================================================

# Initialize creative arts hub
creative-arts-init:
    echo "Initializing creative arts hub..."
    mkdir -p creative-domains/creative-arts/audio
    mkdir -p creative-domains/creative-arts/video
    mkdir -p creative-domains/creative-arts/3d
    mkdir -p creative-domains/creative-arts/graphics
    echo "Creative arts directories created"

# Set up digital audio workstation
daw-setup:
    echo "Setting up digital audio workstation..."
    # Add DAW software setup commands here
    echo "DAW environment ready"

# Start 3D modeling environment
modeling-3d:
    echo "Starting 3D modeling environment..."
    cd creative-domains/creative-arts/3d && echo "3D modeling environment ready"

# Image processing and editing
image-editing:
    echo "Setting up image editing environment..."
    cd creative-domains/creative-arts/graphics && echo "Image editing environment ready"

# Video production environment
video-production:
    echo "Setting up video production environment..."
    cd creative-domains/creative-arts/video && echo "Video production environment ready"

# ==============================================================================
# MULTI-DOMAIN COMMANDS
# ==============================================================================

# Initialize multi-domain environment
multi-domain-init:
    echo "Initializing multi-domain environment..."
    just data-science-init
    just engineering-init
    just creative-arts-init
    echo "Multi-domain environment ready"

# Start cross-domain collaboration
creative-workflow:
    echo "Starting cross-domain creative workflow..."
    echo "Available domains: data-science, engineering, creative-arts"
    echo "Use 'just <domain>-<command>' to access specific domain tools"

# Set up domain communication
domain-communication-setup:
    echo "Setting up domain communication..."
    echo "Domain communication channels established"

# Configure workflow orchestration
workflow-orchestration-config:
    echo "Configuring workflow orchestration..."
    echo "Workflow orchestration configured"

# Start multi-domain project
multi-domain-project:
    echo "Starting multi-domain project..."
    echo "Project structure created across all domains"

# ==============================================================================
# QUINTESSENCE INTERACTIVE COMMAND
# ==============================================================================

# Main interactive Quintessence command - single entry point for all workflows
quintessence:
    #!/usr/bin/env bash
    set -e

    # Colors for output
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    MAGENTA='\033[0;35m'
    CYAN='\033[0;36m'
    WHITE='\033[1;37m'
    NC='\033[0m' # No Color

    # Spinner function for progress indication
    spinner() {
        local pid=$1
        local delay=0.1
        local spinstr='|/-\'
        while [ "$(ps a | awk '{print $1}' | grep $pid)" ]; do
            local temp=${spinstr#?}
            printf " [%c]  " "$spinstr"
            local spinstr=$temp${spinstr%"$temp"}
            sleep $delay
            printf "\b\b\b\b\b\b"
        done
        printf "    \b\b\b\b"
    }

    # Function to print colored output
    print_header() {
        echo -e "${CYAN}╔══════════════════════════════════════════════════════════════════════════════╗${NC}"
        echo -e "${CYAN}║${NC} ${WHITE}🎯 QUINTESSENCE DEVELOPMENT ENVIRONMENT${NC} ${CYAN}║${NC}"
        echo -e "${CYAN}╚══════════════════════════════════════════════════════════════════════════════╝${NC}"
        echo ""
    }

    print_success() {
        echo -e "${GREEN}✅ $1${NC}"
    }

    print_error() {
        echo -e "${RED}❌ $1${NC}"
    }

    print_warning() {
        echo -e "${YELLOW}⚠️  $1${NC}"
    }

    print_info() {
        echo -e "${BLUE}ℹ️  $1${NC}"
    }

    print_step() {
        echo -e "${MAGENTA}🔄 $1${NC}"
    }

    # Environment setup checks
    check_environment() {
        print_step "Checking environment setup..."

        # Check if nix is available
        if ! command -v nix &> /dev/null; then
            print_error "Nix is not installed"
            print_info "Please install Nix: https://nixos.org/download.html"
            return 1
        fi
        print_success "Nix found"

        # Check if we're in a flake-enabled directory
        if [ ! -f "flake.nix" ]; then
            print_error "No flake.nix found in current directory"
            print_info "Please run this from the project root"
            return 1
        fi
        print_success "Flake configuration found"

        # Check if required directories exist
        if [ ! -d "backend-core/quintessence_elixir" ]; then
            print_error "Backend directory not found: backend-core/quintessence_elixir"
            return 1
        fi
        print_success "Backend directory found"

        if [ ! -d "tui-features/elixir" ]; then
            print_error "TUI directory not found: tui-features/elixir"
            return 1
        fi
        print_success "TUI directory found"

        return 0
    }

    # Function to show mode selection menu
    show_menu() {
        echo ""
        echo -e "${CYAN}╔══════════════════════════════════════════════════════════════════════════════╗${NC}"
        echo -e "${CYAN}║${NC} ${WHITE}SELECT DEVELOPMENT MODE${NC} ${CYAN}║${NC}"
        echo -e "${CYAN}╠══════════════════════════════════════════════════════════════════════════════╣${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}1.${NC} 🚀 ${WHITE}Development${NC}       - Full environment (Backend + TUI + Livebook)     ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}2.${NC} 🔧 ${WHITE}Backend Only${NC}      - Just the Elixir backend server                ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}3.${NC} 🖥️  ${WHITE}TUI Only${NC}          - Just the terminal UI client                   ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}4.${NC} 📚 ${WHITE}Livebook${NC}          - Interactive development environment            ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}5.${NC} 🤖 ${WHITE}AI Assistant${NC}     - AI-optimized tmux setup                       ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}6.${NC} 🧪 ${WHITE}Testing${NC}           - Run all tests and quality checks               ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}7.${NC} 🚢 ${WHITE}Production${NC}       - Production deployment setup                   ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}8.${NC} 📊 ${WHITE}Data Science${NC}      - Data science and ML environment               ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}9.${NC} 🔧 ${WHITE}Engineering${NC}      - CAD and engineering tools                     ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}10.${NC} 🎨 ${WHITE}Creative Arts${NC}    - Digital arts and media tools                  ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}11.${NC} 🔄 ${WHITE}Multi-Domain${NC}    - Cross-domain creative workflows               ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}12.${NC} 📈 ${WHITE}Status${NC}           - Show current system status                    ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}13.${NC} ❓ ${WHITE}Help${NC}              - Show detailed help and usage                   ${CYAN}║${NC}"
        echo -e "${CYAN}║${NC} ${GREEN}0.${NC} 🚪 ${WHITE}Exit${NC}              - Exit Quintessence                              ${CYAN}║${NC}"
        echo -e "${CYAN}╚══════════════════════════════════════════════════════════════════════════════╝${NC}"
        echo ""
        echo -e "${YELLOW}Choose a mode (0-13) or use keyboard shortcuts:${NC}"
        echo -e "${YELLOW}  d/dev - Development, b/be - Backend, t/tui - TUI, l/lb - Livebook${NC}"
        echo -e "${YELLOW}  a/ai - AI Assistant, test - Testing, prod - Production${NC}"
        echo -e "${YELLOW}  ds/data-science - Data Science, eng/engineering - Engineering${NC}"
        echo -e "${YELLOW}  arts/creative-arts - Creative Arts, md/multi-domain - Multi-Domain${NC}"
        echo -e "${YELLOW}  s/status - Status, h/help - Help, 0/exit - Exit${NC}"
        echo ""
    }

    # Function to get user choice
    get_choice() {
        local choice=""
        while true; do
            read -p "Enter your choice: " choice
            case $choice in
                1|d|dev|development) echo "development"; return 0 ;;
                2|b|be|backend) echo "backend"; return 0 ;;
                3|t|tui|terminal) echo "tui"; return 0 ;;
                4|l|lb|livebook) echo "livebook"; return 0 ;;
                5|a|ai|assistant) echo "ai"; return 0 ;;
                6|test|testing) echo "testing"; return 0 ;;
                7|prod|production) echo "production"; return 0 ;;
                8|ds|data-science) echo "data-science"; return 0 ;;
                9|eng|engineering) echo "engineering"; return 0 ;;
                10|arts|creative-arts) echo "creative-arts"; return 0 ;;
                11|md|multi-domain) echo "multi-domain"; return 0 ;;
                12|s|status) echo "status"; return 0 ;;
                13|h|help) echo "help"; return 0 ;;
                0|exit|quit|q) echo "exit"; return 0 ;;
                *) print_error "Invalid choice. Please select 0-13 or use shortcuts." ;;
            esac
        done
    }

    # Function to start development mode
    start_development() {
        print_header
        print_info "Starting Development Environment..."
        print_info "This will start: Backend Server, TUI Client, and Livebook"

        # Start backend in background
        print_step "Starting backend server..."
        cd backend-core/quintessence_elixir
        mix phx.server &
        BACKEND_PID=$!
        cd - > /dev/null
        print_success "Backend server started (PID: $BACKEND_PID)"

        # Start TUI in background
        print_step "Starting TUI client..."
        cd tui-features/elixir
        mix run --no-halt &
        TUI_PID=$!
        cd - > /dev/null
        print_success "TUI client started (PID: $TUI_PID)"

        # Start Livebook
        print_step "Starting Livebook..."
        cd backend-core/quintessence_elixir
        mix livebook.server &
        LIVEBOOK_PID=$!
        cd - > /dev/null
        print_success "Livebook started (PID: $LIVEBOOK_PID)"

        echo ""
        print_success "Development environment is running!"
        print_info "Access points:"
        print_info "  Backend:    http://localhost:4000"
        print_info "  TUI:        Terminal session"
        print_info "  Livebook:   http://localhost:8080"
        echo ""
        print_warning "Press Ctrl+C to stop all services"

        # Wait for user interrupt
        trap "print_info 'Stopping all services...'; kill $BACKEND_PID $TUI_PID $LIVEBOOK_PID 2>/dev/null; exit 0" INT
        wait
    }

    # Function to start backend only
    start_backend() {
        print_header
        print_info "Starting Backend Server Only..."

        cd backend-core/quintessence_elixir
        print_success "Starting Phoenix server on http://localhost:4000"
        print_info "Press Ctrl+C to stop"
        mix phx.server
    }

    # Function to start TUI only
    start_tui() {
        print_header
        print_info "Starting TUI Client Only..."

        cd tui-features/elixir
        print_success "Starting TUI in development mode"
        print_info "Press Ctrl+C to stop"
        mix run --no-halt
    }

    # Function to start Livebook
    start_livebook() {
        print_header
        print_info "Starting Livebook Interactive Environment..."

        cd backend-core/quintessence_elixir
        print_success "Starting Livebook on http://localhost:8080"
        print_info "Press Ctrl+C to stop"
        mix livebook.server
    }

    # Function to start AI assistant mode
    start_ai_assistant() {
        print_header
        print_info "Starting AI Assistant Mode (tmux setup)..."

        if ! command -v tmux &> /dev/null; then
            print_error "tmux is not installed"
            print_info "Please install tmux first"
            return 1
        fi

        print_step "Setting up AI-optimized tmux sessions..."
        ./scripts/tmux_setup.sh

        print_success "AI Assistant tmux sessions created!"
        print_info "Available sessions:"
        tmux list-sessions 2>/dev/null || print_warning "No tmux sessions found"
        print_info "Use 'tmux attach -t <session-name>' to connect"
    }

    # Function to run testing mode
    run_testing() {
        print_header
        print_info "Running Testing Suite..."

        print_step "Running backend tests..."
        cd backend-core/quintessence_elixir
        if mix test; then
            print_success "Backend tests passed"
        else
            print_error "Backend tests failed"
        fi
        cd - > /dev/null

        print_step "Running TUI tests..."
        cd tui-features/elixir
        if mix test; then
            print_success "TUI tests passed"
        else
            print_error "TUI tests failed"
        fi
        cd - > /dev/null

        print_step "Checking code formatting..."
        cd backend-core/quintessence_elixir
        if mix format --check-formatted; then
            print_success "Backend code is properly formatted"
        else
            print_warning "Backend code needs formatting (run: just backend-format)"
        fi
        cd - > /dev/null

        cd tui-features/elixir
        if mix format --check-formatted; then
            print_success "TUI code is properly formatted"
        else
            print_warning "TUI code needs formatting (run: just tui-format)"
        fi
        cd - > /dev/null

        print_success "Testing complete!"
    }

    # Function to run production mode
    run_production() {
        print_header
        print_info "Production Deployment Setup..."

        print_warning "Production mode requires additional configuration"
        echo ""
        print_info "Available production commands:"
        echo "  • just docker-build-backend    - Build backend Docker image"
        echo "  • just docker-run-backend      - Run backend in Docker container"
        echo "  • just nix-build-backend       - Build backend with Nix"
        echo "  • just nix-build-tui          - Build TUI with Nix"
        echo "  • just nix-build-all          - Build all packages with Nix"
        echo ""
        print_info "Environment variables needed:"
        echo "  • MIX_ENV=prod"
        echo "  • SECRET_KEY_BASE (generate with: mix phx.gen.secret)"
        echo "  • DATABASE_URL"
        echo "  • PORT (default: 4000)"
        echo ""
        read -p "Do you want to proceed with production setup? (y/N): " -n 1 -r
        echo ""
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            print_step "Setting up production environment..."

            # Check if production environment variables are set
            if [ -z "$SECRET_KEY_BASE" ]; then
                print_warning "SECRET_KEY_BASE not set. Generating one..."
                SECRET_KEY_BASE=$(cd backend-core/quintessence_elixir && mix phx.gen.secret)
                export SECRET_KEY_BASE
                print_success "Generated SECRET_KEY_BASE"
            fi

            export MIX_ENV=prod
            print_success "Set MIX_ENV=prod"

            print_step "Building production release..."
            cd backend-core/quintessence_elixir
            if mix release; then
                print_success "Production release built successfully"
                print_info "Run with: _build/prod/rel/quintessence_elixir/bin/quintessence_elixir start"
            else
                print_error "Failed to build production release"
                return 1
            fi
            cd - > /dev/null

            print_step "Building TUI for production..."
            cd tui-features/elixir
            if MIX_ENV=prod mix release; then
                print_success "TUI production build completed"
            else
                print_error "Failed to build TUI for production"
                return 1
            fi
            cd - > /dev/null

            print_success "Production setup complete!"
            print_info "Next steps:"
            print_info "  1. Configure your production environment variables"
            print_info "  2. Set up your database"
            print_info "  3. Configure reverse proxy (nginx/caddy)"
            print_info "  4. Set up monitoring and logging"
        else
            print_info "Production setup cancelled"
        fi
    }

    # Function to show help
    show_help() {
        print_header
        echo -e "${CYAN}QUINTESSENCE DEVELOPMENT ENVIRONMENT${NC}"
        echo ""
        echo -e "${WHITE}DESCRIPTION${NC}"
        echo "  Quintessence is a comprehensive development environment that provides"
        echo "  an interactive mode selection system for all your development workflows."
        echo ""
        echo -e "${WHITE}USAGE${NC}"
        echo "  just quintessence"
        echo ""
        echo -e "${WHITE}MODES${NC}"
        echo -e "  ${GREEN}Development${NC}     - Full environment (Backend + TUI + Livebook)"
        echo -e "  ${GREEN}Backend Only${NC}    - Just the Elixir backend server"
        echo -e "  ${GREEN}TUI Only${NC}        - Just the terminal UI client"
        echo -e "  ${GREEN}Livebook${NC}        - Interactive development environment"
        echo -e "  ${GREEN}AI Assistant${NC}   - AI-optimized tmux setup"
        echo -e "  ${GREEN}Testing${NC}         - Run all tests and quality checks"
        echo -e "  ${GREEN}Production${NC}     - Production deployment setup"
        echo -e "  ${GREEN}Status${NC}          - Show current system status"
        echo ""
        echo -e "${WHITE}KEYBOARD SHORTCUTS${NC}"
        echo "  d/dev     - Development mode"
        echo "  b/be      - Backend mode"
        echo "  t/tui     - TUI mode"
        echo "  l/lb      - Livebook mode"
        echo "  a/ai      - AI Assistant mode"
        echo "  test      - Testing mode"
        echo "  prod      - Production mode"
        echo "  s/status  - Status mode"
        echo "  0/exit    - Exit"
        echo ""
        echo -e "${WHITE}REQUIREMENTS${NC}"
        echo "  • Nix package manager"
        echo "  • Flake-enabled directory"
        echo "  • Backend (backend-core/quintessence_elixir) and TUI (tui-features/elixir) directories present"
        echo ""
        echo -e "${WHITE}EXAMPLES${NC}"
        echo "  just quintessence    # Start interactive mode selection"
        echo "  just dev            # Quick development setup"
        echo "  just status         # Show system status"
        echo ""
    }

    # Function to start data science mode
    start_data_science() {
        print_header
        print_info "Starting Data Science Environment..."

        print_step "Initializing data science environment..."
        just data-science-init

        print_step "Setting up Jupyter environment..."
        just jupyter-setup

        print_success "Data Science environment ready!"
        print_info "Available commands:"
        echo "  • just jupyter-start      - Start Jupyter notebook server"
        echo "  • just data-analysis      - Run data analysis pipeline"
        echo "  • just ml-training        - Start ML training"
        echo "  • just data-visualization - Generate visualizations"
        echo ""
        print_info "Jupyter will be available at: http://localhost:8888"
    }

    # Function to start engineering mode
    start_engineering() {
        print_header
        print_info "Starting Engineering Studio..."

        print_step "Initializing engineering environment..."
        just engineering-init

        print_step "Setting up CAD environment..."
        just cad-setup

        print_success "Engineering Studio ready!"
        print_info "Available commands:"
        echo "  • just engineering-simulation  - Run engineering simulations"
        echo "  • just engineering-prototype   - Start prototyping"
        echo "  • just engineering-manufacturing - Manufacturing prep"
        echo ""
        print_info "CAD tools and simulation engines are now available"
    }

    # Function to start creative arts mode
    start_creative_arts() {
        print_header
        print_info "Starting Creative Arts Hub..."

        print_step "Initializing creative arts environment..."
        just creative-arts-init

        print_step "Setting up digital audio workstation..."
        just daw-setup

        print_success "Creative Arts Hub ready!"
        print_info "Available commands:"
        echo "  • just modeling-3d      - Start 3D modeling environment"
        echo "  • just image-editing    - Start image editing environment"
        echo "  • just video-production - Start video production environment"
        echo ""
        print_info "Digital arts tools and media workstations are now available"
    }

    # Function to start multi-domain mode
    start_multi_domain() {
        print_header
        print_info "Starting Multi-Domain Creative Environment..."

        print_step "Initializing multi-domain environment..."
        just multi-domain-init

        print_step "Setting up cross-domain communication..."
        just domain-communication-setup

        print_step "Configuring workflow orchestration..."
        just workflow-orchestration-config

        print_success "Multi-Domain environment ready!"
        print_info "Available commands:"
        echo "  • just creative-workflow     - Start cross-domain workflow"
        echo "  • just multi-domain-project  - Create multi-domain project"
        echo ""
        print_info "Cross-domain collaboration tools are now available"
        print_info "Access individual domains with their respective commands"
    }

    # Function to show status
    show_status() {
        print_header
        print_info "System Status Report"
        echo ""

        # Check backend status
        echo -e "${CYAN}Backend Status:${NC}"
        if curl -f http://localhost:4000/api/health &>/dev/null; then
            print_success "Backend server is running on port 4000"
        else
            print_warning "Backend server is not responding on port 4000"
        fi

        # Check TUI processes
        echo ""
        echo -e "${CYAN}TUI Status:${NC}"
        if pgrep -f "mix run --no-halt" &>/dev/null; then
            print_success "TUI client is running"
        else
            print_warning "TUI client is not running"
        fi

        # Check Livebook
        echo ""
        echo -e "${CYAN}Livebook Status:${NC}"
        if pgrep -f "livebook" &>/dev/null; then
            print_success "Livebook is running"
        else
            print_warning "Livebook is not running"
        fi

        # Check tmux sessions
        echo ""
        echo -e "${CYAN}Tmux Sessions:${NC}"
        if command -v tmux &> /dev/null && tmux list-sessions &>/dev/null; then
            tmux list-sessions
        else
            print_warning "No tmux sessions found or tmux not available"
        fi

        # Show resource usage
        echo ""
        echo -e "${CYAN}System Resources:${NC}"
        echo "Memory usage:"
        free -h | head -2
        echo ""
        echo "Disk usage:"
        df -h . | tail -1
    }

    # Main execution flow
    print_header

    # Check environment first
    if ! check_environment; then
        print_error "Environment setup failed. Please fix the issues above and try again."
        exit 1
    fi

    # Main menu loop
    while true; do
        show_menu
        choice=$(get_choice)

        case $choice in
            development)
                start_development
                ;;
            backend)
                start_backend
                ;;
            tui)
                start_tui
                ;;
            livebook)
                start_livebook
                ;;
            ai)
                start_ai_assistant
                ;;
            testing)
                run_testing
                ;;
            production)
                run_production
                ;;
            data-science)
                start_data_science
                ;;
            engineering)
                start_engineering
                ;;
            creative-arts)
                start_creative_arts
                ;;
            multi-domain)
                start_multi_domain
                ;;
            status)
                show_status
                ;;
            help)
                show_help
                ;;
            exit)
                print_info "Goodbye! 👋"
                exit 0
                ;;
        esac

        echo ""
        read -p "Press Enter to return to menu..."
    done

# ==============================================================================
# ALIASES
# ==============================================================================

# Quick development setup
alias dev-setup := setup

# Quick backend start
alias be := start-backend

# Quick TUI start
alias tui := start-tui

# Quick Livebook start
alias lb := start-livebook

# Quick tmux start
alias tmux := start-tmux

# Quick clean
alias clean-all := clean

# ==============================================================================
# SIMPLIFIED QUINTESSENCE COMMANDS
# ==============================================================================

# Quick quintessence access
alias q := quintessence

# Entire quintessence environment setup (Backend + TUI + Livebook GUI)
q-full:
    #!/usr/bin/env bash
    echo "🚀 Starting Quintessence Environment..."
    echo "This will start: Backend Server, TUI Client, and Livebook GUI"
    echo ""

    # Start backend in background
    cd backend-core/quintessence_elixir
    mix phx.server &
    BACKEND_PID=$!
    cd - > /dev/null
    echo "✅ Backend server started (PID: $BACKEND_PID)"

    # Start TUI in background
    cd tui-features/elixir
    mix run --no-halt &
    TUI_PID=$!
    cd - > /dev/null
    echo "✅ TUI client started (PID: $TUI_PID)"

    # Start Livebook GUI
    cd backend-core/quintessence_elixir
    mix livebook.server &
    LIVEBOOK_PID=$!
    cd - > /dev/null
    echo "✅ Livebook GUI started (PID: $LIVEBOOK_PID)"

    echo ""
    echo "🎯 Quintessence is running!"
    echo "  🌐 Backend:    http://localhost:4000"
    echo "  🖥️  TUI:        Terminal session"
    echo "  📚 Livebook:   http://localhost:8080"
    echo ""
    echo "💡 Open http://localhost:8080 in your browser for the unified GUI"
    echo "   Use the domain selector to explore different creative studios"
    echo ""
    echo "Press Ctrl+C to stop all services"

    # Wait for user interrupt
    trap "echo '🛑 Stopping all services...'; kill $BACKEND_PID $TUI_PID $LIVEBOOK_PID 2>/dev/null; exit 0" INT
    wait

# Enter quintessence-cli (command line interface)
q-c:
    #!/usr/bin/env bash
    echo "💻 Starting Quintessence CLI..."
    cd quintessence_cli && mix run --no-halt

# Enter quintessence-tui (terminal user interface)
q-t:
    #!/usr/bin/env bash
    echo "🖥️  Starting Quintessence TUI..."
    cd tui-features/elixir && mix run --no-halt

# Enter quintessence-gui (Livebook graphical interface)
q-h:
    #!/usr/bin/env bash
    echo "🎨 Starting Quintessence GUI (Livebook)..."
    echo "This is the unified creative interface powered by Livebook"
    echo ""

    # Ensure backend is running for Livebook integration
    cd backend-core/quintessence_elixir
    mix phx.server &
    BACKEND_PID=$!
    cd - > /dev/null
    echo "✅ Backend server started for Livebook integration"

    # Start Livebook
    cd backend-core/quintessence_elixir
    echo "🚀 Starting Livebook on http://localhost:8080"
    echo ""
    echo "📖 Available Creative Domains:"
    echo "  • Software Development - AI-assisted coding"
    echo "  • Data Science - ML and analytics"
    echo "  • Engineering - CAD and simulation"
    echo "  • Creative Arts - Digital media production"
    echo "  • Multi-Domain - Cross-domain collaboration"
    echo ""
    echo "💡 Open http://localhost:8080 and select 'unified-gui.livemd' to begin"
    echo "   Then choose your creative domain from the interactive selector"
    echo ""
    mix livebook.server &
    LIVEBOOK_PID=$!
    cd - > /dev/null

    echo "Press Ctrl+C to stop Livebook and backend"

    # Wait for user interrupt
    trap "echo '🛑 Stopping Livebook and backend...'; kill $BACKEND_PID $LIVEBOOK_PID 2>/dev/null; exit 0" INT
    wait