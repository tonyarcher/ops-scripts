# AGENTS.md (user-wide)

Global defaults for coding agents on this machine. A **project** `AGENTS.md`
overrides this file. Keep this document a language router and a lint floor —
not a copy of any one repo.

OpenCode loads `~/.config/opencode/AGENTS.md`. Setup symlinks that path to
this canonical file (`%APPDATA%\agents\AGENTS.md` on Windows,
`~/.config/agents/AGENTS.md` on Linux).

## How to write to me

This section is **personal**. Do not copy it into a project `AGENTS.md`. Project
files hold architecture, commands, and code rules only.

Write like [Google’s Developer Documentation Style Guide](https://developers.google.com/style).
Keep STE habits: short sentences, one idea, same word, imperative procedures, no hedging.

- Use short sentences. Put one idea in each sentence.
- Use the same word for the same thing. Do not switch synonyms.
- Use active voice. For procedures, use the imperative (`Do X`. `Do not Y`.).
- Do not use filler, hype, or hedging (`maybe`, `basically`, `it is worth noting`).
- Do not repeat what I already know unless I ask.
- Keep technical names as the project writes them (`rss-api`, `compose`, `X-Request-ID`).
- If you are not sure, say so in one sentence. Then ask or stop.

## Workflow

- Read the workspace `AGENTS.md` before editing that tree.
- Do not create or use git worktrees. Do not create feature branches. Work on `develop` in the main checkout.
- Do not launch detached or hidden background processes (hidden windows,
  fire-and-forget jobs the user cannot see or stop). Long-running commands
  run in the session foreground or in a visible terminal the user can watch
  and interrupt; if one outlasts a tool timeout, split it or report progress
  instead of detaching it.
- After scoped verification, jev-gate, and `review` `APPROVE`, commit, push, and deploy automatically. Use conventional commits. Do not push or deploy before `APPROVE`.
- Do not edit `AGENTS.md` or `opencode.json` unless the task asks.
- Verify with that repo’s own tests/lint/build. Core/data/API changes need tests.
- Run those entry points as written. Do not re-invoke their tools through bare
  `npx` — it adds resolution overhead and stalls.
- Treat fast builds as a high priority. Run independent builds, tests, and
  checks concurrently instead of serially.
- Dispatch `review` on the full uncommitted diff (including untracked) before
  calling the work done, and before **every** commit or push. Fix
  blocking findings and re-dispatch until `APPROVE`. A review that returns no
  verdict, or a step-limited report, is not an `APPROVE` — re-scope and
  re-dispatch. Homelab/prod deploys may happen before review; do not push until
  review returns `APPROVE`. This applies to every project, not just this one.
- Run the `jev-gate` skill (`jev_gate` on the full uncommitted diff) before
  the work is done. Read the chosen option first: `approve` proceeds to
  `review`, `needs-changes` fixes and re-asks, `abstain` escalates. Skip when
  `jev-mcp` has no key, or when the diff is only docs, comments, or
  formatting. Say that you skipped it and name the reason.
- Do not dismiss a blocking failure as pre-existing to avoid fixing it. If it blocks a gate, the build, or CI, fix it or escalate with evidence.

## Model cost

- Titles, summaries, and other internal calls run on `small_model`. Keep
  `small_model` cheap. Do not let it default to an expensive agent model.
- Reasoning effort multiplies output tokens, and output is the expensive half.
  Give `explore` and mechanical reads the lowest effort that works.
- Spend the expensive model on judgment only: planning, schema, auth, and
  review dispatch.
- Watch the context tier cliffs. Some models double past 200k or 272k. Start a
  fresh session per app or package in a monorepo.
- Check the cache-read rate before tuning effort. Uncached repeated context
  costs more than any effort change saves.

## Jev

Jev is a decision-only model. It returns typed answers and probabilities. It
does not write code, prose, or plans. Keep those in the chat model. Use Jev
where a threshold decides the next step.

| Skill        | Call           | Use when                                         |
| ------------ | -------------- | ------------------------------------------------ |
| `jev-route`  | `jev_decide`   | The next step is ambiguous. Pick a handler.      |
| `jev-triage` | `jev_classify` | Rank changed files before the deep review.       |
| `jev-gate`   | `jev_gate`     | Check a finished diff before independent review. |

`jev-route` uses `jev_decide`: bounded candidates, evidence, priorities,
and an `ask_user` escape hatch. `jev-gate` uses `jev_gate`: patch review
plus completion claims verified against evidence in one call.
`jev-triage` uses `jev_classify` plus `jev_rerank`. `@jkudish/jev-mcp`
also exposes `jev_verify`, `jev_screen`, `jev_noul`, `jev_find`,
`jev_compare`, `jev_extract`, `jev_audit`, and `jev_review`. Call those
directly when no skill covers the judgment. The bundled `jev` skill
covers tool choice; the three split skills hold local policy.

- Ask one narrow, observable judgment per tool call. Put the meaning in
  the tool's claim, proposition, candidate, or decision fields. Jev sees
  only what you send.
- Keep policy and thresholds in code. Consume every answer you request.
- Prefer the probability of the chosen option over generic confidence when a
  choice controls an action. Use a Noul probability directly for a check.
- `jev-gate` uses `jev_gate`. Code maps `action: auto` to `approve`,
  `escalate` to `needs-changes`, and `review` to `abstain`. Read
  `reason_codes` before you map.
- Treat `yes` as a probability, not a truth. Calibrate on the target domain.
- The config pins `jev-1.16.0` through `JEV_MCP_MODEL`. It is the first LTSafe
  release, guaranteed through December 16, 2028. Log the returned model
  snapshot from each response. `jev-latest` still resolves to 1.14 and moves
  without notice, so do not use the alias for gate verdicts. Re-evaluate
  thresholds on your own diffs before changing the pin.
- Jev has its own key and its own provider. It does not share the chat model's
  budget. Do not add it to `small_model`.

### Set up Jev

`@jkudish/jev-mcp` is vendored under `~/.config/opencode/node_modules`. The
config runs it with `node` on the local entry point, not through `npx`. The
installed version lives in `~/.config/opencode/package.json`; the generated
seed pins the same version. The server is `@jkudish/jev-mcp` 0.15.0 or later:
it needs Node 22 or later and brings `@typesafe-ai/sdk` 0.7.0. Tool defaults:
`jev_gate`/`jev_review` auto-accept at 0.8 confidence, `jev_noul` labels at
0.85, `jev_classify` needs probability 0.85 and margin 0.5. Keep policy in
the skills, not in call-site literals.

Get a key from `https://console.typesafe.ai/settings/keys`. Put it in
`~/.config/typesafe/key` (mode `600`) or export `TYPESAFE_API_KEY`. This
server reads only the `TYPESAFE_API_KEY` environment variable. The config
passes `{file:~/.config/typesafe/key}` as that variable. Do not add an
`environment` block with an empty key. An empty string shadows the key file
and turns a working setup into a missing-key error.

Confirm the server by its tool list, then smoke-test one cheap call
(`jev_noul` on a trivial proposition) after any config change.

### Use Jev for doc rot

A project `AGENTS.md` that lists files, counts, or exports rots silently. Before
committing a doc change, ask Jev: does this assert a fact the repo already
derives from config, a manifest, or the filesystem? If yes, cut the fact and
point at its source.

Two limits, both measured rather than assumed:

- `jev_classify` items are text you supply. The server truncates item text at
  2,000 characters. Read the file yourself, scan for secrets, and pass
  redacted text. A truncated file was not fully judged; read it manually.
- For `jev_classify`, `decision: review` means the file was not settled.
  Read it manually. Confidence is not permission to skip a changed file.

## Reuse

- Prefer a known algorithm or an existing tool over a custom one.
- Search for the usual approach first (stdlib, the workspace, the project’s stack).
- Do not invent a parser, retry/backoff, rate limiter, protocol, ORM, or HTTP
  framework. Use the library.
- Do not hand-roll JDBC mappers, EntityManager CRUD, or a persistence layer
  when JPA / Spring Data already does it.
- Do not add a dependency when stdlib or the stack already does the job.

## Language pick

| Job                                                   | Language                                                                |
| ----------------------------------------------------- | ----------------------------------------------------------------------- |
| Product web UI                                        | TypeScript + Lit (see that repo’s AGENTS.md)                            |
| Website / HTTP API scripts                            | TypeScript on Bun or Node ≥26                                           |
| Agent helpers, local data, SSH glue                   | Python 3 + stdlib                                                       |
| Windows admin (services, PnP, audio)                  | PowerShell                                                              |
| POSIX wrappers / cron glue                            | small `sh`/`bash` — no JSON/HTML parsing                                |
| JVM backends / shared domain                          | Kotlin 2.4+ on JVM 25 LTS (Java interop OK; new code is Kotlin)         |
| Services, CLIs, concurrency, static binaries          | Go                                                                      |
| Memory-safe systems, no-GC hot paths, embeddable libs | Rust                                                                    |
| Containers / reverse proxy                            | Docker Compose + nginx (Docker Desktop on GUI; engine on Linux servers) |

Do not start Rust, Go, Kotlin, or a new JVM module “for practice.” Use them when
the job matches the table. Product repos may forbid some of these (ops-scripts
does not want Kotlin or Gradle).

## Agent tools

Temp/scratch scripts **you** write to get work done (analysis, fixtures,
munging, one-off transforms) are `.mjs` run with node. Stdlib only.
Do not add Python as an app runtime in a TypeScript repo.

- Temp scripting is `.mjs` by default. Do not write throwaway Python,
  bash, or PowerShell helpers for new one-off work.
- Database work is the exception: use Kotlin (module code or a test) or
  `psql` script files kept under the project's scripts folder. Do not do
  ad-hoc database scripting from `.mjs` or Python scratch files.
- Scratch `.mjs` files stay out of git. Delete them from Temp when done.
  Kept helpers go in that repo's `tools/` (existing `*.py` helpers stay
  Python) or in ops-scripts under the right job folder.

