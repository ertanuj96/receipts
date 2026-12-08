#!/usr/bin/env bash
# receipts Stop hook — the gate.
#
# Observe-only by default: it tells you what it WOULD have blocked.
# Set RECEIPTS_ENFORCE=1 to make it a real gate (exit 2 sends the agent back).
set -uo pipefail

RHOME="${RECEIPTS_HOME:-$HOME/.receipts}"
STATE="$RHOME/state"
mkdir -p "$STATE"

# Claude Code pipes the hook payload on stdin and closes it.
payload="$(cat 2>/dev/null || true)"
sid="$(printf '%s' "$payload" \
  | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)"
# Fall back to the id SessionStart recorded, then to the shared default, so the
# gate and the CLI cannot disagree about which session this is.
if [ -z "$sid" ] && [ -f "$STATE/current-session" ]; then
  sid="$(head -1 "$STATE/current-session" 2>/dev/null | tr -d '[:space:]')"
fi
[ -n "$sid" ] || sid="default"

# Already showed its receipts, or was explicitly excused.
[ -f "$STATE/logged.$sid" ] && exit 0
[ -f "$STATE/skip.$sid" ]   && exit 0

msg='receipts: nothing was logged this session.

Record the outcome before finishing — the evidence, not an adjective:
  receipts log --thread <thread> --approach "..." --outcome pass|fail --evidence "<number or log line>"

Registered a new reusable script? Add it:
  receipts tool add <file> --name <n> --returned "<what it actually returned>"

Genuinely trivial work?
  receipts skip --reason "..."'

if [ "${RECEIPTS_ENFORCE:-0}" = "1" ]; then
  printf '%s\n' "$msg" >&2
  exit 2
fi

printf '[receipts · observe mode] %s\n' "$msg" >&2
exit 0
