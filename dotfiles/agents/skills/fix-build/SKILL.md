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
   - Read the failing logs. Name the root cause before touching code.

2. **Isolate**
   - Work in the main checkout on a branch there. Do not create or use
     git worktrees.
   - Stage only fix files. Leave unrelated working-tree changes alone;
     if they touch the same files, confirm before editing.

3. **Fix and verify**
   - Fix the root cause. Do not stack timing hacks or weaken guards
     without being asked.
   - Run the repo canonical verification for affected areas
     (tests, type checks, lints, builds). Record exit codes.

4. **Gate and review**
   - Run the jev-gate skill where tools exist. Skip it only with no
     jev key or a docs-only diff, and say so.
   - Dispatch review on the full uncommitted diff until APPROVE.
     Fix REQUEST-CHANGES findings, re-verify, and re-dispatch.

5. **Push and monitor**
   - Conventional commit. Push per repo convention. webapp-workbench:
     branch in the main checkout, PR into `develop` — never merge to
     `main` (retired), and never push straight to `develop` unless the
     automation prompt says so.
   - Watch the resulting CI run to completion. Report fixed or still
     failing with run links.
   - Do not create extra schedules or checks; the regular cadence
     handles the next run.

## Guardrails

- No commit or push unless the user asked or the automation prompt
  authorizes it.
- If pre-push hooks fail, stash-compare the clean tree against dirty files
  to attribute the failure before fixing. Never use --no-verify without an
  explicit user override.
- After two REQUEST-CHANGES review rounds on the same files, stop and ask
  the user instead of dispatching again.
- No guessing prod URLs, Done options, or auth state.
- Report clearly when no build issues exist. Include the green run id.
