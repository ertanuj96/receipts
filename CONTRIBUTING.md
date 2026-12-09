# Contributing

Thanks for looking. This project has strong opinions, and they are written down — reading
[`docs/adr/`](docs/adr/) first will save you a rejected PR.

## The one rule that matters

**Claims need evidence.** The tool refuses to record an outcome without it, and so does the
project. In a PR description, "fixed the merge bug" is not enough; `63 passed, 0 failed with
GIT_CONFIG_GLOBAL=/dev/null` is. If you could not verify something, say so plainly — an
honest "untested on Windows" is worth more than a confident guess.

## Getting set up

```bash
git clone https://github.com/ertanuj96/receipts.git && cd receipts
./install.sh --no-hooks
./tests/run-tests.sh
```

Requirements: `bash`, `git`, `jq`. Nothing else — see
[ADR 0010](docs/adr/0010-target-bash-3-2.md).

## Before you open a PR

```bash
./tests/run-tests.sh      # must be 0 failed
./tests/scrub-check.sh    # must exit 0
bash -n bin/receipts install.sh hooks/*.sh tests/*.sh
shellcheck -S error -x bin/receipts install.sh hooks/*.sh tests/*.sh
```

CI runs all of it on macOS **and** Ubuntu. It also runs the suite with **no git identity**,
because a green local run that depends on your `~/.gitconfig` proves nothing — that exact
gap kept CI red for two commits
([ADR 0013](docs/adr/0013-ledger-git-calls-carry-identity-and-never-open-an-editor.md)).

## Hard constraints

These are not style preferences; breaking one breaks the product.

1. **bash 3.2.** No `mapfile`, no associative arrays, no `${x^^}`, no `${arr[@]}` on a
   possibly-empty array. macOS ships bash from 2007.
   ([0010](docs/adr/0010-target-bash-3-2.md))
2. **`## Attempts (ledger)` stays the last section of a thread file.** Append a heading
   after it and you break plain appends *and* union merges.
   ([0003](docs/adr/0003-one-file-two-views.md))
3. **Everything written to disk goes through `redact()`.** No exceptions for "internal"
   fields. ([0006](docs/adr/0006-redact-before-writing.md))
4. **Never guess an outcome.** If the tool cannot justify `pass`/`fail` from evidence, it
   records narrative and says so. ([0009](docs/adr/0009-import-never-invents-an-outcome.md))
5. **Never rewrite a user's config.** Additive, idempotent, backed up, reversible, or don't
   touch it. ([0007](docs/adr/0007-installer-never-rewrites-user-config.md))
6. **No new runtime dependencies.** No daemon, no database as the source of truth.
   ([0001](docs/adr/0001-markdown-is-the-source-of-truth.md))

## Tests

Every test here is an **integration test**: it drives the real CLI against a real filesystem
and real git repos in a throwaway `$RECEIPTS_HOME`. There are no unit tests, and the README
does not pretend otherwise.

**A bug fix needs a named regression assertion.** When something breaks, the test is named
for the thing that broke, so the next person sees it was already found once.

**Touching team mode? Run the real-remote test too.** CI uses a local bare repo, and three
separate team-mode bugs survived a fully green local suite — including "joining an existing
ledger is impossible". A local bare repo cannot surface them:

```bash
./tests/manual-real-remote.sh git@github.com:you/throwaway-ledger.git
```

Use a throwaway repo; it pushes synthetic rows to whatever you point it at.

Tests must not touch your real `~/.receipts`, `~/.claude/settings.json`, or `~/.local/bin` —
override `RECEIPTS_HOME`, `RECEIPTS_SETTINGS`, `RECEIPTS_BIN`, `RECEIPTS_SKILLDIR`.

## Architecture decisions

Changing how something works? Add an ADR. Copy
[`docs/adr/0000-template.md`](docs/adr/0000-template.md), take the next number, and fill in
**Alternatives rejected** properly — that section is the dead-end log for architecture, and
without it the rejected option comes back next quarter as a fresh idea.

Never edit an accepted ADR to change its decision. Supersede it.

## Scope

`receipts` is deliberately not a general memory layer. Recall of codebase facts is well
served by built-in agent memory and by claude-mem / ai-memory / agentmemory. This tool does
the thing none of them do: **what was tried, what happened, and the script that proved it.**

PRs that pull it toward general-purpose memory will be declined, with thanks. See the
non-goals in [ROADMAP.md](ROADMAP.md).

## Commits

Conventional-ish prefixes (`feat:`, `fix:`, `docs:`, `test:`, `ci:`). Say what broke and how
you know it is fixed. Commit author emails must be noreply addresses — CI enforces it, after
this repo's own first commit went out carrying a work email.
