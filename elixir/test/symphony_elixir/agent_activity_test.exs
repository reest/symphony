defmodule SymphonyElixir.AgentActivityTest do
  use SymphonyElixir.TestSupport

  alias SymphonyElixir.AgentActivity.{Recorder, Redaction}

  test "redacts health-card-like summaries" do
    {summary, redacted} = Redaction.redact_summary("ran query 123-456-789")
    assert redacted
    assert summary == "[redacted]"
  end

  test "records and lists events per ticket" do
    ticket = "LTA-959"
    assert :ok = Recorder.record(ticket, :factory_cli, "factory workspace sync")
    events = Recorder.events(ticket)
    assert length(events) == 1
    assert hd(events).kind == :factory_cli
    assert hd(events).summary == "factory workspace sync"
  end
end
