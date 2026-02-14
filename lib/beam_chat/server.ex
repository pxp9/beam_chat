defmodule BeamChat.Server do
  @moduledoc """
  The central chat server GenServer.

  This process acts as a message relay:
  - Clients join by registering their PID.
  - When a client sends a message, the server broadcasts it to all connected clients.
  - The server keeps a history of messages so new clients can see past conversation.

  ## Teaching Points

  - **State:** The server's state is a map with `:clients` (MapSet of PIDs) and `:history` (list of messages).
  - **`handle_call`:** Used for synchronous operations like fetching history.
  - **`handle_cast`:** Used for fire-and-forget operations like posting a message.
  - **`handle_info`:** Used to detect when a client process crashes (via `Process.monitor/1`).
  """

  use GenServer

  # ---------------------------------------------------------------------------
  # Client API — these functions run in the CALLER's process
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
  # Server Callbacks — these functions run inside the GenServer process
  # ---------------------------------------------------------------------------

  @impl true
  def init(:ok) do
    state = %{
      # MapSet of {pid, monitor_ref, username}
      clients: MapSet.new(),
      # List of %{user: String.t(), text: String.t(), timestamp: DateTime.t()}
      history: []
    }

    IO.puts("[Server] Chat server started!")
    {:ok, state}
  end

  @impl true
  def handle_call({:join, username}, {pid, _tag}, state) do
    if already_joined?(state.clients, pid) do
      {:reply, {:error, :already_joined}, state}
    else
      # Monitor the client so we know if it crashes
      ref = Process.monitor(pid)
      client = {pid, ref, username}
      new_clients = MapSet.put(state.clients, client)

      # Notify everyone that a new user joined
      system_msg = build_message("system", "#{username} has joined the chat")
      new_history = state.history ++ [system_msg]
      broadcast(new_clients, {:new_message, system_msg})

      IO.puts("[Server] #{username} joined (#{inspect(pid)})")

      {:reply, {:ok, state.history}, %{state | clients: new_clients, history: new_history}}
    end
  end

  @impl true
  def handle_call(:get_history, _from, state) do
    {:reply, state.history, state}
  end

  @impl true
  def handle_cast({:send_message, from_pid, text}, state) do
    case find_client(state.clients, from_pid) do
      nil ->
        {:noreply, state}

      {_pid, _ref, username} ->
        message = build_message(username, text)
        new_history = state.history ++ [message]
        broadcast(state.clients, {:new_message, message})
        {:noreply, %{state | history: new_history}}
    end
  end

  @impl true
  def handle_cast({:leave, pid}, state) do
    case find_client(state.clients, pid) do
      nil ->
        {:noreply, state}

      {_pid, ref, username} = client ->
        Process.demonitor(ref, [:flush])
        new_clients = MapSet.delete(state.clients, client)

        system_msg = build_message("system", "#{username} has left the chat")
        new_history = state.history ++ [system_msg]
        broadcast(new_clients, {:new_message, system_msg})

        IO.puts("[Server] #{username} left")

        {:noreply, %{state | clients: new_clients, history: new_history}}
    end
  end

  # When a monitored client process goes down, remove it from the client list.
  # This is how we handle crashes — the :DOWN message arrives automatically
  # because we called Process.monitor/1 when the client joined.
  @impl true
  def handle_info({:DOWN, ref, :process, pid, _reason}, state) do
    case find_client(state.clients, pid) do
      nil ->
        {:noreply, state}

      {_pid, ^ref, username} = client ->
        new_clients = MapSet.delete(state.clients, client)

        system_msg = build_message("system", "#{username} disconnected")
        new_history = state.history ++ [system_msg]
        broadcast(new_clients, {:new_message, system_msg})

        IO.puts("[Server] #{username} disconnected (process down)")

        {:noreply, %{state | clients: new_clients, history: new_history}}
    end
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  defp broadcast(clients, message) do
    Enum.each(clients, fn {pid, _ref, _username} ->
      send(pid, message)
    end)
  end

  defp find_client(clients, pid) do
    Enum.find(clients, fn {client_pid, _ref, _username} -> client_pid == pid end)
  end

  defp already_joined?(clients, pid) do
    find_client(clients, pid) != nil
  end

  defp build_message(user, text) do
    %{
      user: user,
      text: text,
      timestamp: DateTime.utc_now()
    }
  end
end
