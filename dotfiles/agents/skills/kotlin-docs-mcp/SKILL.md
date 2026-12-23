---
name: kotlin-docs-mcp
description: >
  Look up Kotlin and JDK documentation on kotlinlang.org via the Kotlin docs
  MCP server (search_kotlinlang / get_kotlinlang_page) instead of answering
  Kotlin language, stdlib, coroutine, or Gradle/Kotlin-version questions from
  memory. Use when a Kotlin API, idiom, deprecation, or version behaviour is
  in doubt, or when checking what changed in a Kotlin release.
license: Apache-2.0
---

# Kotlin documentation via MCP

The `kotlin` MCP server (https://mcp.kotlinlang.org/mcp, JetBrains) exposes:

- `search_kotlinlang` — search kotlinlang.org docs, API references, and guides.
- `get_kotlinlang_page` — fetch a full documentation page as Markdown by path.

The `kotlin` MCP server is disabled by default in this OpenCode config to save
context. Enable it for the project before relying on these tools; if it is
unavailable, say so and answer from the repo and pinned versions instead.

## Workflow

1. Search first with the exact term in doubt (API name, kind of error).
2. Fetch the best page with `get_kotlinlang_page` when the snippet is not
   enough to act on.
3. Answer or edit against the page. Name the page when it decides the change.
4. Verify locally anyway: repo builds and tests outrank docs. Our pinned
   Kotlin/Gradle versions live in `gradle/libs.versions.toml` and each API
   `build.gradle.kts`; docs describe the latest release, so check the
   version note on the page before applying anything version-specific.

## Guardrails

- Docs do not override repo rules: root detekt.yml floors, coverage gates,
  and per-API AGENTS.md still win. If docs and repo policy disagree, follow
  the repo and say so.
- Do not invent tool names: call only tools the server actually exposes
  (search the `kotlin` namespace if unsure).
- Prefer one search plus at most two page fetches per question. Stop when
  the answer is actionable.

Source: JetBrains Kotlin/kotlin-agent-skills (skills) and the kotlinlang docs
MCP server, probed 2026-12-11 (serverInfo kotlinlang-mcp-server 1.0.0).