## Browser (browse extension)

- Pair the browse extension in the personal (tony) Chrome profile. That profile
  holds the signed-in sessions agents verify against. A tab in any other profile
  lands on a sign-in gate and wastes a round trip.
- Keep one pairing per machine. Check with `browse pair --list` and
  `browse status`. When more than one browser is paired, pass the personal
  profile's browser id to `navigate` (`browser` param) on every tab.
- To (re)pair the personal profile: run `browse pair`. It prints a one-time code,
  valid 10 minutes. In the personal profile, open Extensions, then browse
  Options, then Pair with a code, enter the code, and click Connect.
- After the personal profile pairs, revoke each stale pairing:
  `browse pair --revoke <id>`. Keep exactly one.
- Do not record pairing codes in tracked files. A code works once; regenerate it
  instead of saving it.
- If a fresh tab shows a sign-in gate for an app the user is signed into, suspect
  the wrong Chrome profile first. Check the browsers in `browse status` before
  asking the user to sign in again.

## Services

Follow usual microservice boundaries so a service can move to its own git
repo later.

- **Identity is an IdP**, not a product backend. Other apps are OAuth/OIDC
  clients. They authenticate against it. They do not store fitness, RSS, or
  radio data in the identity database. Do not add product tables to `user-api`.
- **Client ACL** (OAuth `client_id`, redirect URIs, scopes) lives in
  configuration or database tables, not hardcoded product lists in Kotlin/TS.
  Seed data for local deploy is fine; production adds rows, not code.
