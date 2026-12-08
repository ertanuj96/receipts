#!/usr/bin/env bash
# receipts installer — self-contained, additive, and reversible.
#
#   ./install.sh                 install + wire the Claude Code hooks
#   ./install.sh --no-hooks      install, leave settings.json alone
#   ./install.sh --uninstall     remove everything it added (keeps your ledger)
#
# It prints every path it touches. It NEVER rewrites your hooks block wholesale:
# your existing hooks are preserved and receipts' entries are appended. Running it
# twice is a no-op. --uninstall surgically removes only receipts' own entries.
#
# The gate it installs is OBSERVE-ONLY until you set RECEIPTS_ENFORCE=1, so wiring
# the hooks cannot block any work you are already doing.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RHOME="${RECEIPTS_HOME:-$HOME/.receipts}"
BINDIR="${RECEIPTS_BIN:-$HOME/.local/bin}"
SKILLDIR="${RECEIPTS_SKILLDIR:-$HOME/.claude/skills/receipts}"
SETTINGS="${RECEIPTS_SETTINGS:-$HOME/.claude/settings.json}"
HOOKDIR="$HERE/hooks"

WITH_HOOKS=1
MODE="install"
for a in "$@"; do
  case "$a" in
    --no-hooks)  WITH_HOOKS=0 ;;
    --uninstall) MODE="uninstall" ;;
    -h|--help)   sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) printf 'install: unknown option %s\n' "$a" >&2; exit 2 ;;
  esac
done

say()   { printf '  %s\n' "$*"; }
head_() { printf '\n%s\n' "$*"; }

hook_cmds() { printf '%s\n%s\n' "$HOOKDIR/session-start-recall.sh" "$HOOKDIR/stop-gate.sh"; }

