---
name: fix-build
description: Check GitHub for build or CI failures, isolate the fix, verify, review, push, and monitor CI to green
---

# Fix failing build or CI

Use when the user asks to fix the build, fix CI, or check GitHub for
build issues. Scope defaults to the repo's current integration branch (webapp-workbench: `develop`; `main` is retired there).

## Workflow

1. **Find failures**
    - List recent runs with gh CLI. Ignore superseded runs on old commits.
    - Re-run failed jobs first. Transient infra errors (setup-java request
      timeouts, artifact resolution from repo.maven.apache.org or
      plugins.gradle.org) often clear on rerun with no code change.
      Observed flakes: Playwright apt 403 (packages.microsoft.com),
      Maven 429, Biome CLI/schema version mismatch with no biome.json
      change, scroll-budget long-task counts (8 vs budget 6, later 10),
      Gradle Kotlin POM fetch failures. Rerun the single job once;
      only change code when the same failure reproduces on rerun.
    - External infra failures are not code bugs: Adoptium
      `api.adoptium.net` 403 "API temporarily offline" breaks setup-java;
      Dependabot `dependency_not_found` on a missing snapshot dependency
      is a GitHub dependency-graph mismatch. Report these separately from
      `develop` CI status.
    - Read the failing logs. Name the root cause before touching code.
    - Capture full gate/push output to a file when diagnosing.
      Never tail-filter it (`Select-Object -Last`, `tail`): the
      failing check is in the discarded head (user correction,
      2026-12-16).
    - Biome: a global `biome` on PATH can lag the pinned
      `node_modules` version CI uses (2.6.9 vs 2.6.11 seen). Bare
      verify tasks run PATH Biome, so local and CI results
      diverge. Put the pinned binary first on PATH to match CI,
      and keep `biome.json` `$schema` at the pinned version.

2. **Isolate**
    - Work in the main checkout on the integration branch (`develop`
      for webapp-workbench). Do not create feature branches or use git
      worktrees unless the automation prompt explicitly asks for a PR.
    - Stage only fix files. Leave unrelated working-tree changes alone;
      if they touch the same files, confirm before editing.

3. **Fix and verify**
    - Fix the root cause. Do not stack timing hacks or weaken guards
      without being asked.
    - Run the repo canonical verification for affected areas
      (tests, type checks, lints, builds). Record exit codes.
    - If the push range includes other sessions' commits, run the
      full-range pre-push gate yourself before pushing. Scoping
      verification to only your own files lets shared-file commits
      fail in the hook unseen.

4. **Gate and review**
    - Skip the jev-gate skill: jev-mcp is disabled in the global config.
    - Dispatch review on the full uncommitted diff until APPROVE.
      Fix REQUEST-CHANGES findings, re-verify, and re-dispatch. The
      `review` agent denies `shell`, `execute`, and `edit` and has no step
      limit; it reads files directly. Do not give it scripts or test tools.

5. **Push and monitor**
    - Conventional commit. Push per repo convention. webapp-workbench:
      push `develop` from the main checkout (global policy); use a branch
      and PR into `develop` only when the automation prompt asks. Never
      merge to `main` (retired).
    - Watch the resulting CI run to completion. Report fixed or still
      failing with run links.
    - CodeQL gate racing the rescan after a merge (gate count 1,
      live count 0 right after) is a timing artifact: rerun the
      gate job server-side. Do not push again to fix it.
    - Do not create extra schedules or checks; the regular cadence
      handles the next run.

## Guardrails

- No commit or push unless the user asked or the automation prompt
  authorizes it.
- Homelab deploys are not gated on pushing. Prod here is the
  homelab; GitHub is the line not to break. A homelab deploy may
  go out before review or push; review must still APPROVE before
  any push.
- If pre-push hooks fail, stash-compare the clean tree against dirty files
  to attribute the failure before fixing. Never use --no-verify without an
  explicit user override.
- After two REQUEST-CHANGES review rounds on the same files, stop and ask
  the user instead of dispatching again.
- Before running heavy gates or pushing, check for a concurrent
  automation session in the same checkout. Its Gradle clients corrupt
  test-result files, and its stash/reset can wipe uncommitted work.
  Pause it (or ask the user) instead of fighting it.
- Run heavy gates one at a time. Concurrent verify/pre-push/deploy
  starve each other and invent phantom failures. Deploys are
  sequential too: parallel deploys in one checkout corrupt build
  caches (schema-explorer Kotlin cache) and surface bare-built
  `dist/` folders. Rebuild dists through the repo build, then
  deploy one app at a time. A wrapper-killed
  push can leave orphaned hook/Gradle workers — check processes and
  the remote tip before retrying; kill only your own orphans.
- Never deploy from a branch behind the integration line. App-scoped
  deploys rebuild from the current tree; a stale branch can
  republish old apps and crash-loop prod on migration mismatch.
  Check ancestry vs the integration branch and prod Flyway version.
- No guessing prod URLs, Done options, or auth state.
- Report clearly when no build issues exist. Include the green run id.
