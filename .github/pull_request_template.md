<!--
This project refuses to record an outcome without evidence. Same standard here.
"Fixed the bug" is not evidence; the command you ran and what it printed is.
-->

## What this changes

## Why

<!-- What broke, or what was lost time to. If something broke, say how you know. -->

## Evidence

<!--
The actual output, not a summary. For example:
  ./tests/run-tests.sh  ->  63 passed, 0 failed
  ./tests/scrub-check.sh -> scrub clean (17/17), exit 0
-->

```
```

## Checks

- [ ] `./tests/run-tests.sh` — 0 failed
- [ ] `./tests/scrub-check.sh` — exit 0
- [ ] `bash -n` clean on every script I touched
- [ ] `shellcheck -S error -x` clean
- [ ] A bug fix carries a **named regression assertion** in the suite
- [ ] No new runtime dependency
- [ ] bash 3.2 safe — no `mapfile`, associative arrays, `${x^^}`, or `${arr[@]}` on a possibly-empty array
- [ ] Nothing written to disk bypasses `redact()`
- [ ] `## Attempts (ledger)` is still the last section of a thread file
- [ ] Tests touch only a throwaway `$RECEIPTS_HOME` — not my real one
- [ ] Added or updated an ADR if this changes how something works

## Not verified

<!--
State plainly what you could not check — another OS, a shell you don't have,
a path you couldn't exercise. An honest gap is worth more than a confident guess.
-->
