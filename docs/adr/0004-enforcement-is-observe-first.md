# 0004. Enforcement is observe-first and opt-in

**Status:** Accepted
**Date:** 2026-12-08

## Context

Enforcement is the differentiator: built-in agent memory and every comparable tool is
best-effort and silent, so the knowledge that gets recorded is whatever someone remembered
to record. A Stop hook that refuses to let the agent finish is the thing none of them do.

It is also the scariest thing to install. "A tool that won't let my agent finish" is a hard
sell to someone who did not build it, and a gate that fires wrongly gets removed within the
hour — taking the whole tool with it.

## Decision

The Stop gate is **observe-only by default**: it prints what it *would* have blocked and
exits 0. It blocks only when `RECEIPTS_ENFORCE=1` is set explicitly.

`receipts skip --reason "..."` always excuses a session, and the reason is required.

## Alternatives rejected

- **Enforce by default.** Maximum discipline, minimum adoption. It would also mean the
  installer arms a blocking gate on someone's existing workflow without consent.
- **No enforcement, just reminders.** That is what everyone else ships, and the reason
  their ledgers are patchy.
- **No escape hatch.** A gate with no `skip` gets worked around by uninstalling it.

## Consequences

- Installing is safe: wiring the hooks cannot block work already in progress.
- Users opt into discipline when they have seen the value, which is the only way it sticks.
- The default state records nothing extra on its own — the nudge still has to be read.
- `skip` can be abused. Accepted: the alternative is the tool being removed entirely, and a
  required reason at least leaves a trace.

## Evidence

Tested in both modes: `unlogged session: observe mode warns but allows (exit 0)` and
`unlogged session: enforce mode BLOCKS (exit 2)`.
