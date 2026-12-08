#!/usr/bin/env bash
# receipts installer — prints every path it touches, and can undo all of it.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RHOME="${RECEIPTS_HOME:-$HOME/.receipts}"
BINDIR="${RECEIPTS_BIN:-$HOME/.local/bin}"
SKILLDIR="$HOME/.claude/skills/receipts"
SETTINGS="$HOME/.claude/settings.json"

say()  { printf '  %s\n' "$*"; }
head_(){ printf '\n%s\n' "$*"; }

uninstall() {
  head_ "receipts: uninstalling"
  if [ -L "$BINDIR/receipts" ] || [ -f "$BINDIR/receipts" ]; then
    rm -f "$BINDIR/receipts" && say "removed  $BINDIR/receipts"
  fi
  if [ -d "$SKILLDIR" ]; then
    rm -rf "$SKILLDIR" && say "removed  $SKILLDIR"
  fi
  if [ -f "$SETTINGS.bak-receipts" ]; then
    say "a settings backup exists: $SETTINGS.bak-receipts"
    say "restore it yourself if you added the hooks:  mv '$SETTINGS.bak-receipts' '$SETTINGS'"
  fi
  head_ "Your knowledge base was NOT touched: $RHOME"
  say "delete it yourself if you really want it gone."
  exit 0
}

[ "${1:-}" = "--uninstall" ] && uninstall

head_ "receipts: installing"

mkdir -p "$RHOME/ledger" "$RHOME/tools" "$RHOME/state"
say "created  $RHOME/{ledger,tools,state}"

mkdir -p "$BINDIR"
chmod +x "$HERE/bin/receipts" "$HERE/hooks/"*.sh 2>/dev/null || true
ln -sf "$HERE/bin/receipts" "$BINDIR/receipts"
say "linked   $BINDIR/receipts -> $HERE/bin/receipts"

mkdir -p "$(dirname "$SKILLDIR")"
cp -R "$HERE/skills/receipts/." "$SKILLDIR/"
say "copied   $SKILLDIR  (Claude Code skill)"

# Seed the examples so `receipts search` has something to show on first run.
if [ -z "$(ls -A "$RHOME/ledger" 2>/dev/null)" ]; then
  cp "$HERE/examples/ledger/"*.md "$RHOME/ledger/" 2>/dev/null || true
  say "seeded   example thread(s) into $RHOME/ledger"
fi

case ":$PATH:" in
  *":$BINDIR:"*) : ;;
  *) head_ "NOTE: $BINDIR is not on your PATH. Add it:"
     say "echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.zshrc" ;;
esac

head_ "Hooks (optional, and NOT auto-installed — you decide)"
cat <<EOF
Add to $SETTINGS to turn on recall-at-start and the Stop gate.
Back it up first:  cp '$SETTINGS' '$SETTINGS.bak-receipts'

{
  "hooks": {
    "SessionStart": [
      { "hooks": [ { "type": "command", "command": "$HERE/hooks/session-start-recall.sh" } ] }
    ],
    "Stop": [
      { "hooks": [ { "type": "command", "command": "$HERE/hooks/stop-gate.sh" } ] }
    ]
  }
}
EOF

head_ "Done. The gate is OBSERVE-ONLY until you opt in:"
say "export RECEIPTS_ENFORCE=1   # only when you're ready for a real gate"
head_ "Try it:"
say "receipts doctor"
say 'receipts search "pool size"'
printf '\nUndo everything:  %s --uninstall\n\n' "$HERE/install.sh"
