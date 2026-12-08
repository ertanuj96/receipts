#!/usr/bin/env bash
# receipts SessionStart hook — recall before re-deriving.
#
# Injects a short map of what already exists so the agent searches the ledger
# instead of rediscovering a dead end. Deliberately tiny: a map, not the data.
set -uo pipefail

RHOME="${RECEIPTS_HOME:-$HOME/.receipts}"
LEDGER="$RHOME/ledger"
TOOLS="$RHOME/tools"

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
exit 0
