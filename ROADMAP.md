# Roadmap

`receipts` is the sharp edge of a larger private system, extracted deliberately small.
Everything under *Shipped* is covered by `./tests/run-tests.sh` — **63 assertions**, run on
macOS (bash 3.2) and Ubuntu (bash 5), deliberately with **no git identity** so a green local
run can't depend on the author's `~/.gitconfig`. Every decision below has an
[ADR](docs/adr/) recording why, and what lost.

## Shipped — v0.2

- **Outcome ledger** — `log` / `search` / `list` / `thread --section`. One row per attempt,
  `--evidence` required; markdown-first, so it stays greppable without the tool.
- **`resume`** — pick the newest `ACTIVE` thread back up after `/clear` or a compaction.
  This is what makes disposable context actually free.
- **`import`** — turn markdown notes you already have into a ledger. Classifies by heading,
  tags rows `imported`, and **never invents an outcome** it can't justify.
- **Team mode** — `team init` / `sync` / `status`. A shared ledger is a git repo with
  `ledger/*.md merge=union`, so concurrent appends from two people both survive instead of
  becoming a conflict. Warns if you drift off the default branch, where a ledger is
  invisible to everyone else. Rows carry `by: <author>`.
- **Secret redaction** — every string is scrubbed before it reaches disk (credentialed URIs,
  GitHub/GitLab/AWS/Google/Slack/OpenAI keys, JWTs, bearer headers, private keys, `*_TOKEN=`
  style assignments). Tests assert the secret is *absent from disk*, not that a regex fired.
- **Tool library** — `tool search` / `add` / `run` / `list`, with `--returned` required.
- **The gate** — Stop hook, observe-only by default, `RECEIPTS_ENFORCE=1` to arm, `skip` to
  excuse. Tested in both modes.
- **Recall** — SessionStart hook injecting a small map, not the data.
- **Claude Code skill** — the mandatory protocol.
- **Self-contained installer** — links the CLI, installs the skill, and **wires the Claude
  Code hooks itself**: additive (your existing hooks are preserved, not replaced),
  idempotent, backed up, and it refuses to touch invalid JSON. `--uninstall` surgically
  removes only receipts' entries. Tested against a settings file that already has another
  tool's hooks in it.
- **Session handoff** — `SessionStart` records the session id so the CLI and the Stop gate
  agree which session they're in. Without it the gate nags a session that *did* log, which
  is the fastest way for a gate to get itself switched off.
- **CI** — tests on macOS + Ubuntu, plus a clean-room scrub that fails the build on a real
  secret or an identifier from the private origin.

## Next

- **Duplicate-attempt detection** — warn at `log` time when a near-identical approach already
  has a `FAIL` row. The gate currently asks for a receipt; this would hand you the old one.
- **SQLite FTS index** — fast `search` past a few thousand rows. Markdown stays the source of
  truth; the index is derived and disposable.
- **`--since` / `--outcome` filters** on `search`, and a `--json` output for piping.
- **Staleness** — a `FAIL` from eight months ago against a service that has shipped since is
  weaker evidence than one from Tuesday. Surface the age, don't silently expire it.

## Later

- **Other agents** — Codex, Cursor, Gemini CLI, Copilot via rule files + MCP. The CLI is
  already agent-agnostic; only the hooks are Claude Code-specific today.
- **Windows** support.
- **`tool run` contracts** — explicit arg/env declarations, and refuse to run without them.

## Non-goals

- **Becoming a general memory layer.** Recall of codebase facts is well served by built-in
  agent memory and by claude-mem / ai-memory / agentmemory. `receipts` is for the thing none
  of them do: *what was tried, what happened, and the script that proved it.*
- **A server you have to run.** Plain files, greppable, no daemon.
- **Silent capture.** Everything written is something you can read, diff and delete.
- **Guessing.** If the tool can't justify an outcome from evidence, it records narrative and
  says so. A ledger that invents rows is worse than no ledger.
