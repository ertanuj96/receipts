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

**The first classifier violated this ADR, and only real data showed it.** Audited against
**4,089 distinct headings** from a 202-file production knowledge base:

| | first version | after |
|---|---|---|
| **false PASSes** | **47 of 321** | **0** |
| pass / fail / narrative | 321 / 144 / 3,624 | 38 / 45 / 4,006 |

Headings it got backwards included `## Not verified live`, `### Still NOT verified`,
`### ✗ NOT PROVEN: rows landing in the dev SKU table` and
`## Conad NOT working after the re-login` — all read as **PASS**. It would have asserted
that things were proven which the author had explicitly recorded as *not* proven: not a
missing row, but a **fake receipt for a disproven approach**, which is the worst output this
tool can produce.

Two causes, both now fixed:

1. **Loose keywords.** `*working*` matches "not working"; `*verified*` matches "not
   verified". The positive cues are now specific phrases, and any negation
   (`not`, `n't`, `never`, `no longer`, `unverified`, `pending`, `✗`, `still`) forces
   `narrative`.
2. **Long headings are sentences, not labels.** `## 3. What's PROVEN working (local, not
   prod)` carries its own qualification. Headings over 80 characters are now never
   classified.

**Recall fell from 465 rows to 83 across those 202 files, and that is the intended
direction.** Import is deliberately low-yield on prose that does not use canonical headings.
A safe narrative import beats a confident wrong one.

Covered by: twelve classifier assertions using the exact headings that were wrong, plus
`an ambiguous heading is NOT guessed into a row`, `imported rows are tagged as second-hand`
and `provenance is recorded`. The classifier is exposed as `receipts import --classify
"<heading>"` so the tests audit the real function rather than a copy of it.
