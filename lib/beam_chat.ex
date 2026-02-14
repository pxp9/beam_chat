defmodule BeamChat do
  @moduledoc """
  BeamChat - A distributed chat system for learning GenServers.

  ## Quick Start

  ### Terminal 1 — Start the Server
      BEAM_CHAT_MODE=server elixir --name server@127.0.0.1 --cookie beam_chat -S mix run --no-halt

  ### Terminal 2 — Start Client "Alice"
      elixir --name alice@127.0.0.1 --cookie beam_chat -S mix run -e 'BeamChat.connect("server@127.0.0.1", "Alice")'

  ### Terminal 3 — Start Client "Bob"
      elixir --name bob@127.0.0.1 --cookie beam_chat -S mix run -e 'BeamChat.connect("server@127.0.0.1", "Bob")'

  Now type in Terminal 2 or 3 and watch messages appear in both!
  """

  @doc """
  Connect to the chat server on the given node and launch the TUI.

  ## Example

      BeamChat.connect("server@127.0.0.1", "Alice")

  """
  def connect(server_node, username) when is_binary(server_node) and is_binary(username) do
    server_atom = String.to_atom(server_node)

    IO.puts("Connecting to server at #{server_node}...")

    # Connect to the server's node
    case Node.connect(server_atom) do
      true ->
        IO.puts("Connected to #{server_node}!")
        # Small delay to let the global name registration propagate
        Process.sleep(500)
        # Launch the TUI
        BeamChat.TUI.start(username)

      false ->
        IO.puts("ERROR: Could not connect to #{server_node}")
        IO.puts("Make sure the server is running and using the same cookie.")
        System.halt(1)

      :ignored ->
        IO.puts("ERROR: Node is not alive. Make sure you started with --name")
        System.halt(1)
    end
  end
end