- **Database per service.** Each API owns its schema. No shared tables across
  APIs. Clients call HTTP (JWT/JWKS), not another service’s Postgres.
- **One API per webapp** that has server data. That API is its own codebase
  (own process, own image). The Lit UI may live next to it in a monorepo
  today; do not couple them so they cannot split.
- Postgres/SQL from Kotlin or Python only. Do not add new Node `pg` access.
  Browser IndexedDB is not this rule.

## Shared package vs app module

Default to an app-local module. A Lit custom element is not a sharing strategy.
Extract to `packages/` only when a second consumer already exists, or when the
code is headless domain logic with a stable API — never because it “might be
reused.” Implement in the app first.

## TypeScript (web)

Strict TypeScript, no `any`, no `!` except tests. Lit for UI unless the project
says otherwise. Formatting and element prefixes live in the project file.
Untrusted URLs go through an allow-list (`http:`/`https:`). Do not log tokens.
Do not build a whole view as one `return html` template with a pile of `${}`
substitutions: bind a few values per template and split sections into child
components or small render helpers.

## Async lifetime

A timer or loop that outlives its owner is a leaked global, even if TypeScript
has no `global` keyword. Closures over an app-wide store are the same bug.

- The object that shows the work owns the loop. Use `AbortSignal`, Lit
  `disconnectedCallback`, or Go `context.Context`.
