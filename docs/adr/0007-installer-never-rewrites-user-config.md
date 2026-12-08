# 0007. The installer edits user config additively, or not at all

**Status:** Accepted
**Date:** 2026-12-09

## Context

`receipts` needs two hooks in `~/.claude/settings.json`. That file is **not ours** — it
holds the user's model settings, permissions, plugins and, usually, hooks belonging to other
tools entirely.

The first version dodged the problem by *printing* a complete `"hooks"` block with an
instruction to add it. That was worse than doing nothing: anyone pasting it into a non-empty
settings file would have **silently destroyed every hook they already had.**

## Decision

The installer performs the edit itself, under hard constraints:

- **Additive.** It appends its two commands with `jq`; existing entries are untouched.
- **Idempotent.** A second run adds nothing.
- **Backed up.** Timestamped copy before any write.
- **Refuses invalid JSON.** If the file does not parse, it reports and exits without writing.
- **Requires `jq`.** Without it, print instructions — never hand-edit JSON with `sed`.
- **Surgically reversible.** `--uninstall` removes only commands under our hooks directory,
  then prunes entries and events left empty. Other tools' hooks remain.
- **Skippable.** `--no-hooks`.

## Alternatives rejected

- **Print the JSON and let the user paste it.** The original approach. A footgun.
- **Rewrite `.hooks` wholesale.** Destroys other tools' configuration.
- **`sed`/regex editing of JSON.** Works until a file is formatted unusually, then corrupts it.
- **Restore-from-backup on uninstall.** Would revert unrelated changes made since install.

## Consequences

- Installing is safe on a settings file that is already busy — the common case.
- `jq` becomes a soft dependency, degrading to instructions.
- Uninstall is precise rather than a rollback.

## Evidence

Tested against a `settings.json` pre-populated with another tool's SessionStart and Stop
hooks: both survive, re-running adds nothing, uninstall removes only ours, invalid JSON is
left **byte-identical**, and a missing file is created.

Verified on a real settings file holding 12 pre-existing hook commands from three other
tools: `14 -> 14 (0 added, 14 preserved)`, sorted command list identical.
