# 0003. One thread file holds both narrative and ledger rows

**Status:** Accepted
**Date:** 2026-12-08

## Context

Two things need recording per effort, and they want different shapes:

- **Narrative** — scope, constraints, and the literal next step. A human or a fresh session
  reads this. Prose.
- **Attempts** — what was tried and what happened. A query reads this. Structured rows.

Keeping them in separate files means two writes per milestone. Anything that makes logging
feel like double work will be skipped, and a gate that enforces skipped work gets disabled.

## Decision

One file per thread, containing both. A single `receipts log` writes the structured row
**and** maintains the narrative file around it.

The `## Attempts (ledger)` heading is **always the last section of the file**, so a new row
is a plain append with no parsing.

## Alternatives rejected

- **Separate ledger and narrative files.** Doubles the write, and the two drift.
- **Rows only, no narrative.** Loses "resume here", which is what makes a cleared context
  cheap ([0008](0008-session-id-handoff.md)).
- **Rows in frontmatter / JSON block.** Not append-friendly, and it breaks union merge.

## Consequences

- One command, both views. No synchronisation problem.
- **Attempts must stay last.** Any feature that appends a new `##` heading after it breaks
  both plain appends and the union merge driver. `import` violated this and was fixed.
- `thread --section` gives section-level recall, so a session can pull just "Resume here"
  without loading the whole file.

## Evidence

The `import` command originally appended a `## Imported from <file>` heading *after*
Attempts. Attempts stopped being last, so subsequent rows landed in the wrong section and
would have silently broken union merges on a shared ledger. Caught by the test
`a PASS heading yields a PASS row`; provenance is now a plain line, not a heading.
