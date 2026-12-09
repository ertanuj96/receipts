# Changelog

All notable changes to `receipts`. Format loosely follows
[Keep a Changelog](https://keepachangelog.com/); versions follow semver, and while the
project is `0.x` the interfaces may still move.

> **`v0.3.0` is the first tagged release.** `0.1.0` and `0.2.0` were development milestones
> on `main` — never tagged, never released. They are listed below for history only, and
> deliberately not backfilled: CI was failing at both of those commits, and `team sync`
> could hang indefinitely or silently do nothing. Publishing them as releases would tell
> people a broken build was safe to install.

## [Unreleased]

### Added
- **A demo clip on the README** — the agent re-running a known dead end and `receipts log`
  catching it, with the earlier row's date, evidence and the words that differ. Nothing is
  staged: it is generated from [`demo/demo.sh`](demo/demo.sh) by
  [`demo/make-svg.sh`](demo/make-svg.sh), which runs the real CLI and renders whatever it
  printed. Regenerate it and compare.
- The clip is an animated SVG built with **awk only** — no npm install, no terminal-session
  capture — so regenerating it cannot pull in a package nobody read, and it renders inline
  on GitHub with no external host. It carries a `prefers-reduced-motion` fallback that shows
  the full transcript at once, because a renderer that parses the animation but never
  advances its clock would otherwise display an empty terminal.
- `demo/demo.txt`, the plain transcript the clip is rendered from — readable in a PR diff,
  which an image is not.
- **Three tests so the clip cannot become a lie.** A fresh run of `demo/demo.sh` must still
  match the committed transcript (dates normalised), the transcript must contain the warning
  it advertises, and the SVG must carry the reduced-motion fallback. Verified to fail on
  drift, not just to pass.

### Changed
- ADR 0014 now carries the **measured** real-data rates: 530 rows imported from a production
  knowledge base, 100% self-recognition through the real CLI (80 sampled), and **3 of 2,000
  unrelated real pairs flagged — 0.15%**, none above 90% match. The earlier estimate written
  before the probe ran said 3.05%; it was wrong by 20×, in the pessimistic direction.
- CI shellcheck now covers `demo/*.sh`.
- Test suite: 101 → 104 assertions.

## [0.4.0] - 2026-12-09

### Added
- **`receipts check "<approach>"` — ask before you spend the time.** Answers whether this
  has been tried, prints the prior row with its date and evidence, and exits `3` when the
  match already failed. Exit `0` for new ground, or when the match already *passed* — in
  which case it says to reuse that result rather than rebuild it.
- **`receipts log` now notices a repeat on its own.** Until now the ledger would tell you an
  approach had already failed only if you remembered to search for it — so the one moment an
  agent reliably touches the ledger was the one moment it was never told. `log` scans before
  appending and prints the prior attempt to **stderr**. It never blocks and never changes the
  row: the repeat is recorded like any other outcome, because evidence is never refused
  (ADR 0002). Logging a *pass* over a prior *fail* is reported differently — as a change
  worth explaining, not a dead end.
- Matching is lexical: content-word overlap coefficient, default 65%, with a two-shared-word
  floor and a numeric guard so `pool size 8` is not read as a repeat of `pool size 64`.
  Tunable via `RECEIPTS_DUP_THRESHOLD` and `RECEIPTS_DUP_MIN_SHARED`. A partial match prints
  a `differs:` line naming the words that set the two rows apart, so a wrong flag is
  dismissed at a glance. See [ADR 0014](docs/adr/0014-repeat-detection-is-lexical-and-advisory.md)
  — including the pair of cases that *no* threshold can separate.
- **`Where your data goes` in the README, and five tests that pin it.** A closed-source team
  has to be able to prove where its evidence goes before writing any down. The guarantees:
  the ledger is plain local files until `team init` makes it a git repo; `log`/`check`/
  `search`/`import` make no network call; there is no hardcoded URL anywhere in the shipped
  code and **no default remote to fall back to** — `team init` with no URL refuses with exit
  2; `git` is the only network-capable binary invoked, always as `git -C $RECEIPTS_HOME`;
  there is no telemetry or update check. Asserted in the suite rather than promised in prose.
  See [ADR 0015](docs/adr/0015-ledger-is-local-first-and-sharing-is-opt-in.md).

### Changed
- Test suite: 81 → 101 assertions.

## [0.3.3] - 2026-12-09

### Fixed
- **You could not join an existing team ledger — the most common team action of all.**
  The documented way for a second person to join is `receipts team init <url>` on their own
  machine, which starts a fresh git history. The first `sync` then died with
  `fatal: refusing to merge unrelated histories`, leaving the joiner with rows that never
  left their laptop. `sync` now passes `--allow-unrelated-histories`: for an append-only
  ledger merged with `union`, combining two histories is the correct outcome — every row
  from both sides survives.
- `team init` now says which situation you're in — *joining* a remote that already has a
  ledger, or *starting* an empty one. They behave differently and used to look identical.

### Added
- **`tests/manual-real-remote.sh`** — proves two-writer union merge against a real remote.
  Twelve checks: first sync, teammate clone, concurrent writes with neither side pulling,
  convergence to identical ledgers, rows actually on the remote, no `state/` leak, and
  `by:` attribution surviving the merge. Not in CI by design — it needs a real remote and
  real credentials. Run it before any release touching team mode.
- Local regression tests for the joiner path and for `team init`'s reporting, so CI catches
  this class without a network.

### Verified
`12/12` against a real private GitHub remote: two writers logged without pulling first, one
pushed, the other pulled-merged-pushed, both converged byte-identical, two authors on the
remote, no `state/`. Three team-mode bugs survived a green local suite and were only found
by using a real remote — a local bare repo cannot surface any of them.

## [0.3.2] - 2026-12-09

Found by pointing `team sync` at a **real** remote for the first time. Everything before
this was verified against a local bare repo, which hid both of these.

### Fixed
- **`team sync` claimed success it had not verified.** It printed
  `synced with origin/main` and exited 0 regardless of whether the pull or the push had
  actually worked — so a failed push looked identical to a successful one, and your rows sat
  unshared while the tool told you they were shared. For a tool whose entire premise is
  *evidence, not claims*, this was the one lie it must never tell. Each step is now reported
  separately (`committed` / `merged` / `pushed`), and a failed push exits non-zero with
  "your rows are committed locally but NOT shared".
- **A first sync to an empty remote printed `fatal: couldn't find remote ref main`.** An
  empty remote has no branch to merge, which is normal, not an error. It now reports
  `remote has no main yet — first sync` and proceeds to push.

### Verified against a real private GitHub remote
Rows reached the remote with correct `by:` attribution, machine-local `state/` did **not**
sync, `ledger/*.md merge=union` travelled with the clone, and the clone landed on `main`.

## [0.3.1] - 2026-12-09

### Fixed
- **`import` could write `PASS` rows for things explicitly recorded as NOT proven.** This is
  the worst output this tool can produce — a fake receipt for a disproven approach — and it
  was shipped in 0.3.0. Audited against **4,089 real headings** from a 202-file production
  knowledge base: **47 of 321 PASS verdicts were wrong**, including `## Not verified live`,
  `### Still NOT verified`, `### ✗ NOT PROVEN: ...` and `## Conad NOT working ...`.

  Two causes: loose keywords (`*working*` matches "not working", `*verified*` matches "not
  verified"), and long headings being treated as labels when they are sentences carrying
  their own qualification (`What's PROVEN working (local, not prod)`).

  Now: positive cues are specific phrases; **any** negation (`not`, `n't`, `never`,
  `no longer`, `unverified`, `pending`, `✗`, `still`) forces narrative; headings over 80
  characters are never classified. **False passes: 47 → 0.**

  Recall fell from 465 rows to 83 across those 202 files. That is the intended direction —
  import is deliberately low-yield, and a safe narrative import beats a confident wrong one.

### Added
- `receipts import --classify "<heading>"` — see how any heading will be read. The test
  suite audits the real classifier through it rather than a reimplementation.
- Twelve classifier regression assertions using the exact headings that were wrong.

## [0.3.0] - 2026-12-09

The release that makes the hooks actually work, and the team ledger actually shareable.

### Added
- **`receipts resume`** — pick the newest `ACTIVE` thread back up after `/clear` or a
  compaction: its next step, its last attempts, and keywords to search. This is what makes
  disposable context genuinely free.
- **`receipts import <path>`** — turn markdown notes you already have into a ledger.
  Classifies by heading, tags rows `imported`, records provenance, and never invents an
  outcome it cannot justify. `--dry-run` first.
- **`receipts team init | sync | status`** — a shared ledger is a git repo with
  `ledger/*.md merge=union`, so concurrent appends from two people both survive instead of
  becoming a conflict. Rows carry `by: <author>`; machine-local `state/` never syncs.
- **Secret redaction** on every string before it reaches disk — credentialed URIs,
  GitHub/GitLab/AWS/Google/OpenAI/Slack/Telegram tokens, JWTs, bearer headers, PEM keys,
  and `*_TOKEN=` style assignments. On by default.
- **The installer wires the Claude Code hooks itself** — additive, idempotent, backed up,
  and it refuses to touch invalid JSON. `--uninstall` removes only receipts' own entries;
  `--no-hooks` skips.
- **`SessionStart` auto-resume** after `clear`/`compact`.
- **Architecture Decision Records** in [`docs/adr/`](docs/adr/) — 13 decisions with the
  evidence that forced them, including the rejected alternatives.
- **CI**: shellcheck, an integration suite on macOS (bash 3.2) and Ubuntu (bash 5) run with
  *no git identity*, an install/uninstall round-trip, a clean-room scrub, and a check that
  no commit author email is a real address. Job timeouts, least-privilege tokens, and
  concurrency cancellation.
- **Release automation** — pushing a `v*` tag verifies, then publishes a GitHub release.

### Fixed
- **`team sync` could hang forever.** A non-fast-forward `git pull` opened `$EDITOR` and
  waited. Observed as a 15-minute wedged test run. All ledger git calls now run with
  `GIT_MERGE_AUTOEDIT=no` and `--no-edit`.
- **`team sync` silently did nothing without a git identity.** A fresh CI runner or
  container has none, so the merge commit could not be created — CI was red for two commits
  with exactly one failing assertion that passed on every laptop. Ledger git calls now
  always supply an identity.
- **The gate nagged sessions that had logged.** The CLI keyed its marker on
  `$RECEIPTS_SESSION` while the Stop hook read `session_id` from its payload; they never
  matched. `SessionStart` now records the id for both to share.
- **`import` broke later appends.** It added a `## Imported from` heading after
  `## Attempts (ledger)`, so Attempts stopped being the last section — breaking plain
  appends and union merges. Provenance is now a plain line.
- **The clean-room gate leaked what it was checking for.** `tests/scrub-check.sh` hardcoded
  employer identifiers as grep patterns, publishing them in order to detect them. Terms now
  come from `$SCRUB_TERMS` or a gitignored `.scrub-terms`.
- **Publishability scans flagged gitignored files.** They now scan only git-tracked files,
  since nothing else can be published.

## [0.2.0] - 2026-12-08 — *never released (CI red)*

CI failed at this commit: `team sync` hung on `$EDITOR` and silently no-op'd without a git
identity. Kept here for history.

### Added
- Outcome ledger: `log`, `search`, `list`, `thread --section`, with `--evidence` required.
- Runnable tool library: `tool search`, `add`, `run`, `list`, with `--returned` required.
- Stop-hook gate, observe-only by default, `RECEIPTS_ENFORCE=1` to arm, `skip` to excuse.
- `SessionStart` recall hook and the Claude Code skill.
- Reversible installer; integration test suite; clean-room scrub check.

## [0.1.0] - 2026-12-08 — *never released (unverified)*

The first commit. The installer had never been run, the hooks had never fired, and there was
no secret redaction. Kept here for history.

### Added
- The CLI, the skill, the hooks, examples, and the pitch.
