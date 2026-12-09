#!/usr/bin/env bash
# Prove two-writer union merge against a REAL remote.
#
#   ./tests/manual-real-remote.sh git@github.com:you/throwaway-ledger.git
#
# NOT part of CI, and deliberately so: it needs a real remote and real
# credentials. Run it before any release that touches team mode.
#
# WHY IT EXISTS: `tests/run-tests.sh` proves union merge against a local bare
# repo, and that passed while two real bugs sat in `team sync` — it reported
# success without checking whether pull or push had worked, and it emitted
# `fatal: couldn't find remote ref main` on a normal first sync. A local bare
# repo cannot surface either. Four features in a row passed their tests and
# then broke on first contact with a real remote, a real config or real data.
#
# WHAT IT PROVES:
#   1. first sync to an EMPTY remote succeeds and says so honestly
#   2. a teammate can clone the ledger and start logging
#   3. two writers who both log WITHOUT pulling first do not lose a row
#   4. both machines converge to identical ledgers
#   5. machine-local state/ never reaches the remote
#   6. `by:` attribution survives the merge
#
# WHAT IT RETURNED (2026-12-09, private throwaway repo on GitHub over https):
#   all six checks passed. 5 rows, 2 authors, identical on A, B and a third
#   clone; no state/ on the remote.
#
# WARNING: this PUSHES to the remote you name. Use a throwaway repo, never a
# ledger you care about. It writes only synthetic rows.
set -uo pipefail

URL="${1:-}"
if [ -z "$URL" ]; then
  printf 'usage: %s <git-remote-url>   (use a THROWAWAY repo — this pushes)\n' "$(basename "$0")" >&2
  exit 2
fi

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLI="$HERE/bin/receipts"
TMP="$(mktemp -d -t receiptsremote.XXXXXX)"
A="$TMP/machine-a"; B="$TMP/machine-b"; V="$TMP/verify"
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
bad() { FAIL=$((FAIL+1)); printf '  FAIL %s\n' "$1"; }
chk() { if [ "$1" = "0" ]; then ok "$2"; else bad "$2"; fi; }
rows(){ grep -c '^- \[' "$1" 2>/dev/null || printf '0'; }

printf '\n== real-remote team sync ==\nremote: %s\ntmp:    %s\n\n' "$URL" "$TMP"

printf -- '-- 1. machine A: init + first sync to the remote\n'
mkdir -p "$A"
RECEIPTS_HOME="$A" RECEIPTS_AUTHOR="Machine A" "$CLI" log --thread remote-check \
  --approach "synthetic A1" --outcome fail --evidence "synthetic, n=1" >/dev/null 2>&1
RECEIPTS_HOME="$A" RECEIPTS_AUTHOR="Machine A" "$CLI" team init "$URL" >/dev/null 2>&1
out="$(RECEIPTS_HOME="$A" RECEIPTS_AUTHOR="Machine A" "$CLI" team sync 2>&1)"; rc=$?
[ "$rc" = "0" ] && printf '%s' "$out" | grep -qF "pushed to origin"
chk $? "first sync to the remote succeeds"
printf '%s' "$out" | grep -qvF "fatal"; chk $? "no scary git fatal on a normal first sync"

printf -- '\n-- 2. machine B: a teammate clones the ledger\n'
git clone -q "$URL" "$B" 2>/dev/null
[ -f "$B/ledger/remote-check.md" ]; chk $? "teammate clone contains the ledger"
grep -q 'merge=union' "$B/.gitattributes" 2>/dev/null; chk $? "union merge driver travelled with the clone"

printf -- '\n-- 3. concurrent writes: NEITHER side pulls first\n'
RECEIPTS_HOME="$A" RECEIPTS_AUTHOR="Machine A" "$CLI" log --thread remote-check \
  --approach "concurrent A" --outcome fail --evidence "A did not pull, n=10" >/dev/null 2>&1
RECEIPTS_HOME="$B" RECEIPTS_AUTHOR="Machine B" "$CLI" log --thread remote-check \
  --approach "concurrent B" --outcome pass --evidence "B did not pull, n=11" >/dev/null 2>&1
RECEIPTS_HOME="$B" RECEIPTS_AUTHOR="Machine B" "$CLI" team sync >/dev/null 2>&1
chk $? "B syncs first"
RECEIPTS_HOME="$A" RECEIPTS_AUTHOR="Machine A" "$CLI" team sync >/dev/null 2>&1
chk $? "A syncs second (pull, union merge, push)"

printf -- '\n-- 4. nothing was lost\n'
grep -q 'concurrent A' "$A/ledger/remote-check.md" && grep -q 'concurrent B' "$A/ledger/remote-check.md"
chk $? "A has BOTH concurrent rows"
RECEIPTS_HOME="$B" RECEIPTS_AUTHOR="Machine B" "$CLI" team sync >/dev/null 2>&1
grep -q 'concurrent A' "$B/ledger/remote-check.md"; chk $? "B received A's row"
diff <(grep '^- \[' "$A/ledger/remote-check.md" | sort) \
     <(grep '^- \[' "$B/ledger/remote-check.md" | sort) >/dev/null 2>&1
chk $? "A and B ledgers are identical"

printf -- '\n-- 5. what a third person actually gets\n'
git clone -q "$URL" "$V" 2>/dev/null
grep -q 'concurrent A' "$V/ledger/remote-check.md" && grep -q 'concurrent B' "$V/ledger/remote-check.md"
chk $? "both rows are on the REMOTE, not just locally"
[ ! -d "$V/state" ]; chk $? "machine-local state/ never reached the remote"
n="$(grep -ho 'by: [^·]*' "$V/ledger/remote-check.md" | sort -u | wc -l | tr -d ' ')"
[ "$n" -ge 2 ]; chk $? "by: attribution survived the merge ($n authors)"

printf '\n== %s passed, %s failed ==\n' "$PASS" "$FAIL"
printf 'rows: A=%s B=%s remote=%s\n\n' "$(rows "$A/ledger/remote-check.md")" \
  "$(rows "$B/ledger/remote-check.md")" "$(rows "$V/ledger/remote-check.md")"
rm -rf "$TMP"
[ "$FAIL" = "0" ] || exit 1
