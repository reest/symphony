defmodule SymphonyElixir.AgentActivity.Recorder do
  @moduledoc """
  Append-only, ticket-bound agent activity events for the dashboard SSE feed.
  """

  use GenServer

  alias SymphonyElixir.AgentActivity.Redaction

  @pubsub SymphonyElixir.PubSub
  @topic_prefix "agent_activity:"
  @max_events_per_ticket 500
  @heartbeat_ms 30_000

  @type event_kind :: :tool | :shell | :factory_cli | :turn_start | :turn_end

  @type event :: %{
          ts: String.t(),
          kind: event_kind(),
          summary: String.t(),
          session_id: String.t() | nil,
          redacted: boolean()
        }

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, %{}, Keyword.put_new(opts, :name, __MODULE__))
  end

  @spec record(String.t(), event_kind(), String.t(), keyword()) :: :ok
  def record(ticket_key, kind, summary, opts \\ []) when is_binary(ticket_key) do
    GenServer.cast(__MODULE__, {:record, ticket_key, kind, summary, opts})
  end

  @spec events(String.t()) :: [event()]
  def events(ticket_key) when is_binary(ticket_key) do
    GenServer.call(__MODULE__, {:events, ticket_key})
  end

  @spec topic(String.t()) :: String.t()
  def topic(ticket_key), do: @topic_prefix <> ticket_key

  @impl true
  def init(state) do
    {:ok, state}
  end

  @impl true
  def handle_cast({:record, ticket_key, kind, summary, opts}, state) do
    {safe_summary, redacted} = Redaction.redact_summary(summary)
    session_id = Keyword.get(opts, :session_id)

    event = %{
      ts: DateTime.utc_now() |> DateTime.truncate(:millisecond) |> DateTime.to_iso8601(),
      kind: kind,
      summary: safe_summary,
      session_id: session_id,
      redacted: redacted
    }

    ticket_events = Map.get(state, ticket_key, [])
    ticket_events = Enum.take([event | ticket_events], @max_events_per_ticket)
    state = Map.put(state, ticket_key, ticket_events)

    Phoenix.PubSub.broadcast(@pubsub, topic(ticket_key), {:agent_activity, event})
    {:noreply, state}
  end

  @impl true
  def handle_call({:events, ticket_key}, _from, state) do
    {:reply, Enum.reverse(Map.get(state, ticket_key, [])), state}
  end

  @spec heartbeat_interval_ms() :: non_neg_integer()
  def heartbeat_interval_ms, do: @heartbeat_ms
end
