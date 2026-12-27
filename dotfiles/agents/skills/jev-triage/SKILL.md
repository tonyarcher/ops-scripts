---
name: jev-triage
description: Rank changed files for review with Jev classification and reranking
---

# Jev review triage

> Status: `jev-mcp` is disabled in the global config. Skip this skill unless the server is re-enabled (`mcp.servers.jev-mcp.disabled: false`); read the full diff directly.

Use this skill before the deep review read. It sets review order and depth. It
does not replace reading the full diff and the surrounding code. Use
`jev_classify` to assign each changed file a review depth, and `jev_rerank`
when the ordering itself matters.

## Setup

Confirm the `jev_classify` tool is in your tool list. If it is unavailable,
review by reading. Say that Jev was skipped. This skill requires
`@jkudish/jev-mcp` 0.15.0 or later.

## Build the items

1. Enumerate changed files, including relevant untracked source and docs.
2. Exclude `dist/`, `coverage/`, `node_modules/`, `build/`, and lockfiles.
3. Scan for secrets before sending file contents. Pass redacted text only.
4. Read each file yourself. Keep each item focused on one file.
5. Keep batches at 64 items or fewer. Split larger waves into more calls.

`jev_classify` truncates item text at 2,000 characters. A truncated file
was not fully judged. Read it manually. An `invalid_response` result means
the file was not judged. Read it manually.

## Classify the review depth

Use `jev_classify` with one item per file and this catalog:

- `full-read`: authentication, secrets, schema migration, destructive data
  operations, production configuration, concurrency, protocol changes, or
  subtle invariants.
- `standard`: application logic, API behavior, error handling, or several
  call sites with moderate control flow.
- `quick-pass`: docs, tests, comments, or isolated local behavior with
  direct evidence.
- `manual_review`: the escape hatch. Use it when the item text does not
  settle the depth.

Auto-acceptance needs probability at or above 0.85 and margin at or above
0.5. A `review` decision is not settled. Treat it as `full-read`.

## Order the review

Read every item's result before you choose a path:

- `full-read`, `manual_review`, `review` decision, or invalid result: full
  read.
- `standard`: read the file, then the surrounding code it touches.
- `quick-pass` with an `auto` decision: quick pass, then read the
  surrounding code for any flagged behavior.

When order matters, run `jev_rerank` with the requirements as the query
and the file texts as candidates. Read in ranked order, worst risk first.
Low risk is not permission to skip a changed file.

Log the returned model snapshot, each file's class, decision, and confidence,
and the resulting review order.
