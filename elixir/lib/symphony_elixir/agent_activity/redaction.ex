defmodule SymphonyElixir.AgentActivity.Redaction do
  @moduledoc """
  Redacts PHI-like patterns from agent activity summaries (workpad scan parity).
  """

  @health_card ~r/\b\d{3}[-\s]?\d{3}[-\s]?\d{3}\b/

  @spec redact_summary(String.t()) :: {String.t(), boolean()}
  def redact_summary(summary) when is_binary(summary) do
    if Regex.match?(@health_card, summary) do
      {"[redacted]", true}
    else
      {summary, false}
    end
  end
end
