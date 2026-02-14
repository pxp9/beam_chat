#!/usr/bin/env bash
# Start a chat client with a TUI.
#
# Usage:
#   ./start_client.sh Alice
#   ./start_client.sh Bob

USERNAME="${1:-User}"
# Generate a unique node name from the username (lowercase)
NODE_NAME=$(echo "$USERNAME" | tr '[:upper:]' '[:lower:]')

echo "=== Starting BeamChat Client as '${USERNAME}' ==="

elixir \
  --name "${NODE_NAME}@127.0.0.1" \
  --cookie beam_chat \
  -S mix run -e "BeamChat.connect(\"server@127.0.0.1\", \"${USERNAME}\")"
