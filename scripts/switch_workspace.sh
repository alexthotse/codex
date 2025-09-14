#!/bin/bash

# Script to switch to a jj workspace directory
# Usage: ./switch_workspace.sh <workspace_name>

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