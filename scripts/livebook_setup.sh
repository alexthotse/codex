#!/bin/bash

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
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if nix is available
if ! command -v nix &> /dev/null; then
    print_error "Nix is not installed. Please install Nix first."
    print_status "Visit: https://nixos.org/download.html"
    exit 1
fi

# Check if we're in a flake-enabled directory
if [ ! -f "flake.nix" ]; then
    print_error "No flake.nix found in current directory"
    print_status "Please run this script from the project root"
    exit 1
fi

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
    nix develop "$project_path" --command livebook server \
        --port "$port" \
        --home "$project_path/livebook" \
        --name "codex-$project_name" \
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