#!/usr/bin/env bash
# receipts SessionStart hook — recall before re-deriving.
#
# Two jobs:
#   1. Inject a short map of what already exists, so the agent searches the ledger
#      instead of rediscovering a dead end. Deliberately tiny: a map, not the data.
#   2. Record this session's id, so a later `receipts log` and the Stop gate agree
#      on which session they are talking about. The CLI cannot see the hook payload,
#      so without this handoff the gate nags a session that actually did log.
set -uo pipefail

RHOME="${RECEIPTS_HOME:-$HOME/.receipts}"
LEDGER="$RHOME/ledger"
TOOLS="$RHOME/tools"
STATE="$RHOME/state"
mkdir -p "$STATE" 2>/dev/null || true

payload="$(cat 2>/dev/null || true)"
sid="$(printf '%s' "$payload" \
  | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)"
[ -n "$sid" ] && printf '%s\n' "$sid" > "$STATE/current-session"

# A fresh window on an effort that is already underway: hand back the thread.
src="$(printf '%s' "$payload" \
  | sed -n 's/.*"source"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)"

printf '📜 receipts — check what was already tried BEFORE re-deriving:\n'
printf '   receipts search "<keyword>"      · prior attempts + outcomes\n'
printf '   receipts tool search "<keyword>" · a script may already exist\n'

if [ -d "$LEDGER" ]; then
  n="$(ls -1 "$LEDGER"/*.md 2>/dev/null | wc -l | tr -d ' ')"
  t="$(ls -1d "$TOOLS"/*/ 2>/dev/null | wc -l | tr -d ' ')"
  printf '   on disk: %s thread(s), %s tool(s)\n' "${n:-0}" "${t:-0}"
  if [ "${n:-0}" != "0" ]; then
    printf '   recent threads:\n'
    ls -t "$LEDGER"/*.md 2>/dev/null | head -5 | while IFS= read -r f; do
      printf '     · %s\n' "$(basename "$f" .md)"
    done
  fi
fi

# After /clear or a compaction the window is empty but the work is not finished.
case "$src" in
  clear|compact|resume)
    printf '\n-- context was %s; resuming from disk (the write already happened):\n' "$src"
    if command -v receipts >/dev/null 2>&1; then
      receipts resume 2>/dev/null | sed 's/^/   /'
    elif [ -x "$(dirname "${BASH_SOURCE[0]}")/../bin/receipts" ]; then
      "$(dirname "${BASH_SOURCE[0]}")/../bin/receipts" resume 2>/dev/null | sed 's/^/   /'
    fi
    ;;
esac
exit 0
