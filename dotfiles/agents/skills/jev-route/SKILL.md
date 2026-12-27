---
name: jev-route
description: Pick a task handler with one fast Jev decision call
---

# Jev route

> Status: `jev-mcp` is disabled in the global config. Skip this skill unless the server is re-enabled (`mcp.servers.jev-mcp.disabled: false`); route by rule instead.

Use this skill when the next handler is ambiguous. Use `jev_decide`: Jev
settles one bounded choice among 2-6 candidates and returns escape hatches
when a preference or fact is missing. It cannot invent a handler or write a
plan.

## Setup

Confirm the `jev_decide` tool is in your tool list. If it is unavailable,
route by rule: locate-only work goes to `explore`, design goes to `plan`,
implementation goes to `build`, a behavior check goes to `review`, and
destructive or ambiguous work escalates to the user. Say that Jev was
skipped.

## Build the call

- `decision`: the choice in one sentence.
- `evidence`: only the facts that separate the candidates. State the
  request, constraints, and destructive effects. Redact secrets and report
  the redaction.
- `priorities`: what the user accepts and what matters most.
- `candidates`: 2-6 `{id, description}` entries. Include `answer-directly`
  when a conversational answer is valid and `human` when escalation is
  valid.
- `requirements`: one requirement per check, such as "The request needs a
  person because it is destructive, ambiguous, or outside the agent's
  authority."
- `escalate_on_contradiction: true`: a contradicted requirement withdraws
  the recommendation instead of warning.

Leave escape hatches on. Jev may decline with `ask_user`, `investigate`,
or `none`; the result marks this with `escaped: true`.

## Map every answer

Apply these rules in order:

1. `escaped` is true, or `selected` is `ask_user`: escalate to the user.
2. `status` is `escalate`: escalate to the user.
3. The selected candidate is `human`: escalate to the user.
4. The selected candidate is `answer-directly`: answer directly.
5. Otherwise: dispatch the selected handler. If `decision` is `review` in
   the result, dispatch with a note naming what it must verify.

Log the returned model snapshot, the selected candidate, its probability,
the `escaped` flag, and any contradicted requirements.
