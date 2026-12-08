# 0009. Import classifies by heading and never invents an outcome

**Status:** Accepted
**Date:** 2026-12-09

## Context

Nobody adopts a ledger that starts empty when they already have months of notes. `import`
exists to turn existing markdown into rows.

But the source notes are prose. Deciding that a given bullet was a *pass* or a *fail* is a
judgement, and the whole value of this ledger rests on its rows being trustworthy
([0002](0002-evidence-is-mandatory.md)). An import that guesses wrong poisons the well: a
fabricated `PASS` sends someone down a path that never worked.

## Decision

`import` classifies by **heading**, not by sentence analysis:

- heading matching *proven / what works / verified / known-good* → `PASS` rows
- heading matching *dead end / ruled out / failed / disproven / rejected* → `FAIL` rows
- **anything else → narrative, not a row**

Ambiguous headings (a bare "Key findings", which in practice holds both) produce no rows.
Every imported row is tagged `imported` and carries a provenance line naming the source
file, so second-hand history is always distinguishable from first-hand verification.
`--dry-run` reports what it would create and writes nothing.

## Alternatives rejected

- **LLM classification of each bullet.** Higher recall, and it manufactures confident
  outcomes from ambiguous prose — the exact failure this ADR exists to prevent.
- **Import everything as `FAIL`** (pessimistic default). Would make real known-good
  solutions look disproven.
- **Import everything as narrative, no rows.** Safe but useless; the point is a queryable
  ledger.
- **No provenance tag.** Then imported guesses become indistinguishable from measured facts.

## Consequences

- Import under-reports rather than over-reports. Some genuine outcomes stay as prose.
- Notes written with explicit "proven" / "dead end" headings import well; unstructured
  notes mostly import as narrative. That is the honest result, and it rewards the heading
  discipline the tool wants anyway.
- `imported` rows should be re-verified before being trusted as known-good. The skill says so.

## Evidence

Covered: `a PASS heading yields a PASS row`, `a dead-end heading yields FAIL rows`,
`imported rows are tagged as second-hand`, `provenance is recorded`, and the decisive one —
`an ambiguous heading is NOT guessed into a row`.
