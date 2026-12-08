# 0006. Redact secrets before writing, on by default

**Status:** Accepted
**Date:** 2026-12-09

## Context

[0002](0002-evidence-is-mandatory.md) requires every row to carry evidence — a log line, an
error, a connection string. That makes the evidence field **the single most likely place in
this tool for a credential to be pasted**, and unlike a terminal scrollback it is written to
disk, committed to git, and on a shared ledger pushed to a remote.

A ledger that leaks tokens is a liability that outweighs everything it records.

## Decision

Every string passes through `redact()` before it touches disk — approach, evidence, tags,
and all `tool add` fields. It is **on by default**; `RECEIPTS_NO_REDACT=1` disables it and
`doctor` reports loudly when it is off.

Covered patterns: credentialed URIs, GitHub/GitLab/AWS/Google/OpenAI/Anthropic/Slack/Telegram
tokens, JWTs, `Bearer`/`Basic` headers, PEM private keys, and `*_TOKEN=` / `*_SECRET=` /
`*_PASSWORD=` / `*_API_KEY=` assignments.

## Alternatives rejected

- **Warn instead of redact.** By the time a warning is read, the secret is on disk and
  possibly pushed. Redaction has to be the default path, not the advice.
- **Redact on read.** The secret is still at rest, and git history keeps it forever.
- **Opt-in redaction.** Nobody opts into safety before their first incident.

## Consequences

- A pasted token becomes `[REDACTED:github-token]`, and the row stays useful.
- Regexes have false positives: a long opaque string that merely looks like a key gets
  redacted. Accepted — losing part of one evidence line beats publishing a credential.
- Regexes also have false negatives. This reduces risk; it does not eliminate it, and the
  README says so rather than implying the ledger is safe to paste anything into.

## Evidence

The tests assert the **absence of the secret from disk**, not that a regex matched —
`grep -r` across the whole `$RECEIPTS_HOME` after logging a fake `ghp_` token, a
credentialed `mongodb://` URI, a JWT and an `AWS_SECRET_ACCESS_KEY=` assignment. Asserting
the regex fired would pass while the secret still sat in a file the test never looked at.