# --------------------------------------------------------------- hook wiring
# Additive by construction: jq appends to the existing arrays and skips a command
# that is already wired. A missing jq means we print instructions rather than
# hand-editing JSON with sed, which is how people lose their config.
hooks_wire() {
  if ! command -v jq >/dev/null 2>&1; then
    head_ "Hooks NOT wired: jq is not installed"
    say "install jq (brew install jq / apt install jq) and re-run ./install.sh,"
    say "or add these two commands yourself under .hooks in $SETTINGS:"
    hook_cmds | sed 's/^/    /'
    return 0
  fi

  mkdir -p "$(dirname "$SETTINGS")"
  [ -f "$SETTINGS" ] || printf '{}\n' > "$SETTINGS"

  if ! jq -e . "$SETTINGS" >/dev/null 2>&1; then
    head_ "Hooks NOT wired: $SETTINGS is not valid JSON"
    say "refusing to touch it. Fix the file and re-run."
    return 0
  fi

  before="$(jq -r '[(.hooks // {})[] | .[]? | (.hooks // [])[]?] | length' "$SETTINGS")"
  bak="$SETTINGS.bak-receipts-$(date +%Y%m%dT%H%M%S)"
  cp "$SETTINGS" "$bak"

  tmp="$(mktemp)"
  if jq --arg ss "$HOOKDIR/session-start-recall.sh" \
        --arg st "$HOOKDIR/stop-gate.sh" '
    .hooks = (.hooks // {}) |
    .hooks.SessionStart = ((.hooks.SessionStart // [])
      | if any(.[]; (.hooks // [])[]?.command == $ss) then .
        else . + [{hooks:[{type:"command", command:$ss}]}] end) |
    .hooks.Stop = ((.hooks.Stop // [])
      | if any(.[]; (.hooks // [])[]?.command == $st) then .
        else . + [{hooks:[{type:"command", command:$st}]}] end)
  ' "$SETTINGS" > "$tmp" 2>/dev/null && jq -e . "$tmp" >/dev/null 2>&1; then
    mv "$tmp" "$SETTINGS"
  else
    rm -f "$tmp"
    head_ "Hooks NOT wired: the merge failed"
    say "$SETTINGS is untouched; a backup is at $bak"
    return 0
  fi

  after="$(jq -r '[(.hooks // {})[] | .[]? | (.hooks // [])[]?] | length' "$SETTINGS")"
  added=$((after - before))
  head_ "Hooks wired into $SETTINGS"
  say "backup   $bak"
  say "hook commands: $before -> $after ($added added, $before preserved)"
  if [ "$added" = "0" ]; then say "already wired — nothing to do (this script is idempotent)"; fi
  hook_cmds | sed 's/^/  + /'
  say "the Stop gate is OBSERVE-ONLY; it cannot block you until you opt in"
}

hooks_unwire() {
  command -v jq >/dev/null 2>&1 || {
    head_ "Hooks NOT unwired: jq is not installed"
    say "remove the two $HOOKDIR/... commands from $SETTINGS by hand"
    return 0
  }
  [ -f "$SETTINGS" ] || return 0
  jq -e . "$SETTINGS" >/dev/null 2>&1 || { say "skipping $SETTINGS (not valid JSON)"; return 0; }

  before="$(jq -r '[(.hooks // {})[] | .[]? | (.hooks // [])[]?] | length' "$SETTINGS")"
  bak="$SETTINGS.bak-receipts-$(date +%Y%m%dT%H%M%S)"
  cp "$SETTINGS" "$bak"
  tmp="$(mktemp)"
  # Drop only OUR commands, then any entry left with no commands, then any
  # event left with no entries. Everyone else's hooks are untouched.
  if jq --arg dir "$HOOKDIR" '
    .hooks = ((.hooks // {}) | with_entries(
        .value |= ( map(.hooks = ((.hooks // []) | map(select(((.command // "") | contains($dir)) | not))))
                  | map(select((.hooks // []) | length > 0)) )
      ) | with_entries(select((.value | length) > 0)))
  ' "$SETTINGS" > "$tmp" 2>/dev/null && jq -e . "$tmp" >/dev/null 2>&1; then
    mv "$tmp" "$SETTINGS"
    after="$(jq -r '[(.hooks // {})[] | .[]? | (.hooks // [])[]?] | length' "$SETTINGS")"
    say "unwired  $SETTINGS ($((before - after)) removed, $after preserved)"
    say "backup   $bak"
  else
    rm -f "$tmp"; say "could not unwire $SETTINGS; it is untouched (backup $bak)"
  fi
}

# ------------------------------------------------------------------ uninstall
if [ "$MODE" = "uninstall" ]; then
  head_ "receipts: uninstalling"
  if [ -L "$BINDIR/receipts" ] || [ -f "$BINDIR/receipts" ]; then
    rm -f "$BINDIR/receipts" && say "removed  $BINDIR/receipts"
  fi
  [ -d "$SKILLDIR" ] && rm -rf "$SKILLDIR" && say "removed  $SKILLDIR"
  hooks_unwire
  head_ "Your knowledge base was NOT touched: $RHOME"
  say "delete it yourself if you really want it gone."
  printf '\n'
  exit 0
fi

# -------------------------------------------------------------------- install
head_ "receipts: installing"

mkdir -p "$RHOME/ledger" "$RHOME/tools" "$RHOME/state"
say "created  $RHOME/{ledger,tools,state}"

mkdir -p "$BINDIR"
chmod +x "$HERE/bin/receipts" "$HOOKDIR"/*.sh "$HERE/tests"/*.sh 2>/dev/null || true
ln -sf "$HERE/bin/receipts" "$BINDIR/receipts"
say "linked   $BINDIR/receipts -> $HERE/bin/receipts"

mkdir -p "$(dirname "$SKILLDIR")"
cp -R "$HERE/skills/receipts/." "$SKILLDIR/"
say "copied   $SKILLDIR  (Claude Code skill)"

if [ -z "$(ls -A "$RHOME/ledger" 2>/dev/null)" ]; then
  cp "$HERE/examples/ledger/"*.md "$RHOME/ledger/" 2>/dev/null || true
  say "seeded   example thread(s) into $RHOME/ledger"
fi

case ":$PATH:" in
  *":$BINDIR:"*) : ;;
  *) head_ "NOTE: $BINDIR is not on your PATH. Add it:"
     say "echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.zshrc" ;;
esac

if [ "$WITH_HOOKS" = "1" ]; then
  hooks_wire
else
  head_ "Hooks skipped (--no-hooks)"
  say "wire them later with: ./install.sh"
fi

head_ "Done. Try it:"
say "receipts doctor"
say 'receipts search "pool size"'
say "receipts resume"
head_ "Arm the gate only when you're ready:"
say "export RECEIPTS_ENFORCE=1"
printf '\nUndo everything:  %s --uninstall\n\n' "$HERE/install.sh"
