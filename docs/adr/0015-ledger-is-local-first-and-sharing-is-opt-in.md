# 0015. The ledger is local-first, and sharing is opt-in to a remote the operator names

**Status:** Accepted
**Date:** 2026-12-09

## Context

A ledger's rows are *evidence*: log lines, error messages, query results, p99 numbers,
internal hostnames. For a closed-source team that content is more sensitive than the source
code it describes, because it is the record of what their systems actually do when they
break.

So before such a team writes one row, it has to answer a question this project cannot
answer with reassurance: **when we install an open-source tool and run `team sync`, where
does our evidence actually go?** A tool that is ambiguous here is not adoptable at any
quality level, and "read the source" is not an answer a security review accepts from a repo
it has no reason to trust yet.

The failure mode being designed against is not malice but convenience: a default remote, a
"sync to our hosted service to get started", a version check, an anonymous usage ping. Each
is normal in OSS tooling and each would make the tool unusable for the teams it is aimed at.

## Decision

The ledger is **local files first**, and every path off the machine is one the operator
typed:

- Storage is `$RECEIPTS_HOME` (default `~/.receipts`), plain markdown. **It is not a git
  repo until `team init` makes it one.**
- `log`, `check`, `search`, `list`, `thread`, `resume`, `import`, `tool *`, `skip` and
  `doctor` make **no network call of any kind**.
- **No hardcoded hostname or URL exists in any shipped script.** There is no default remote,
  no fallback, no vendor endpoint.
- `git` is the only network-capable binary invoked, always as `git -C "$RECEIPTS_HOME"`,
  against an `origin` the operator set. No `curl`, `wget`, `nc`, `ssh`, `scp` or `rsync`
  anywhere.
- `receipts team init` with no URL **refuses with exit 2**; `receipts team sync` before a
  remote is named **refuses with exit 2**.
- There is no telemetry, analytics, crash reporting or update check — not disabled by a
  flag, simply absent.
- Machine-local state (`state/`, holding the current session id and gate markers) is
  gitignored and never syncs.
- Updating the tool and syncing the ledger are **different directories with different
  remotes**: a clone of this repo, and `~/.receipts`. They never touch.

These are asserted by tests, not documented and hoped for. The guarantee is only worth what
its regression test is worth.

## Alternatives rejected

- **A hosted sync service, even optional.** The strongest product pull here and a
  non-starter: it makes the honest answer to "where does our evidence go" become "it
  depends", which costs exactly the audience this is for.
- **A default remote inferred from the repo's own origin.** Convenient for a solo user and
  catastrophic in principle — a clone of this repo running `team init` could push a
  company's internal evidence to a public repository. Hence the hard refusal.
- **Anonymous usage telemetry.** Would make adoption measurable. Any outbound call at all
  forces every evaluating team into a traffic review, and "anonymous" is not a claim they
  can verify.
- **An update check on startup.** Same cost, less benefit.
- **Encrypting the ledger at rest.** Key management in a shell tool invites a false sense of
  safety; git-level access control on the ledger repo is the mechanism teams already have
  and already audit.

## Consequences

- Multi-machine use requires the operator to provide a git remote. That is the intended
  friction: it is the moment they choose the blast radius.
- Adoption is unmeasurable from here. Accepted.
- Whoever can read the ledger repo reads all of its evidence. Scope its access like an
  internal wiki. Stated in the README rather than left implicit.
- Redaction ([0006](0006-redact-before-writing.md)) is pattern-based, so it cannot know a
  bespoke internal token format. Teams with one should add it to their own pre-commit
  scanning on the ledger repo. Also stated in the README.

## Evidence

Verified against a simulated closed-source install — throwaway `HOME`, ledger pointed at a
remote standing in for an internal host:

```
ledger path       : $HOME/.receipts/ledger
is it a git repo? : NO — plain local files
any remote?       : NONE
team init (no url): receipts: team init: need a git remote URL          exit=2
team sync (no init): receipts: team sync: not a shared ledger yet       exit=2
after `team init <their-own-url>` && `team sync`:
  remote          : <their own url>
  rows on it      : - [FAIL] 2026-12-09 · rotate the signing key daily — ... · by: enterprise-dev
  state/ files    : 0
```

Complete list of external binaries the CLI can invoke, extracted from source — `git` is the
only one that can reach a network:

```
awk basename cat chmod comm cp date find git grep head id ls mkdir mktemp
printf rm sed sort tail touch tr uniq wc
```

Covered by five assertions under `-- nothing leaves the machine unless you name the
destination`: no hardcoded URL in any shipped script, no network binary invoked, `team init`
refuses rather than defaulting, `team sync` refuses before a remote is named, and logging
does not quietly turn the ledger into a git repo.
