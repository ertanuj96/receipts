# 0002. A row cannot be written without evidence

**Status:** Accepted
**Date:** 2026-12-08

## Context

The failure mode of every knowledge base is rows that say *"tried X, didn't work."* Six
months later that is unusable: you cannot tell whether X failed because it is wrong, or
because of a typo, a stale cache, or a service that has since been fixed. So you re-run it.

A ledger of unfalsifiable claims is worse than no ledger, because it carries the authority
of a record without the substance of one.

## Decision

`receipts log` **requires `--evidence`** and exits 2 without it. The same rule applies to
`tool add --returned`: a registered script must state what it actually returned when it ran.

The documented standard is the number or the log line — `"p99 1.9s -> 3.4s, 12% timeouts"`,
never `"it didn't work well"`.

## Alternatives rejected

- **Evidence optional, encouraged in docs.** This is what every wiki does, and it is why
  wikis fill with assertions. If the tool accepts a row without evidence, most rows will
  not have any.
- **A free-text note field.** Same thing with extra steps.
- **Inferring evidence from tool output automatically.** Tempting, but it would manufacture
  evidence the agent never actually verified — the precise dishonesty this is meant to stop.

## Consequences

- Logging takes slightly longer, and that friction is the feature: if you cannot state the
  evidence, you have not finished verifying.
- Rows are comparable across months and across people.
- An agent that wants to log something vague is forced to go and measure instead.

## Evidence

Enforced in code and covered by the suite: `log without --evidence exits 2` and
`tool add without --returned exits 2`.
