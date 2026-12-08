# 0013. Every ledger git call carries an identity and never opens an editor

**Status:** Accepted
**Date:** 2026-12-09

## Context

`receipts team sync` merges (never rebases, per [0005](0005-shared-ledger-is-git-with-union-merge.md)).
A non-fast-forward `git pull` therefore creates a **merge commit**, and merge commits have
two requirements that are invisible on a developer laptop:

1. **A git identity.** A fresh CI runner or container has no `user.name`/`user.email`, so
   the merge commit cannot be created and the sync silently does nothing.
2. **A commit message.** Git opens `$EDITOR` and **waits forever**.

Both passed locally — because the author's machine has a global identity and the editor
either inherited a TTY or exited immediately. This is the textbook "works on my machine"
shape, and for a *team* feature it fails exactly when a second person tries it.

## Decision

All git invocations against the ledger go through one wrapper:

```sh
ledger_git() {
  em="$(git config user.email 2>/dev/null)"; [ -n "$em" ] || em="receipts@localhost"
  GIT_MERGE_AUTOEDIT=no GIT_TERMINAL_PROMPT=0 \
    git -C "$RHOME" -c user.name="$(author)" -c user.email="$em" "$@"
}
```

It supplies an identity (falling back to `receipts@localhost`), disables merge-message
editing, and refuses to prompt for credentials rather than hanging on them. `pull` also
passes `--no-edit` explicitly.

**The test suite runs with `GIT_CONFIG_GLOBAL=/dev/null`**, so the no-identity case is the
case under test, not an exotic edge.

## Alternatives rejected

- **Document "configure git first".** A setup step nobody reads, and the failure mode is a
  silent no-op rather than an error.
- **Require the user's identity and fail loudly without it.** Better than silence, but a
  ledger commit does not need a verified identity — `by: <author>` already carries
  attribution in the row itself.
- **Rebase to avoid merge commits.** Loses the union driver, which is the whole mechanism.

## Consequences

- `team sync` works on a bare container, a CI runner, and a machine that has never run
  `git config`.
- Commits may be attributed to `receipts@localhost` when nothing better exists. Acceptable:
  the row carries the real author.
- No git operation in this tool can ever block on a prompt or an editor.

## Evidence

CI was red for two commits with `46 passed, 1 failed` — the single failure being
`union merge keeps BOTH sides of a concurrent append`, which passed locally every time.
Simultaneously, two local test processes sat wedged for **15 minutes** on a `git pull`
waiting for `$EDITOR`. One root cause, two symptoms. After the fix: `63 passed, 0 failed`
with no global git identity available.
