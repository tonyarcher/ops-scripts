---
name: instagram-workflows
description: Run the slow Instagram follow, profile-verification, ad-topic, and export-converter workflows in the Default Project without getting the account limited
---

# Instagram workflows

Use when the user asks to follow more accounts on Instagram, retry after a
block, expand the verified target list, pull ad-interest topics, or convert an
Instagram export. Task state lives in `C:\Users\tony\Documents\Default Project`.

## Hard rules

- All Instagram work is slow and steady. 8-15 s between follows, a longer
  break every few follows, small batches. Respect the user's cap (often 100 or
  fewer).
- Stop on the first block or challenge ("Try Again Later"). Do not hammer
  retries. Test one follow before resuming.
- Do not claim retries extend a block. That is unproven; the user corrected it.
- Reads (profile checks) tolerate far more volume than follows, but still
  batch them.
- Never enter credentials. Drive the user's signed-in Chrome profile. If a
  sign-in gate appears, stop and hand it to the user.

## Resume state

- Targets: `data/ig-targets.json`; candidates: `data/ig-candidates.json`.
- Follow log: `data/follow-log.json`. Skip done handles and resume from it.
- Verification queue/log: `data/verify-queue.json`, `data/verify-log.json`.
- The logs on disk are authoritative. Do not trust arithmetic in notes.

## Browser

- Use the browse extension in the personal (tony) Chrome profile.
  Instagram is signed in as `@a_tony2025`; TikTok is `@djdndenendxiccjhd`.
- The Times Up app and Instagram use shadow DOM or heavy JS; use snapshots.
- A tab can idle-close mid-batch. Reopen it and continue from the log.

## Follow loop

1. Test one follow on the last blocked handle.
2. If it works, run a small batch and log every attempt.
3. On a block, stop, report the handle, and wait for the user.
4. Account Status ("You can use all the features right now") being clean means
   a temporary rate limit, not a penalty.

## Expanding matches

- Same-username check: open `instagram.com/<tiktok username>` in the browser.
  Anonymous HTTP cannot verify: real and fake handles both return a login wall.
- Bio resolution: fetch TikTok profile pages (bio link + signature), then
  link-in-bio pages (linktree, beacons, komi), and extract Instagram handles.
  Dedupe case-insensitively.

## Ad topics and exports

- Ad topics: Accounts Center -> Ad topics. Scroll the virtualized list and
  collect every label; save one per line. The 130-topic list was imported into
  Times Up via its two-list Topics/Sources import.
- `instagram_interests.py` (+ tests) converts an Instagram JSON export (zip or
  folder) to `instagram-topics.txt` / `instagram-sources.txt` with the same
  cleaning rules as the Google News import.

## Restart survival

Code Mode background jobs die when the server restarts. Detached OS processes
survive. Save progress to disk often (every ~150 profiles) and resume from the
log instead of restarting.