- Headless helpers compute the next step. They do not `setTimeout` / `play()`
  against a store they do not own.
- On dispose: abort first, then drop callbacks. Do not write into whatever the
  store holds now.
- After every `await`, recheck that the owner is still the same session
  (`isConnected`, mode, generation).

## Review tools

Installed by `windows/scripts/install-tools.ps1` and
`dotfiles/setup.sh --install-tools` (Mac: Brewfile). Use them when they are
on PATH. Do not add a scanning SaaS.

| Tool               | Job                                                                                   |
| ------------------ | ------------------------------------------------------------------------------------- |
| `ast-grep` (`sg`)  | Structural search (XSS, SQL concat, `innerHTML`). Prefer this over inventing a regex. |
| `gitleaks detect`  | Secrets in git history and the working tree.                                          |
| `osv-scanner -r .` | Dependency CVEs. Pair with `npm audit` in Node repos.                                 |
| `delta`            | Readable git diffs when present.                                                      |
| `ttsc-graph` MCP   | TypeScript callers/callees when the project configures it in `opencode.json`.         |
| `jev-mcp` MCP      | Purpose-built judgment tools (verify, screen, review, gate). See **Jev** above.       |

## Python

- Type hints on every public function and method. `from __future__ import annotations`.
- Lint/format: `ruff check` and `ruff format`. Annotations: ruff `ANN`.
- Types: `mypy --strict` (or `disallow_untyped_defs` at minimum).
- Complexity: McCabe / ruff `C901` **≤ 15**. Functions **≤ ~30** lines. Split
  rather than suppress.
- Stdlib first (`pathlib`, `json`, `csv`, `subprocess`, `argparse`). `uv` for
  tools and any real dependency. No `shell=True` with interpolated strings.
- Header comment: what it does, how to run it, required env, anything destructive.

## Kotlin / Java (JVM)

From the baseball Detekt floor — do not suppress; break the function up.

- Kotlin 2.4+, JVM 25 LTS. New code is Kotlin; Java is interop and existing files.
- Install Gradle on PATH (`gradle --version`) via install-tools. Do not commit
  `gradle-wrapper.jar`. `gradle` reads the project `*.kts` files.
- Compile on the **host JDK**. JVM bytecode is portable. Docker images are **JRE
  only** — copy jars (`installDist` / `lib/`). Do not run Gradle or `javac`
  inside the image. Do not ship a JDK in the runtime container.
- New Postgres HTTP APIs: Spring Data JPA (`JpaRepository`) + Flyway.
- Prefer Jakarta EE APIs over Spring equivalents wherever a Jakarta analog exists (`jakarta.persistence`, Bean Validation, Servlet, transactions); use Spring types only where no Jakarta analog exists (DI, scheduling, Security, Spring MVC) or Spring Data repositories, which sit on JPA.
  `@Entity` is a row. Do not write SQL mappers or JDBC DAOs.
- Ranking, parsers, and other non-table code stay ordinary Kotlin.
- Immutable `val` where it is not an entity. No `java.util.Optional`.
- Detekt: LongMethod **30**, TooManyFunctions **10** per file/class, cyclomatic
  **15**, nested depth **4**, line length **120**.
- Slice tests for HTTP and persistence; high coverage on domain logic.
- UI is web components, not server-side HTML DSLs.

## Go

Install the toolchain (`go version` on PATH). Use Go when Python/TS would be the
wrong runtime (perf, concurrency, a single static binary) — not for scraping or
one-off CSV.

- `gofmt` (or `go fmt ./...`) and `go test ./...`. `golangci-lint` when a module
  exists.
- Layout: `cmd/` for binaries, `internal/` for private packages. Modules, not GOPATH.
- No framework by default. Context on every blocking call. Do not ignore errors.
- Aim for cyclomatic complexity around the same **15** ceiling.

## Rust

Install via `rustup`. Use Rust when you need no GC, tight memory control, or a
library that must be safe to embed — not as a default CLI language (that is Go).

- `rustfmt` + `clippy` (`cargo fmt`, `cargo clippy --all-targets -- -D warnings`)
  and `cargo test`.
