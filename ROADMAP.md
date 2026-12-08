# Roadmap

`receipts` v0.1 is the sharp edge of a larger private system, extracted deliberately small.
What's here works; what's below is the order things get added.

## Shipped — v0.1
- **Outcome ledger** — `log` / `search` / `list` / `thread --section`, markdown-first, one row
  per attempt, `--evidence` required.
- **Tool library** — `tool search` / `add` / `run` / `list`, `--returned` required.
- **Gate** — Stop hook, observe-only by default, `RECEIPTS_ENFORCE=1` to arm, `skip` to excuse.
- **Recall** — SessionStart hook injecting a small map, not the data.
- **Claude Code skill** — the mandatory protocol.
- Reversible installer that prints every path it touches.

## Next
- **`resume`** — auto-resume the latest open thread after `/clear` or a compaction, so clearing
  context is genuinely free.
- **Structured index** — SQLite FTS beside the markdown for fast `search` at thousands of rows
  (markdown stays the source of truth; the index is derived and disposable).
- **`tool run` sandboxing** — run registered scripts with an explicit arg/env contract.
- **Duplicate-attempt detection** — warn at `log` time when a near-identical approach already
  has a `FAIL` row.

## Later
- **Other agents** — Codex, Cursor, Gemini CLI, Copilot via rule files + MCP. The CLI is already
  agent-agnostic; only the hooks are Claude Code-specific today.
- **Team mode** — a git-synced shared ledger. Design note: a ledger on a feature branch is
  invisible from every other branch, so the shared ledger must live on the default branch.
- **Windows** support.
- **Redaction tests** — a test suite proving secrets never reach disk.

## Non-goals
- **Becoming a general memory layer.** Recall of codebase facts is well served by built-in agent
  memory and by claude-mem / ai-memory / agentmemory. `receipts` is for the thing none of them
  do: *what was tried, what happened, and the script that proved it.*
- **A server you have to run.** Plain files, greppable, no daemon required.
- **Silent capture.** Everything written is something you can read, diff and delete.
