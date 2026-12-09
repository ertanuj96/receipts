#!/usr/bin/env bash
# The README clip, as a script — so the demo has receipts too.
#
# Every line below a prompt is the real CLI's own output. Nothing is typed in by
# hand and nothing is staged: the repeat in the second half is caught by the same
# code path a user gets, against a row this script logged seconds earlier. The
# SVG in the README is generated from this script's live output — re-run it and
# compare.
#
#   bash demo/demo.sh          # watch it
#   DEMO_SPEED=0 bash demo/demo.sh    # no pauses, just the text
#   ./demo/make-svg.sh         # -> demo/demo.svg, from this script's output
#
# It runs in a throwaway directory with a relative RECEIPTS_HOME, so it cannot
# touch your real ledger and the printed paths stay short. Deliberately kept to
# one scene and under 96 columns: a clip that scrolls or wraps is one nobody
# watches. The full tour lives in the README.
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLI="$HERE/bin/receipts"
[ -f "$CLI" ] || { printf 'demo: cannot find bin/receipts\n' >&2; exit 1; }

cd "$(mktemp -d -t receiptsdemo.XXXXXX)" || exit 1
export RECEIPTS_HOME=".receipts"
export RECEIPTS_AUTHOR="dev"
export RECEIPTS_SESSION="demo"
unset RECEIPTS_ENFORCE RECEIPTS_NO_REDACT

S="${DEMO_SPEED:-1}"
pause() { [ "$S" = "0" ] && return 0; sleep "$(awk -v a="$1" -v s="$S" 'BEGIN{printf "%.2f", a*s}')"; }

GREEN=$'\033[32m'; GREY=$'\033[90m'; OFF=$'\033[0m'

receipts() { bash "$CLI" "$@"; }

# One source of truth: the string shown IS the string run. Embedded
# backslash-newlines display as a wrapped command, and eval joins them.
run() {
  printf '%s$%s %s\n' "$GREEN" "$OFF" "$1"
  pause 0.7
  eval "$1"
  pause 1.8
}

note() { printf '\n%s# %s%s\n' "$GREY" "$1" "$OFF"; pause 1.6; }

printf '\033[2J\033[H'

note 'A session tries something, and writes down the number.'

run 'receipts log --thread db-pool --approach "pool size 64" \
     --outcome fail --evidence "p99 1.9s -> 3.4s, 12% timeouts"'

note 'Context gone — /clear, /compact, a new session. It reaches for it again.'

run 'receipts log --thread db-pool --approach "raise the pool to 64" \
     --outcome fail --evidence "p99 3.4s, 12% timeouts again"'

note 'Nobody searched. It said so anyway — and still recorded the row.'
pause 1.2
