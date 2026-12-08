# 0011. Private-origin scrub terms are never hardcoded

**Status:** Accepted
**Date:** 2026-12-08

## Context

`receipts` was extracted from a private internal system. The clean-room rule — no secrets,
no identifiers from the private origin — is enforced by `tests/scrub-check.sh` so it is
mechanical rather than remembered.

The first version of that check hardcoded the forbidden strings as grep patterns: the
employer name, the internal repo names, the author's work handle. **So the file whose job
was to prevent a private-origin leak was itself the leak.**

## Decision

The check ships with **generic** patterns only (secret classes, absolute home paths).
Private-origin terms are supplied out-of-band:

- `$SCRUB_TERMS="term1 term2"`, or
- one term per line in `.scrub-terms`, which is **gitignored**

With no terms configured it says so rather than silently checking nothing.

## Alternatives rejected

- **Hardcode the terms.** The original, and self-defeating.
- **Obfuscate them** (base64, split strings). Security by embarrassment; still published,
  and now dishonest about it.
- **Drop the identifier check.** Loses the half of the clean-room rule that content scanning
  is actually good at.

## Consequences

- The published tool carries no trace of its private origin.
- Each user configures their own forbidden terms, which generalises the check beyond us —
  anyone extracting an internal tool has the same problem.
- The terms file is local, so CI runs the identifier check with nothing configured. That is
  correct: on a public runner there is nothing private to find.

## Evidence

Found by running a generalised publishability probe against this repo *after* it was already
public. First run: `12/14 clean`, with the two failures pointing at
`tests/scrub-check.sh:44` — its own pattern line. After moving the terms out: `14/14`,
exit 0. See also [0012](0012-publishability-scans-tracked-files-only.md), which was the
immediate follow-on bug.
