defmodule BeamChat.TUI do
  @moduledoc """
  A simple Terminal User Interface for the chat.

  This module uses ANSI escape codes to create a split-screen layout:
  - The top area shows the message history.
  - The bottom line is the input prompt.

  ## Teaching Points

  - **Processes for I/O:** `IO.gets/1` is blocking, so we run the input loop
    in a separate Task. Meanwhile, the Client GenServer keeps receiving messages
    in the background and calls our `render/1` function.
  - **No external dependencies:** Everything is built with ANSI escape codes
    and standard Elixir I/O.
  """

  @separator_char "-"

  @doc """
  Launch the TUI. This is the main entry point for a client.

  It starts the `BeamChat.Client` GenServer with a callback that re-renders
  the screen whenever messages change, then enters a blocking input loop.
  """
  def start(username) do
    # Store the username for the prompt
    Process.put(:username, username)

    # The on_update callback is called by the Client GenServer whenever
    # new messages arrive. It triggers a screen re-render.
    on_update = fn messages ->
      render(messages, username)
    end

    # Start the client GenServer
    {:ok, _pid} = BeamChat.Client.start_link(username: username, on_update: on_update)

    # Show initial empty screen
    render([], username)

    # Enter the blocking input loop
    input_loop(username)
  end

  # ---------------------------------------------------------------------------
  # Rendering
  # ---------------------------------------------------------------------------

  defp render(messages, username) do
    # Get terminal dimensions (fallback to 80x24)
    {cols, rows} = get_terminal_size()

    # Reserve space: 1 line for separator, 1 line for input prompt
    history_rows = rows - 3

    # Build the screen from scratch
    output = IO.ANSI.clear() <> IO.ANSI.cursor(1, 1)

    # Header
    title = " BeamChat - #{username} "
    padding = max(0, cols - String.length(title))
    left_pad = div(padding, 2)
    right_pad = padding - left_pad

    header =
      IO.ANSI.cyan() <>
        IO.ANSI.bright() <>
        String.duplicate(@separator_char, left_pad) <>
        title <>
        String.duplicate(@separator_char, right_pad) <>
        IO.ANSI.reset()

    output = output <> header <> "\n"

    # Messages — show the last N messages that fit on screen
    visible_messages = Enum.take(messages, -history_rows)

    message_lines =
      Enum.map(visible_messages, fn msg ->
        format_message(msg)
      end)

    # Pad with empty lines if there aren't enough messages
    blank_lines = max(0, history_rows - length(message_lines))
    padded_lines = List.duplicate("", blank_lines) ++ message_lines

    output = output <> Enum.join(padded_lines, "\n") <> "\n"

    # Separator
    separator = IO.ANSI.cyan() <> String.duplicate(@separator_char, cols) <> IO.ANSI.reset()
    output = output <> separator <> "\n"

    # Prompt
    prompt = IO.ANSI.green() <> "#{username}> " <> IO.ANSI.reset()
    output = output <> prompt

    IO.write(output)
  end

  defp format_message(%{user: "system", text: text, timestamp: ts}) do
    time = format_time(ts)
    IO.ANSI.yellow() <> "[#{time}] * #{text}" <> IO.ANSI.reset()
  end

  defp format_message(%{user: user, text: text, timestamp: ts}) do
    time = format_time(ts)
    IO.ANSI.bright() <> "[#{time}] #{user}: " <> IO.ANSI.reset() <> text
  end

  defp format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  # ---------------------------------------------------------------------------
  # Input Loop
  # ---------------------------------------------------------------------------

  defp input_loop(username) do
    # IO.gets is blocking, so we run it directly here.
    # The GenServer handles incoming messages in the background and calls
    # our render callback.
    case IO.gets("") do
      :eof ->
        IO.puts("\nGoodbye!")
        BeamChat.Client.disconnect()

      {:error, _reason} ->
        IO.puts("\nInput error, exiting...")
        BeamChat.Client.disconnect()

      input when is_binary(input) ->
        text = String.trim(input)
        handle_input(text, username)
    end
  end

  defp handle_input("/quit", _username) do
    IO.puts("\nGoodbye!")
    BeamChat.Client.disconnect()
  end

  defp handle_input("/help", username) do
    IO.puts("""

    Available commands:
      /quit   - Leave the chat
      /users  - Show who's online (coming soon)
      /help   - Show this help message

    Just type and press Enter to send a message.
    """)

    input_loop(username)
  end

  defp handle_input("", username) do
    # Empty input, just re-render and continue
    messages = BeamChat.Client.get_messages()
    render(messages, username)
    input_loop(username)
  end

  defp handle_input(text, username) do
    BeamChat.Client.send_message(text)

    # Small delay to let the server broadcast back before re-rendering
    Process.sleep(50)
    messages = BeamChat.Client.get_messages()
    render(messages, username)

    input_loop(username)
  end

  # ---------------------------------------------------------------------------
  # Terminal helpers
  # ---------------------------------------------------------------------------

  defp get_terminal_size do
    case :io.columns() do
      {:ok, cols} ->
        rows =
          case :io.rows() do
            {:ok, r} -> r
            _ -> 24
          end

        {cols, rows}

      _ ->
        {80, 24}
    end
  end
end
