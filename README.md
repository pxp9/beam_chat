# BeamChat

A distributed chat system built to teach GenServers, OTP, and distributed Elixir.

## Architecture

```
  Terminal 1 (Server Node)         Terminal 2 (Client Node)         Terminal 3 (Client Node)
  ┌─────────────────────┐         ┌─────────────────────┐         ┌─────────────────────┐
  │                     │         │  BeamChat.TUI       │         │  BeamChat.TUI       │
  │  BeamChat.Server    │◄────────│  BeamChat.Client    │         │  BeamChat.Client    │
  │  (GenServer)        │────────►│  (GenServer)        │         │  (GenServer)        │
  │                     │         │                     │         │                     │
  │  - tracks clients   │◄────────┤                     │         │                     │
  │  - broadcasts msgs  │────────►│                     │         │                     │
  │  - keeps history    │         └─────────────────────┘         └─────────────────────┘
  │                     │                                                    ▲ │
  │                     │◄───────────────────────────────────────────────────┘ │
  │                     │─────────────────────────────────────────────────────►│
  └─────────────────────┘
```

## Quick Start

Open **3 terminal windows** and `cd` into the `beam_chat` directory.

### Terminal 1 -- Start the Server

```bash
./start_server.sh
```

Or manually:
```bash
BEAM_CHAT_MODE=server elixir --name server@127.0.0.1 --cookie beam_chat -S mix run --no-halt
```

### Terminal 2 -- Start Client "Alice"

```bash
./start_client.sh Alice
```

### Terminal 3 -- Start Client "Bob"

```bash
./start_client.sh Bob
```

Now type a message in Alice's terminal and press Enter -- it will appear in both terminals instantly.

### Commands

- Type any text and press **Enter** to send a message
- `/help` -- Show available commands
- `/quit` -- Leave the chat

## What You'll Learn

### 1. GenServer Basics (`lib/beam_chat/server.ex`)
- **State management:** The server holds a map with `:clients` and `:history`
- **`handle_call`:** Synchronous -- used for `join/1` (returns history) and `get_history/0`
- **`handle_cast`:** Asynchronous -- used for `send_message/1` and `leave/0` (fire-and-forget)
- **`handle_info`:** Handles `:DOWN` messages from monitored processes (crash detection)

### 2. Process Communication (`lib/beam_chat/client.ex`)
- **`send/2`:** The server uses raw message passing to push updates to clients
- **`Process.monitor/1`:** The server monitors clients so it knows when they crash
- **Retry logic:** The client retries connecting if the server isn't ready yet

### 3. Distributed Elixir
- **`Node.connect/1`:** How two BEAM nodes find each other
- **`{:global, name}`:** Global process registration across nodes
- **Cookies:** Shared secret for node authentication

### 4. Supervision (`lib/beam_chat/application.ex`)
- The `Application` module starts the server under a supervisor
- If the server crashes, the supervisor restarts it automatically

## Running Tests

```bash
mix test
```

The tests cover:
- Joining and duplicate join prevention
- Message broadcasting to multiple clients
- Graceful leave notifications
- Crash detection via process monitors

## File Guide

| File | What it teaches |
|------|----------------|
| `lib/beam_chat/server.ex` | Core GenServer: state, call, cast, info, monitors |
| `lib/beam_chat/client.ex` | GenServer as a client: connecting, receiving pushes |
| `lib/beam_chat/tui.ex` | I/O, ANSI codes, separating UI from logic |
| `lib/beam_chat/application.ex` | OTP Application, supervision trees |
| `lib/beam_chat.ex` | Entry point, distributed node connection |
| `test/beam_chat_test.exs` | Testing GenServers with spawn + assert_receive |

## Exercises for the Student

1. **Add `/users` command** -- Query the server for the list of connected usernames
2. **Add private messages** -- Implement `/msg Bob Hey there!` to send only to Bob
3. **Add a message limit** -- Only keep the last 100 messages in history
4. **Add timestamps display** -- Show relative time ("2 min ago") instead of absolute
5. **Handle server crash** -- What happens to clients when the server dies? Add reconnect logic
