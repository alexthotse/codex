#!/bin/bash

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