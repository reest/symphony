defmodule SymphonyElixirWeb.AgentActivityController do
  @moduledoc """
  SSE stream of ticket-bound agent activity (TRD §5.1).
  """

  use Phoenix.Controller

  alias Phoenix.PubSub
  alias SymphonyElixir.AgentActivity.Recorder

  @pubsub SymphonyElixir.PubSub

  @spec activity(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def activity(conn, %{"ticket_key" => ticket_key}) when is_binary(ticket_key) do
    conn =
      conn
      |> put_resp_header("cache-control", "no-cache")
      |> put_resp_content_type("text/event-stream")
      |> send_chunked(200)

    send_sse(conn, "history", %{events: Recorder.events(ticket_key)})
    PubSub.subscribe(@pubsub, Recorder.topic(ticket_key))

    heartbeat_ref = Process.send_after(self(), :heartbeat, Recorder.heartbeat_interval_ms())
    stream_loop(conn, heartbeat_ref)
  end

  defp stream_loop(conn, heartbeat_ref) do
    receive do
      {:agent_activity, event} ->
        conn = send_sse(conn, "event", event)
        stream_loop(conn, heartbeat_ref)

      :heartbeat ->
        Process.cancel_timer(heartbeat_ref)
        conn = send_sse(conn, "heartbeat", %{})
        new_ref = Process.send_after(self(), :heartbeat, Recorder.heartbeat_interval_ms())
        stream_loop(conn, new_ref)

      _msg ->
        stream_loop(conn, heartbeat_ref)
    end
  end

  defp send_sse(conn, event, payload) do
    data = Jason.encode!(payload)
    chunk = "event: #{event}\ndata: #{data}\n\n"
    case chunk(conn, chunk) do
      {:ok, conn} -> conn
      {:error, :closed} -> conn
    end
  end
end
