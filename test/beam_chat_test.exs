defmodule BeamChatTest do
  use ExUnit.Case

  setup do
    # Start a local server for testing (not globally registered)
    {:ok, server} = BeamChat.Server.start_link(name: :test_server)

    on_exit(fn ->
      if Process.alive?(server), do: GenServer.stop(server)
    end)

    %{server: server}
  end

  describe "BeamChat.Server" do
    test "a user can join and gets empty history", %{server: server} do
      assert {:ok, []} = BeamChat.Server.join(server, "Alice")
    end

    test "a user cannot join twice", %{server: server} do
      {:ok, _history} = BeamChat.Server.join(server, "Alice")
      assert {:error, :already_joined} = BeamChat.Server.join(server, "Alice")
    end

    test "joining produces a system message in history", %{server: server} do
      {:ok, _} = BeamChat.Server.join(server, "Alice")
      history = BeamChat.Server.get_history(server)

      assert length(history) == 1
      assert hd(history).user == "system"
      assert hd(history).text =~ "Alice has joined"
    end

    test "sending a message broadcasts to all clients", %{server: server} do
      # Join as "Alice" from this test process
      {:ok, _} = BeamChat.Server.join(server, "Alice")

      # Spawn a second "user" that joins and collects non-system messages
      test_pid = self()

      bob_pid =
        spawn(fn ->
          {:ok, _} = BeamChat.Server.join(server, "Bob")

          # Signal that Bob has joined
          send(test_pid, :bob_ready)

          # Loop to find the first non-system message
          receive_loop = fn receive_loop ->
            receive do
              {:new_message, %{user: "system"}} ->
                # Ignore system messages, keep waiting
                receive_loop.(receive_loop)

              {:new_message, msg} ->
                send(test_pid, {:bob_got, msg})
            after
              2_000 -> send(test_pid, :bob_timeout)
            end
          end

          receive_loop.(receive_loop)
        end)

      # Wait for Bob to be ready
      assert_receive :bob_ready, 1_000

      # Drain system messages from Alice's mailbox
      assert_receive {:new_message, %{user: "system", text: "Bob has joined" <> _}}, 1_000

      # Now send a message as Alice
      BeamChat.Server.send_message(server, "Hello Bob!")

      # Alice should receive her own message (broadcast to all)
      assert_receive {:new_message, %{user: "Alice", text: "Hello Bob!"}}, 1_000

      # Bob should also receive Alice's message
      assert_receive {:bob_got, %{user: "Alice", text: "Hello Bob!"}}, 2_000

      # Clean up
      Process.exit(bob_pid, :normal)
    end

    test "leaving removes the user and notifies others", %{server: server} do
      {:ok, _} = BeamChat.Server.join(server, "Alice")

      bob_pid =
        spawn(fn ->
          {:ok, _} = BeamChat.Server.join(server, "Bob")

          # Keep the process alive to receive messages
          receive do
            _ -> :ok
          after
            5_000 -> :ok
          end
        end)

      # Wait for Bob's join notification
      assert_receive {:new_message, %{user: "system", text: "Bob has joined" <> _}}, 1_000

      # Bob leaves — we need to send the cast from Bob's perspective
      # Since leave uses self(), we simulate it by sending a cast directly
      GenServer.cast(server, {:leave, bob_pid})

      # Alice should be notified
      assert_receive {:new_message, %{user: "system", text: "Bob has left" <> _}}, 1_000
    end

    test "crashed client is detected via monitor", %{server: server} do
      {:ok, _} = BeamChat.Server.join(server, "Alice")

      bob_pid =
        spawn(fn ->
          {:ok, _} = BeamChat.Server.join(server, "Bob")

          receive do
            :stop -> :ok
          end
        end)

      # Wait for Bob's join
      assert_receive {:new_message, %{user: "system", text: "Bob has joined" <> _}}, 1_000

      # Kill Bob's process (simulating a crash)
      Process.exit(bob_pid, :kill)

      # Alice should get a "disconnected" notification
      assert_receive {:new_message, %{user: "system", text: "Bob disconnected"}}, 1_000
    end
  end
end
