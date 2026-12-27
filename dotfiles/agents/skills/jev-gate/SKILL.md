---
name: jev-gate
description: Run the Jev completion gate on a finished diff before dispatching independent review
---

# Jev diff gate

> Status: `jev-mcp` is disabled in the global config. Skip this gate unless the server is re-enabled (`mcp.servers.jev-mcp.disabled: false`); proceed directly to independent review.

Use this skill after verification passes and before dispatching the `review`
subagent. Use the `jev_gate` tool: patch review plus completion claims
verified against evidence you supply, in one call. Jev returns typed
judgments, never prose. You own context collection and policy.

## Setup

Confirm the `jev_gate` tool is in your tool list. If it is unavailable, skip
Jev and proceed to independent review. Say that Jev was skipped. Never block
on Jev.

The server pins `jev-1.16.0` through `JEV_MCP_MODEL`: the first LTSafe release
(guaranteed through December 16, 2028). Log the returned model snapshot from
each response. If the pin changes, recalibrate before trusting the verdicts.

## Build the evidence

Run deterministic prechecks first:

1. Include baseline-to-current changes and relevant untracked files.
2. Exclude `dist/`, `coverage/`, `node_modules/`, `build/`, and lockfiles.
3. Run the repository's canonical verification and record its exit code.
4. Scan for secrets. Redact them and report the redaction.
5. Record missing, redacted, or truncated evidence explicitly.

A failed verification, missing required evidence, or suspected secret is a
`needs-changes` result. Do not ask Jev to excuse it.

Build the call:

- `request`: the task requirements in a few sentences.
- `diff`: the full diff, or `files`: up to 16 `{path, diff}` entries for a
  multi-file change. Send exactly one of the two.
- `claims`: completion claims to verify, such as "the full test suite
  passes". Write claims about evidence you actually hold.
- `evidence`: `{id, text}` entries. Put the verification output and any
  excerpt a claim needs here. Claim checks use `evidence` only.
- `tests`: the verification command and its result, as text.

Keep the combined request, tests, and diffs under 200,000 characters.
Truncation demotes the result to `review`; it can never return `auto`.

## Map the verdict in code

Read `action`, `reason_codes`, the review `composite`, and each claim
verdict before you map:

| Condition                                          | Verdict         |
| -------------------------------------------------- | --------------- |
| `action` is `auto`                                 | `approve`       |
| `action` is `escalate`, or a claim is contradicted | `needs-changes` |
| `action` is `review`, or any claim is unsupported  | `abstain`       |

- `approve`: dispatch the `review` subagent.
- `needs-changes`: fix, re-verify, and ask again.
- `abstain`: ask the user. Do not guess.

An `approve` only permits independent review. It never permits a commit.

Log the model snapshot, `action`, `reason_codes`, the composite, each
claim verdict, and the final gate verdict.
