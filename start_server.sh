#!/usr/bin/env bash
# Start the chat server node.
# This node hosts the BeamChat.Server GenServer that all clients connect to.

echo "=== Starting BeamChat Server ==="
echo "Waiting for clients to connect..."
echo ""

BEAM_CHAT_MODE=server elixir \
  --name server@127.0.0.1 \
  --cookie beam_chat \
  -S mix run --no-halt
