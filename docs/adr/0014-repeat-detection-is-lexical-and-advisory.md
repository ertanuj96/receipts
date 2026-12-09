# 0014. Repeat detection is lexical, and it advises rather than blocks

**Status:** Accepted
**Date:** 2026-12-09

## Context

Up to v0.3.3 the ledger could tell you an approach had already failed — but only if you
asked. `receipts search` printed *"You already tried this"*, and `receipts log` said nothing
at all. So the one moment an agent reliably touches the ledger, the moment it records an
outcome, was also the one moment it was never told the outcome was already known.

That gap made the product's own pitch unprovable. "Stop re-paying for settled questions"
requires noticing a repeat without anyone remembering to look for one.

Noticing needs a similarity judgement, and two sessions describe the same experiment in
different words: `pool size 64` and `increase the connection pool to 64` are one attempt.

## Decision

Similarity is **lexical only** — a normalised content-word set compared with an **overlap
coefficient** (shared words ÷ the shorter set), default threshold **65%**, with two guards:

- **At least 2 shared words.** One word in common is a coincidence; without this floor a
  one-word query scores 100% against everything containing it.
- **Numeric tokens must not conflict.** If both sides carry numbers and share none, they are
  different experiments. Very often the number *is* the experiment — `pool size 64` vs
  `pool size 8`, `chrome 148` vs `chrome 149`. Without this, every step of a sweep is
  flagged as a repeat of the step before, which is precisely how a gate earns itself a
  permanent `--no-verify`.

It surfaces in two places, and **neither one blocks**:

- `receipts check "<approach>"` — the pre-flight. Exit 3 when the match already failed,
  exit 0 for new ground or a prior pass.
- `receipts log` — the backstop. Scans before appending, prints the prior row to **stderr**,
  then **writes the row anyway**. Evidence is never refused
  ([0002](0002-evidence-is-mandatory.md)).

Tuning is deliberately asymmetric: a false flag costs a glance, a miss costs the whole
re-run. Thresholds are overridable (`RECEIPTS_DUP_THRESHOLD`, `RECEIPTS_DUP_MIN_SHARED`).

## Alternatives rejected

- **Embeddings or an LLM similarity call.** Much better judgement, and it breaks the
  constraints that make this tool installable: works offline, bash 3.2, no API key, no
  network ([0010](0010-target-bash-3-2.md)), and no sending your internal evidence to a
  third party ([0015](0015-ledger-is-local-first-and-sharing-is-opt-in.md)).
- **Exact string match.** Zero false positives and nearly zero value — the repeat that
  costs you a day is the one worded differently by a different session.
- **Jaccard or Dice.** Both penalise length difference, and the same attempt gets written at
  very different lengths. Measured: `pool size 64` vs `increase the connection pool to 64`
  scores **57%** under Dice, under any threshold quiet enough to use elsewhere.
- **Blocking the log on a detected repeat.** Would make the ledger refuse evidence to
  enforce a heuristic — inverting the priority. It would also lose the second data point
  that proves a result is reproducible.
- **Tuning the threshold until false positives reach zero.** Impossible by construction, see
  Evidence.

## Consequences

- Full paraphrases with no shared vocabulary are missed. `receipts search` stays the
  recall-oriented tool for when you *are* looking.
- Some unrelated rows get flagged. Mitigated by printing the prior row verbatim plus a
  `differs:` line naming the words that set the two apart, so a wrong flag is dismissed at a
  glance rather than investigated.
- The scorer is pure text with no state, so it needs no index, no migration and no rebuild.

## Evidence

**No threshold can separate the two cases, and that is a property of the method, not a
tuning failure.** Both of these score identically at **67%**:

| pair | wanted | score |
|---|---|---|
| `pool size 64` vs `increase the connection pool to 64` | flag — same experiment | 67% |
| `residential proxy pool` vs `datacenter proxy pool` | quiet — different experiment | 67% |

A bag of words cannot know that `residential`/`datacenter` is the discriminating variable
while `size`/`increase` is phrasing. So rather than pretend a threshold decides it, the
output prints the difference and lets the reader decide in one glance:

```
[FAIL] 2026-12-09  66% match  (thread: proxies)
  residential proxy pool
  evidence: 81% block rate over 400 requests
  differs:  that row: residential  |  yours: datacenter
```

**Measured against real data**, not fixtures — 530 attempt rows imported from a production
knowledge base, scored by the shipped code:

| | |
|---|---|
| rows imported | 530 |
| self-recognition (row vs itself, through the real CLI) | **80/80 = 100%** |
| unrelated real pairs flagged | **3 of 2,000 = 0.15%** |
| flagged at ≥ 90% match | **0** |

Two caveats, because the numbers are better than they look:

- **The 100% is a pipeline check, not a cleverness check.** A row scored against itself is
  100% overlap by construction. What it proves is that the real CLI, over a real imported
  ledger, still recognises its own rows end to end — which is exactly what caught an earlier
  broken measurement. It says nothing about paraphrases.
- **It covered the first 80 of the 530 rows** (sorted, so a systematic slice rather than a
  random sample); each call greps every thread file and the full sweep runs ~25 minutes.
- The 0.15% is an upper bound on annoyance rather than on correctness: the sample pairs rows
  from *different* efforts, where word overlap is least meaningful. Two rows inside one
  thread are far likelier to be genuine near-duplicates, so a flag there is more often right
  than this figure suggests.

Honest footnote on how this number was arrived at: the first run of the probe was discarded
because the probe itself was broken — its row-stripping left the ` · by:` / ` · tags:` tail
attached, so it was scoring approach + evidence + author instead of the approach. A
prediction of 3.05% had been written into that probe's header before it ran, and briefly
cited here as measured. The real figure is 0.15%. The prediction was wrong by 20×, in the
direction that would have made the feature look worse — which is its own argument for
measuring rather than estimating.

Covered by fifteen assertions, including the number guard (`valve 40` is not a repeat of
`valve 12`), the shared-word floor, stdout staying clean while the warning goes to stderr,
and `a flagged repeat is still recorded`.