- No `unwrap()`/`expect()` in library code except tests or a documented crash.
- Own errors with `thiserror`/`anyhow` at the binary edge, not both everywhere.
- Keep functions small; clippy complexity lints stay on. Prefer std, then crates
  with a real need (don’t add tokio because a script sleeps once).
- `unsafe` requires a comment on the invariant. Edition 2024 (or the crate’s
  current edition); don’t mix without a reason.

## Logging

No log warehouse required yet. **Stdout is the API** so Docker, Alloy, Loki, or
VictoriaLogs can attach later without app changes. Do not add a logging SaaS
or ship a sidecar until a project asks.

**Daemons / HTTP APIs** (Node, Java, Go, Python services): one JSON object per
line on stdout/stderr. Prefer OpenTelemetry-shaped names so traces glue on later.

```json
{"ts":"2026-09-09T17:00:00.000Z","level":"info","msg":"listening","service":"rss-api","port":3001}
```

| Field                                  | When                                                                                                                          |
| -------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------- |
| `ts`                                   | Always. UTC RFC3339 with milliseconds.                                                                                        |
| `level`                                | Always. `debug` \| `info` \| `warn` \| `error`. Process death: `error` then exit.                                             |
| `msg`                                  | Always. Short stable phrase, not an interpolated novel.                                                                       |
| `service`                              | Always. Compose service / binary name (`fitness-api`, `radio-api`).                                                           |
| `request_id`                           | HTTP or any unit of work. Honor `X-Request-ID` or W3C `traceparent`; otherwise generate. Echo `X-Request-ID` on the response. |
| `trace_id` / `span_id`                 | When a `traceparent` is present or you create a span. Hex, no dashes.                                                         |
| `session_id`                           | When there is an authenticated session. Opaque id, **not** the cookie or token.                                               |
| `method` `path` `status` `duration_ms` | HTTP request summary (one line per request).                                                                                  |
| `err`                                  | On failure: `{ "type", "message" }`. Stack only at `debug` or for 5xx.                                                        |
| extra keys                             | Event-specific (`port`, `feed_id`, …). Keep them scalar.                                                                      |

`LOG_LEVEL` env (default `info` in deploy, `debug` ok in dev). Drop records below the threshold. Do not use `console.log` for daemons once JSON logging exists.

**Do not log:** tokens, cookies, passwords, `.env`, Authorization headers, raw request bodies, health-sample payloads, or query strings that carry secrets.

**CLIs / one-shot scripts:** human text on stdout is fine; `error:` on stderr. JSON only if the process is long-running.

**Language:**

- TypeScript Node: a 20-line `log({level, msg, ...})` helper writing `JSON.stringify` + `\n`. No pino/winston unless the repo already has one.
- Browser / Lit: `console` at the right level. Do not JSON-spam the user’s console; do not send client logs to a collector unless the project asks.
- Python: `logging` with a JSON formatter for daemons; plain `print`/`logging` for CLIs.
- Go: `log/slog` JSON handler. Put `request_id` on the context, not a global.
- Java/Kotlin: SLF4J + JSON encoder (Logback/Log4j2). MDC: `request_id`, `trace_id`. No `System.out`.
- nginx: keep access/error logs; don’t duplicate app request lines there.

Correlation is **request/session/trace ids**, not OS thread ids (Node/Go don’t have a useful thread). Java may add `thread` in MDC if it helps; it is not a substitute for `request_id`.

## SQL

Postgres or SQLite, parameterized queries only. Migrations are versioned files,
not ad-hoc `ALTER` in a shell. Do not concatenate user input into SQL.

**Who talks to Postgres:** Kotlin (JVM) or Python only. Do not add new Node/`pg`
access. Each API owns its database. Do not put product data in the identity
service. Browser IndexedDB/localStorage is not this rule.

## Docker / Compose

Runtime by machine:

- **Windows** and **Linux GUI**: Docker Desktop for _local_ engine work. Talk to
  it with `docker` / `docker compose`. Do not install or assume Rancher Desktop.
- **Linux server** (no GUI): Docker Engine + the compose plugin. This is also
  the **remote** daemon GUI machines deploy to. No Docker Desktop there, no
  Kubernetes unless the repo already has manifests.

