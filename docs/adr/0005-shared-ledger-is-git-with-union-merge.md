# 0005. A shared ledger is a git repo with `merge=union`

**Status:** Accepted
**Date:** 2026-12-09

## Context

A team ledger has one hard problem: two people logging against the same thread at the same
time. The naive result is a merge conflict — and **nobody will resolve a merge conflict in
order to record a fact.** They will skip the log instead, and the ledger rots.

## Decision

A shared ledger is a plain git repo. `receipts team init` writes:

```
ledger/*.md merge=union
```

Union merge keeps **both sides' added lines**. Because rows are append-only and
line-oriented ([0003](0003-one-file-two-views.md)), that is exactly the correct semantics:
two people appending different attempts should both survive.

Two constraints follow and are enforced:

- **`sync` merges, it does not rebase.** The union driver only applies on merge.
- **The ledger lives on the default branch.** `sync` warns otherwise.

## Alternatives rejected

- **Per-author files** (`ledger/<thread>.<author>.md`). Conflict-free, but every query has
  to merge across files, and a thread stops being one readable document.
- **A server with row-level writes.** Solves it properly, and violates [0001](0001-markdown-is-the-source-of-truth.md)
  — you would need the server to read your own history.
- **Rebase on sync.** Loses the union driver, so it reintroduces conflicts.
- **Last-write-wins.** Silently destroys a teammate's evidence. Unacceptable for a ledger.

## Consequences

- Appends never conflict. Nobody resolves anything to record a fact.
- Rows carry `by: <author>` so attribution survives a union merge.
- Machine-local `state/` is gitignored and never syncs.
- Union merge is **line-based and dumb**: it will happily keep both sides of a genuine
  contradiction. Accepted — for an append-only ledger, keeping both is right, and two rows
  that disagree is information.
- A ledger on a feature branch is invisible to everyone else. Hence the warning.

## Evidence

Covered end to end against a local bare repo: `union merge keeps BOTH sides of a concurrent
append`, plus `runtime state did not sync to the team repo`. That same test is the
regression test for [0013](0013-ledger-git-calls-carry-identity-and-never-open-an-editor.md),
where merging turned out to need a git identity and a suppressed editor.
