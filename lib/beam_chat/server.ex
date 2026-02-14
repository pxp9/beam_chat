defmodule BeamChat.Server do
  @moduledoc """
  The central chat server GenServer.

  This process acts as a message relay:
  - Clients join by registering their PID.
  - When a client sends a message, the server broadcasts it to all connected clients.
  - The server keeps a history of messages so new clients can see past conversation.

  ## Your Task

  Implement the server callbacks below. The Client API functions are already
  done for you — they show you exactly what messages the GenServer will receive.

  ## State Structure

  The server state should be a map with two keys:

      %{
        clients: MapSet.new(),   # A MapSet of {pid, monitor_ref, username} tuples
        history: []              # A list of message maps
      }

  Each message map looks like:

      %{user: "Alice", text: "Hello!", timestamp: ~U[2024-01-01 12:00:00Z]}

  ## Hints

  - Use `Process.monitor/1` when a client joins so you get a `:DOWN` message if they crash.
  - Use `Process.demonitor/2` with `[:flush]` when a client leaves gracefully.
  - Use `send/2` to push messages to client PIDs.
  - The `{:join, username}` call receives `{pid, _tag}` as the `from` argument —
    that's the PID of the process that called `GenServer.call`.
  - Return `{:reply, value, new_state}` from `handle_call`.
  - Return `{:noreply, new_state}` from `handle_cast` and `handle_info`.
  """

  use GenServer

  # ---------------------------------------------------------------------------
  # Client API — these functions run in the CALLER's process
  # These are DONE. Don't modify them. Read them to understand what messages
  # your callbacks will receive.
  # ---------------------------------------------------------------------------

  @doc """
  Starts the Chat Server and registers it globally so any node in the cluster
  can find it by name.
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, {:global, __MODULE__})
    GenServer.start_link(__MODULE__, :ok, name: name)
  end

  @doc """
  Join the chat room. The calling process (or the given `pid`) will receive
  messages of the form `{:new_message, message}`.

  Returns the current message history so the client can display past messages.
  """
  def join(server \\ {:global, __MODULE__}, username) do
    GenServer.call(server, {:join, username})
  end

  @doc """
  Leave the chat room gracefully.
  """
  def leave(server \\ {:global, __MODULE__}) do
    GenServer.cast(server, {:leave, self()})
  end

  @doc """
  Send a message to the chat room.
  This is a cast (fire-and-forget) because we don't need a response.
  """
  def send_message(server \\ {:global, __MODULE__}, text) do
    GenServer.cast(server, {:send_message, self(), text})
  end

  @doc """
  Get the full message history. This is a call (synchronous) because we need
  the data back.
  """
  def get_history(server \\ {:global, __MODULE__}) do
    GenServer.call(server, :get_history)
  end

  # ---------------------------------------------------------------------------
  # Server Callbacks — YOUR TASK: implement these functions
  # ---------------------------------------------------------------------------

  # TODO: Initialize the server state.
  #
  # The state should be a map with:
  #   - :clients -> an empty MapSet (will hold {pid, monitor_ref, username} tuples)
  #   - :history -> an empty list (will hold message maps)
  #
  # Return: {:ok, state}
  @impl true
  def init(:ok) do
    raise "TODO: implement init/1"
  end

  # TODO: Handle a client joining the chat.
  #
  # 1. Check if the PID has already joined (use a helper function).
  #    - If yes, reply with {:error, :already_joined} and don't change state.
  # 2. If new:
  #    a. Monitor the client process with Process.monitor(pid)
  #    b. Add {pid, monitor_ref, username} to the clients MapSet
  #    c. Create a system message: "#{username} has joined the chat"
  #    d. Append the system message to history
  #    e. Broadcast {:new_message, system_msg} to ALL clients (including the new one)
  #    f. Reply with {:ok, old_history} (the history BEFORE the join message)
  #
  # Remember: `from` is {pid, tag} — you need the pid.
  # Return: {:reply, response, new_state}
  @impl true
  def handle_call({:join, _username}, _from, state) do
    raise "TODO: implement handle_call {:join, username}"
    {:reply, {:ok, []}, state}
  end

  # TODO: Return the current message history.
  #
  # This one is simple — just reply with state.history.
  # Return: {:reply, history, state}
  @impl true
  def handle_call(:get_history, _from, state) do
    raise "TODO: implement handle_call :get_history"
    {:reply, [], state}
  end

  # TODO: Handle a client sending a message.
  #
  # 1. Find the client tuple by PID in the clients MapSet.
  #    - If not found, ignore (return {:noreply, state}).
  # 2. If found:
  #    a. Build a message map with the client's username and the text.
  #    b. Append it to history.
  #    c. Broadcast {:new_message, message} to ALL clients.
  #
  # Return: {:noreply, new_state}
  @impl true
  def handle_cast({:send_message, _from_pid, _text}, state) do
    raise "TODO: implement handle_cast {:send_message, from_pid, text}"
    {:noreply, state}
  end

  # TODO: Handle a client leaving gracefully.
  #
  # 1. Find the client tuple by PID.
  #    - If not found, ignore.
  # 2. If found:
  #    a. Call Process.demonitor(ref, [:flush]) to stop monitoring.
  #    b. Remove the client from the MapSet.
  #    c. Create a system message: "#{username} has left the chat"
  #    d. Append to history and broadcast to remaining clients.
  #
  # Return: {:noreply, new_state}
  @impl true
  def handle_cast({:leave, _pid}, state) do
    raise "TODO: implement handle_cast {:leave, pid}"
    {:noreply, state}
  end

  # TODO: Handle a monitored process going down (crash detection).
  #
  # When you call Process.monitor(pid), the BEAM will send this process a
  # {:DOWN, ref, :process, pid, reason} message if that pid dies.
  #
  # 1. Find the client by PID.
  #    - If not found, ignore.
  # 2. If found:
  #    a. Remove the client from the MapSet.
  #    b. Create a system message: "#{username} disconnected"
  #    c. Append to history and broadcast to remaining clients.
  #
  # Note: No need to demonitor — the monitor is automatically removed when
  # the process dies.
  #
  # Return: {:noreply, new_state}
  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state) do
    raise "TODO: implement handle_info :DOWN"
    {:noreply, state}
  end

  # ---------------------------------------------------------------------------
  # Private helpers — YOUR TASK: implement these too
  # ---------------------------------------------------------------------------

  # TODO: Send a message to all connected clients.
  #
  # Iterate over the clients MapSet and use `send(pid, message)` for each one.
  # Each client tuple is {pid, _ref, _username}.
  defp broadcast(_clients, _message) do
    raise "TODO: implement broadcast/2"
  end

  # TODO: Find a client tuple in the MapSet by PID.
  #
  # Use Enum.find/2 to search for a tuple where the first element matches the pid.
  # Returns the tuple {pid, ref, username} or nil.
  defp find_client(_clients, _pid) do
    raise "TODO: implement find_client/2"
  end

  # TODO: Check if a PID is already in the clients MapSet.
  #
  # Hint: just check if find_client returns non-nil.
  defp already_joined?(_clients, _pid) do
    raise "TODO: implement already_joined?/2"
  end

  # TODO: Build a message map.
  #
  # Return a map with three keys:
  #   - :user -> the username string
  #   - :text -> the message text string
  #   - :timestamp -> DateTime.utc_now()
  defp build_message(_user, _text) do
    raise "TODO: implement build_message/2"
  end
end