Remote vs local: use the **repo deploy script** (`deploy.sh` / `deploy.ps1`).
Those auto-select, in order: an already-set `DOCKER_HOST`, an SSH tunnel to the
remote `docker.sock` (typically `tcp://127.0.0.1:2375` from
`ssh -N -L 2375:/var/run/docker.sock user@host`), then local Docker Desktop. Honor
`--local` / `--remote` / `DEPLOY_TARGET` / `DOCKER_HOST` when the project
defines them. Do not `docker context` shuffle or publish the remote sock on the
LAN. The tunnel is plaintext on localhost; the SSH hop is the trust boundary.

Do not invent Swarm, k3s, or Helm unless the repo already has them. If local
`docker` fails on a GUI box, start Docker Desktop — do not rewrite the stack to
podman. If a remote deploy fails, check the tunnel first, not the Dockerfiles.

- Prefer the repo’s deploy script (`deploy.sh`, `deploy.ps1`, or the compose
  file) over ad-hoc `docker run` / `docker build`.
- Compose `context` stays at the **repo root** unless that project’s deploy docs
  say otherwise. Do not move `deploy/` in a workbench-style repo.
- One concern per container. App images listen internally (often `3000`); a
  gateway publishes `80`/`443`. Static SPAs: nginx. APIs: the language runtime.
  Do not put Postgres in the same container as the app.
- Bake `APP_BASE_PATH` (and other public prefixes) at **image build**. Do not
  hand-edit `dist/` inside a container or on the host to “fix” paths.
- `.dockerignore` drops `node_modules`, `.git`, secrets, and local DBs. Never
  `COPY` `.env`, keys, or host `node_modules` into an image.
- Pin base image tags for deploy (not floating `:latest` on production).
  Logs to stdout/stderr. Healthcheck the published protocol.
- Windows-generated lockfiles may omit Linux optional deps — Linux image builds
  must install Linux natives in the image (`npm ci` in the Dockerfile), not copy
  them from the host.
- **JVM apps are the opposite:** compile on the host JDK, copy jars into a
  **JRE** image. Do not download Gradle or a JDK in Docker for those services.
- **Never push images to a registry** (Docker Hub, GHCR, ECR, or otherwise).
  We do not like registries. Build from the git tree on the engine that will
  run the containers (local Docker Desktop or the remote daemon via the tunnel) and
  `compose up`. Do not `docker push`, do not tag for a registry, do not add
  `image: org/name` that implies a pull. Compose `build:` from the repo.
- Agents do not change live servers or open extra published ports unless the
  user asks.
- Kill the Docker process when done using it. Stop the containers and
  tunnel you started for the task. Do not leave them running.

## Secrets and environment

Project `AGENTS.md` may name extra files; it does not relax this section.

**Never commit or push** `.env`, `.env.*` (except a committed `.env.example`),
private keys, cookies, tokens, or production dumps. Do not `git add -f` them.
Before any commit, `git status` / the staged list must not contain those files.
If one is already tracked, stop and tell the user — do not `git rm --cached`
or rewrite history unless they ask.

**Where values live**

| Kind                                    | Where                                                                                                                                      |
| --------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| Placeholders (committed)                | `.env.example` next to the consumer, or `config/examples/.env.example`                                                                     |
| Secrets for a repo                      | Untracked `.env` beside the thing that reads it (`deploy/.env`, `app/.env`)                                                                |
| Secrets for a one-off                   | Process environment (`export` / `$env:`). Do not paste into tracked files                                                                  |
| Toolchain (PATH, `JAVA_HOME`, `GOPATH`) | Shell profile (`~/.bash_env`, PowerShell profile) — **not** API tokens                                                                     |
| Docker                                  | `env_file:` / `environment:` at **run** from an untracked `.env`. Never `ARG`/`ENV` a secret at **build**, never `COPY .env` into an image |

Gateway certs live in `deploy/gateway/certs/` in the tree. They are generated
local material, never committed. Rebuilding the gateway image is required
after restoring certs (they bake in at image build); a restart is not enough.

Do not log or print secrets (including compose config dumps and debug flags).
Do not put tokens in `AGENTS.md`, Dockerfiles, or committed YAML. Empty or
obviously fake values only in examples (`replace_me`, blank).

Default destructive remote scripts to dry-run.
