---
name: verify-prod
description: Verify GitHub issue(s) and sub-issues in prod Chrome, then move to done with evidence
---

# Verify prod issues

Use when the user asks to verify a GitHub issue/link, its sub-issues, or a project/query in prod Chrome and move verified items to done.

## Input

- GitHub issue URL/number, list, label/query, or project scope. Infer repo from `git remote -v`; pass `--repo owner/repo` when needed.
- Prod URL. Confirm from deploy config, issue comments, or AGENTS; do not guess.
- "Done" means close issue, move Project status to Done, or both. Confirm if ambiguous.

## Workflow

1. **Enumerate worklist**
    - `gh issue view <n> --repo <repo> --json number,title,body,state,url,labels,comments,projectItems`
    - `gh api repos/<repo>/issues/<n>/sub_issues --jq '.[] | {number,title,state,html_url}'`
    - For query/project scope, list issues then expand sub-issues. Fetch full details for every item. Deduplicate. Checklist items in body/comments are test cases.

2. **Plan**
    - Group by prod route/surface. Build a verification matrix: issue, sub-issue, checklist item, route, result, evidence, action.
    - Note blockers: auth, missing deploy, "still wanted"/partial scope.

3. **Verify in prod Chrome**
    - Prefer **Chrome extension / Chrome DevTools MCP** (real Chrome, existing auth/extensions). Load `chrome-devtools` skill; use `tools["chrome-devtools"].*` via Code Mode.
    - If using **internal OpenCode browser**, load `browser` skill; use `tools.browser.*` with explicit `tabID`; use a **service account** for auth-gated flows. Do not rely on personal sessions.
    - Record which browser path was used.
    - Per item: **Inspect** (snapshot/screenshot), **Act** (refs/click/fill/select/check), **Verify** (fresh snapshot, `network.list/get` for status/body, console errors), **Record evidence**. HTTP 4xx/5xx is completed but failing.
    - Auth/2FA/captcha: use `browser.handoff` or ask user; never solve captcha. Close tabs you opened.

4. **Decide**
    - Verified only when every checklist/described behavior passes with evidence.
    - Any gap/failure/unclear/blocker => do not move to done. Comment evidence and exact gap.

5. **Update GitHub (verified items only)**
    - Comment per issue: prod URL, browser path, date, per-item evidence, gaps/blockers, action taken.
    - Close issue/sub-issues only if convention/user asked and fully verified.
    - Project status: issues may be in multiple projects with different Status fields/options. Resolve via `gh issue view --json projectItems` and GraphQL project fields/options; update with `gh project item-edit` (confirm `--help`). If Done option is unclear, ask; do not guess.

6. **Report**
    - Compact matrix and totals: verified, moved to done, closed, blocked, not verified. Include project/status changes and comment links.

## Guardrails

- No verification claim without browser evidence.
- No move/close on partial verification.
- No guessing prod URL, auth state, or Done option.
- No unrelated push/deploy/commit; add new comments, don't edit old evidence.
- For many issues, be auditable - avoid wrong bulk closes.
- After a deploy, hard-reload or unregister a stale service worker before
  verifying; cached PWA assets mimic failure.
- A matching build badge does not prove the tab updated: a long-lived
  hash-routed tab can stay pinned to the old bundle hash while prod
  serves a new build. Compare the bundle asset actually loaded in the tab
  against prod's served asset, and check for a service-worker update on
  foreground return. Reload on new-worker takeover should be automatic.
- App-scoped deploys do not rebuild the gateway image, but the
  gateway bakes `default.conf` and certs at build time. If prod
  serves stale routes/config, suspect the baked gateway image:
  rebuild it (or deploy when rendered conf/certs changed), then
  re-verify per app on the remote host. Never trust a local-gateway
  check as prod evidence.
- Verify per app, not just the page: check the served bundle/assets,
  API health, and the specific route/endpoint the change touched.
- On thinkpad.lan ERR_CERT_AUTHORITY_INVALID after a gateway deploy,
  suspect a wrongly minted gateway CA (the image bakes certs at build,
  so restart is not enough). Restore the main-checkout certs and
  redeploy; verify with openssl s_client (Verify return code 0),
  never curl -k.
- If the internal browser hits cert or auth-refresh errors on a private host,
  switch to real Chrome via DevTools MCP and record the switch.
- Push-notification display cannot be verified from an automation browser:
  FCM accepts the send but the SW push event never fires. Confirm in a real
  profile with test push enabled, then check the OS notification center for
  missed entries and chrome://gcm-internals for delivery versus decrypt
  errors before blaming the payload.
