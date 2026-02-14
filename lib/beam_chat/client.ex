defmodule BeamChat.Client do
  @moduledoc """
  A GenServer that represents a chat client.

  This process:
  - Connects to the `BeamChat.Server` (which may live on another node).
  - Receives broadcasted messages via `handle_info/2`.
  - Keeps a local copy of the message history for the TUI to display.
  - Delegates user input to the server via casts.

  ## Teaching Points

  - **`handle_info`:** The server sends us raw Erlang messages (not calls/casts).
    We handle them here. This teaches the student that GenServers can receive
    messages from *any* process, not just via the GenServer API.
  - **Separation of concerns:** The Client GenServer handles state; the TUI
    handles display. They are separate processes that communicate.
  """

  use GenServer

  # ---------------------------------------------------------------------------
  # Client API
  # ---------------------------------------------------------------------------

  @doc """
  Start the client GenServer. Pass the username and an optional callback
  function that will be called whenever the message list changes.

  The `on_update` callback receives the full list of messages.
  """
  def start_link(opts) do
    username = Keyword.fetch!(opts, :username)
    on_update = Keyword.get(opts, :on_update, fn _messages -> :ok end)
    GenServer.start_link(__MODULE__, {username, on_update}, name: __MODULE__)
  end

  @doc """
  Send a chat message to the server.
  """
  def send_message(text) do
    GenServer.cast(__MODULE__, {:send, text})
  end

  @doc """
  Get the current list of messages from the client's local state.
  """
  def get_messages do
    GenServer.call(__MODULE__, :get_messages)
  end

  @doc """
  Disconnect from the chat server.
  """
  def disconnect do
    GenServer.cast(__MODULE__, :disconnect)
  end

  # ---------------------------------------------------------------------------
  # Server Callbacks
  # ---------------------------------------------------------------------------

  @impl true
  def init({username, on_update}) do
    state = %{
      username: username,
      messages: [],
      on_update: on_update
    }

    # We use send/2 to send ourselves a message so that the connection
    # attempt happens AFTER init returns. This way, if the server is not
    # available yet, init doesn't fail and crash the client.
    send(self(), :connect)

    {:ok, state}
  end

  # Attempt to connect to the server. If the server isn't up yet, retry after
  # a delay. This teaches the student about resilient process design.
  @impl true
  def handle_info(:connect, state) do
    case BeamChat.Server.join(state.username) do
      {:ok, history} ->
        IO.puts("[Client] Connected as #{state.username}!")
        new_state = %{state | messages: history}
        state.on_update.(history)
        {:noreply, new_state}

      {:error, reason} ->
        IO.puts("[Client] Failed to join: #{inspect(reason)}")
        {:noreply, state}
    end
  rescue
    # If the server process is not found (e.g., node not connected yet),
    # we retry after 2 seconds.
    _error ->
      IO.puts("[Client] Server not available, retrying in 2 seconds...")
      Process.send_after(self(), :connect, 2_000)
      {:noreply, state}
  end

  # This is where the magic happens for the student:
  # The SERVER sends us a plain Erlang message, and we handle it here.
  @impl true
  def handle_info({:new_message, message}, state) do
    new_messages = state.messages ++ [message]
    new_state = %{state | messages: new_messages}

    # Notify the TUI to refresh
    state.on_update.(new_messages)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(_unknown, state) do
    # Ignore unknown messages. Good practice to teach beginners.
    {:noreply, state}
  end

  @impl true
  def handle_cast({:send, text}, state) do
    BeamChat.Server.send_message(text)
    {:noreply, state}
  end

  @impl true
  def handle_cast(:disconnect, state) do
    BeamChat.Server.leave()
    {:stop, :normal, state}
  end

  @impl true
  def handle_call(:get_messages, _from, state) do
    {:reply, state.messages, state}
  end
end
