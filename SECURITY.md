# Security

## Reporting a vulnerability

Please use **[GitHub private vulnerability reporting](https://github.com/ertanuj96/receipts/security/advisories/new)**
rather than a public issue. I'll acknowledge within a few days. This is a small
single-maintainer project, so please don't expect an enterprise SLA — but a real report will
get a real response.

## What this tool touches

Worth knowing before you install it, because it is more than a CLI:

| | |
|---|---|
| **Reads** | the Claude Code hook payload on stdin (session id, event source) |
| **Writes** | `$RECEIPTS_HOME` (default `~/.receipts`) — your ledger and tool library |
| **Writes** | `~/.local/bin/receipts` (symlink), `~/.claude/skills/receipts/` (skill copy) |
| **Edits** | `~/.claude/settings.json` — **additively**, backed up first, and only to add two hook commands ([ADR 0007](docs/adr/0007-installer-never-rewrites-user-config.md)) |
| **Network** | none, except `git` against a remote *you* configure with `team init` |
| **Telemetry** | none. Nothing is sent anywhere. |

`./install.sh --uninstall` reverses all of it except your ledger, which it never deletes.

## Secret redaction

Evidence lines are the most likely place in this tool for a credential to be pasted, so
**every string is redacted before it is written** ([ADR 0006](docs/adr/0006-redact-before-writing.md)).
The test suite asserts the secret is *absent from disk*, not that a regex matched.

**This reduces risk; it does not eliminate it.** Pattern matching has false negatives, and a
novel or unusual credential format will get through. Treat your ledger as sensitive:

- don't commit `$RECEIPTS_HOME` to a public repo
- on a shared ledger, remember every teammate can read every row
- `RECEIPTS_NO_REDACT=1` turns redaction off; `receipts doctor` reports loudly when it is off

If you find a credential format that slips through, that is a legitimate security report and
I'd like to hear about it.

## The enforcement gate

The Stop hook can block an agent from finishing. It is **observe-only** unless you set
`RECEIPTS_ENFORCE=1` ([ADR 0004](docs/adr/0004-enforcement-is-observe-first.md)), and
`receipts skip --reason "..."` always releases a session. It cannot lock you out of your own
agent.

## Shared ledgers

`team` mode uses `merge=union` so concurrent appends both survive. That driver is
line-based and will keep **both** sides of a genuine contradiction — by design for an
append-only log, but it means a shared ledger is not a source of authority about which of
two conflicting rows is correct. Read the evidence and the dates.

## Supported versions

`0.x`, latest only. Please reproduce on `main` before reporting.
