---
name: receipts
description: Check what was already tried before re-deriving it, reuse an existing script instead of writing a new one, and record every non-trivial outcome with its evidence. Use at the START of any non-trivial task (search the ledger first), BEFORE writing any script (search the tool library first), and at every milestone, root-cause finding, ruled-out dead end or working setup (log the outcome).
---

# receipts — show your receipts

Two rules. Both are cheap. Skipping either costs somebody a day.

## Rule 1 — search before you derive (start of a task)

Before substantive work on anything non-trivial:

```bash
receipts search "<capability keyword>"      # what was tried, and what happened
receipts tool search "<capability keyword>" # a script may already exist
```

Search by **capability**, not by name — "cert pinning", "pool size", "root cause",
"timeout" — you don't know how an earlier session titled it.

- A `FAIL` row is a **disproof**. Do not re-run it. If you believe it's now wrong, say
  what changed since that date, then re-test deliberately.
- A `PASS` row is a **known-good**. Reuse it rather than rediscovering it.
- Found a registered tool? `receipts tool run <name>` instead of writing one.

For a broad scan, hand the search to a subagent so only the relevant rows come back into
the main context.

### The pre-flight, right before you run something costly

`search` needs a keyword you thought to try. `check` takes the thing you are **about to do**
and answers whether it has already been settled:

```bash
receipts check "raise the connection pool to 64"
```

- **exit 3** — this already failed. Read the evidence it prints before spending any time.
  Not a prohibition: if you think the result is stale, say what changed since that date and
  re-test deliberately. But do not re-run it blind.
- **exit 0, "already WORKED"** — reuse that result.
- **exit 0, "new ground"** — go ahead.

A partial match prints a `differs:` line naming the words that separate the two. Matching is
lexical, so read that line: "same area, different variable" and "same thing, reworded" score
alike, and only you can tell them apart.

If you skip this, `receipts log` will tell you afterwards — which is the expensive way to
find out.

## Rule 2 — log the outcome (at every milestone)

Log when you hit any of: a **milestone**, a **root cause**, a **ruled-out dead end**, or a
**working setup**.

```bash
receipts log --thread <slug> \
  --approach "what you actually tried" \
  --outcome pass|fail \
  --evidence "the number or the log line" \
  --tags perf,db
```

**`--evidence` is the whole product.** `"p99 1.9s -> 3.4s, 12% timeouts"` — never
`"it didn't work well"`. If you can't state the evidence, you haven't finished verifying.

**Log the negatives.** A ruled-out approach is among the highest-value rows in the ledger:
an unrecorded disproof gets rediscovered next month as a bright idea.

One `receipts log` writes both views: the structured row (queryable) and the narrative
section in the thread file (what a fresh session reads).

## Rule 3 — register a script you'll want again

Wrote a probe, audit, harness, backfill or one-off diagnostic? Register it **even if you
meant to delete it** — those are exactly the ones worth keeping:

```bash
receipts tool add ./probe.sh --name <target>-<action> \
  --desc "the question it answers" \
  --usage "<target>-<action> <args>" \
  --deps "env vars / binaries" \
  --returned "what it ACTUALLY returned when it ran"
```

Never put secrets, tokens, cookies or credentials in a tool or a ledger row. Reference
paths and shapes, never values.

## Resuming, importing, sharing

- **After a `/clear` or a compaction:** `receipts resume` prints the newest `ACTIVE` thread's
  next step, its last attempts, and keywords to search. Clearing context is free *because the
  write already happened* — so never clear before logging.
- **Existing notes:** `receipts import <path> --dry-run` first, then without. Imported rows
  are tagged `imported` and are **second-hand** — re-verify one before trusting it as
  known-good.
- **On a shared ledger:** `receipts team sync` after logging, so teammates see it. A `FAIL`
  row from a teammate is still a disproof: read its evidence and its date before re-running
  that approach.

## The gate

A Stop hook checks that this session logged something. It's **observe-only** until
`RECEIPTS_ENFORCE=1`. If the work was genuinely trivial:

```bash
receipts skip --reason "typo fix"
```

## Why this exists

Context is disposable **only because the write already happened.** Log the outcome and
clearing or compacting costs nothing; skip it and the session's real findings die with
the window.
