# 0008. `SessionStart` hands the session id to the CLI

**Status:** Accepted
**Date:** 2026-12-09

## Context

The Stop gate must answer one question: *did this session log anything?* It receives the
agent's `session_id` in its hook payload. The CLI, invoked separately as `receipts log`,
**cannot see that payload** — so it was writing its marker under `$RECEIPTS_SESSION`,
defaulting to `default`.

The two never agreed. The gate would nag a session that had just logged correctly.

This is the single most dangerous class of bug for this tool: a gate that fires wrongly is a
gate that gets switched off, and it takes the whole product with it ([0004](0004-enforcement-is-observe-first.md)).

## Decision

The `SessionStart` hook writes the session id to `$RECEIPTS_HOME/state/current-session`.
The CLI resolves its session as: `$RECEIPTS_SESSION`, else that file, else `default`. The
Stop gate resolves: payload `session_id`, else that file, else `default`.

Both sides therefore agree without the CLI needing to see a hook payload.

## Alternatives rejected

- **Require the user to export `RECEIPTS_SESSION`.** Manual, forgettable, and the agent
  cannot discover the value either.
- **Time-window heuristic** ("anything logged in the last 30 minutes counts"). Wrong across
  parallel sessions, and it silently credits one session's work to another.
- **Gate on "any log ever".** Defeats the point after the first row exists.

## Consequences

- The gate is accurate per session, so enforce mode is safe to turn on.
- A stale `current-session` is possible if `SessionStart` never ran (hooks not wired). The
  fallback to `default` keeps the gate functional rather than failing closed.
- `SessionStart` also uses its payload's `source` to auto-resume after `clear`/`compact`,
  which is what makes a cleared context genuinely free.

## Evidence

Found only by wiring the hooks into a real settings file and watching the mismatch — no
unit test would have caught it, because both halves were individually correct. Now covered:
`SessionStart records the session id for the CLI`, `CLI marks the session the hook
recorded`, `gate passes that session even in enforce mode`.
