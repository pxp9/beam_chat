defmodule BeamChat.Application do
  @moduledoc """
  The OTP Application for BeamChat.

  ## Teaching Points

  - **Supervision:** The Application supervisor starts children automatically.
  - **Conditional startup:** We check an environment variable to decide whether
    this node should run the chat server. This demonstrates that the same
    codebase can behave differently based on configuration.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children =
      if server_mode?() do
        IO.puts("[App] Starting in SERVER mode")
        [{BeamChat.Server, []}]
      else
        IO.puts("[App] Starting in CLIENT mode")
        []
      end

    opts = [strategy: :one_for_one, name: BeamChat.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Check if this node should run the server.
  # We use the BEAM_CHAT_MODE environment variable.
  defp server_mode? do
    System.get_env("BEAM_CHAT_MODE") == "server"
  end
end
