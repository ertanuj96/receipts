#!/usr/bin/env bash
# receipts test suite — runs against a throwaway RECEIPTS_HOME, never your real one.
#
#   ./tests/run-tests.sh
#
# Covers: required-evidence gate, log/search/list/thread, resume, import,
# secret redaction (asserts the secret is NOT on disk), tool add/run, the Stop
# gate in both observe and enforce mode, and a full team sync round-trip against
# a local bare repo (no network needed).
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLI="$HERE/bin/receipts"
TMP="$(mktemp -d -t receiptstests.XXXXXX)"
export RECEIPTS_HOME="$TMP/home"
export RECEIPTS_SESSION="testsession"
export RECEIPTS_AUTHOR="Test Runner"
unset RECEIPTS_ENFORCE RECEIPTS_NO_REDACT

PASS=0; FAIL=0
ok()   { PASS=$((PASS+1)); printf '  \033[32mok\033[0m   %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf '  \033[31mFAIL\033[0m %s\n' "$1"; [ -n "${2:-}" ] && printf '         %s\n' "$2"; }
check(){ if [ "$1" = "0" ]; then ok "$2"; else bad "$2" "${3:-}"; fi; }

# -F matters: an assertion like "- [PASS]" is a FIXED string, not a regex.
# As a BRE, [PASS] is a character class and silently matches the wrong thing.
contains() { printf '%s' "$1" | grep -qF -- "$2"; }

printf '\n== receipts test suite ==\n'
printf 'bash %s · home %s\n\n' "${BASH_VERSION%%(*}" "$RECEIPTS_HOME"

# ----------------------------------------------------------------- evidence gate
printf -- '-- the evidence gate\n'
out="$("$CLI" log --thread t1 --approach a --outcome fail 2>&1)"; rc=$?
[ "$rc" = "2" ] && contains "$out" "evidence is required"; check $? "log without --evidence exits 2"

out="$("$CLI" log --thread t1 --approach a --outcome maybe --evidence e 2>&1)"; rc=$?
[ "$rc" = "2" ]; check $? "log rejects an outcome that is not pass/fail"

out="$("$CLI" tool add "$CLI" --name x 2>&1)"; rc=$?
[ "$rc" = "2" ] && contains "$out" "returned is required"; check $? "tool add without --returned exits 2"

# ------------------------------------------------------------------ log + query
printf -- '\n-- log, search, list, thread\n'
"$CLI" log --thread db-pool --approach "pool size 64" --outcome fail \
  --evidence "p99 1.9s -> 3.4s, 12% timeouts" --tags perf >/dev/null 2>&1
check $? "log writes a FAIL row"

"$CLI" log --thread db-pool --approach "stmt cache 512" --outcome pass \
  --evidence "p99 -> 1.1s, 0 timeouts 2h" >/dev/null 2>&1
check $? "log writes a PASS row"

out="$("$CLI" search "pool size" 2>&1)"
contains "$out" "You already tried this"; check $? "search reports a prior attempt in the README's words"
contains "$out" "12% timeouts";          check $? "search shows the evidence"

out="$("$CLI" search "nothing-like-this-exists" 2>&1)"
contains "$out" "new ground"; check $? "search miss says it is new ground"

out="$("$CLI" list 2>&1)"
contains "$out" "pass:1" && contains "$out" "fail:1"; check $? "list counts pass and fail"

out="$("$CLI" thread db-pool --section "Attempts" 2>&1)"
contains "$out" "Attempts (ledger)" && ! contains "$out" "## Scope"
check $? "thread --section returns only that section"

out="$("$CLI" thread db-pool 2>&1)"
contains "$out" "by: Test Runner"; check $? "rows carry an author"

# ----------------------------------------------------------------------- resume
printf -- '\n-- resume\n'
out="$("$CLI" resume 2>&1)"
contains "$out" "resuming thread: db-pool"; check $? "resume picks the active thread"
contains "$out" "last attempts"; check $? "resume shows recent attempts"

out="$("$CLI" resume no-such-thread 2>&1)"; rc=$?
[ "$rc" = "2" ]; check $? "resume on a missing thread exits 2"

# -------------------------------------------------------------------- redaction
printf -- '\n-- secret redaction (the important one)\n'
SECRET="ghp_AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
URI="mongodb://admin:SuperSecret123@db.internal:27017/orders"
JWT="eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dBjftJeZ4CVPmB92K27uhbUJU1p1r_wW1gFWFOEjXk"
"$CLI" log --thread leaky --approach "connect with $URI" --outcome fail \
  --evidence "auth failed, token $SECRET, jwt $JWT" >/dev/null 2>&1

if grep -rq "$SECRET" "$RECEIPTS_HOME" 2>/dev/null; then
  bad "github token never reaches disk" "found $SECRET in $RECEIPTS_HOME"
else ok "github token never reaches disk"; fi

if grep -rq "SuperSecret123" "$RECEIPTS_HOME" 2>/dev/null; then
  bad "credentialed URI password never reaches disk" "found SuperSecret123"
else ok "credentialed URI password never reaches disk"; fi

if grep -rq "dBjftJeZ4CVPmB92K27uhbUJU1p1r_wW1gFWFOEjXk" "$RECEIPTS_HOME" 2>/dev/null; then
  bad "jwt never reaches disk" "found the jwt signature"
else ok "jwt never reaches disk"; fi

grep -rq "REDACTED" "$RECEIPTS_HOME/ledger" 2>/dev/null
check $? "a redaction marker is written in its place"

out="$("$CLI" log --thread leaky2 --approach "env" --outcome fail --evidence 'AWS_SECRET_ACCESS_KEY=abcd1234efgh' 2>&1)"
if grep -rq "abcd1234efgh" "$RECEIPTS_HOME" 2>/dev/null; then
  bad "KEY=VALUE secrets are redacted" "found abcd1234efgh"
else ok "KEY=VALUE secrets are redacted"; fi

# ------------------------------------------------------------------------- tool
printf -- '\n-- tool library\n'
printf '#!/usr/bin/env bash\nprintf "4812\\n"\n' > "$TMP/probe.sh"; chmod +x "$TMP/probe.sh"
"$CLI" tool add "$TMP/probe.sh" --name dupe-audit --desc "count duplicate orders" \
  --usage "dupe-audit <coll>" --returned "4,812 dupes in orders" >/dev/null 2>&1
check $? "tool add registers a script"

out="$("$CLI" tool search "duplicate" 2>&1)"
contains "$out" "dupe-audit" && contains "$out" "4,812"; check $? "tool search finds it with what it returned"

out="$("$CLI" tool run dupe-audit 2>&1)"
contains "$out" "4812"; check $? "tool run executes the registered script"

out="$("$CLI" tool search "no-such-tool-xyz" 2>&1)"
contains "$out" "safe to write one"; check $? "tool search miss says it is safe to write one"

# ----------------------------------------------------------------------- import
printf -- '\n-- import existing notes\n'
mkdir -p "$TMP/notes"
cat > "$TMP/notes/currys-antibot.md" <<'EOF'
# currys-antibot

## Scope
Getting past the challenge on the listing pages.

## What's PROVEN working
- real Chrome with the stock profile gets through consistently, 40/40 over an hour

## Dead ends already ruled out
- httpx with rotated UA, blocked every time with a 403 interstitial
- headless chrome with the stealth patch, challenge still served on 18/20

## Key findings
- the challenge only appears after the third request in a session
EOF

# Heading classifier: a wrong PASS is the worst thing this tool can do, so these
# are the exact real-world headings that the first version got backwards. Audited
# against 4,089 headings from a 202-file production KB: 47 false passes, now 0.
printf -- '   classifier (negation must never read as a win):\n'
for pair in \
  "narrative|## Not verified live" \
  "narrative|### Still NOT verified" \
  "narrative|### NOT yet proven (needs more traffic)" \
  "narrative|## Conad NOT working after the re-login: HTTP 406" \
  "narrative|## 3. What's PROVEN working (local, not prod)" \
  "narrative|## What's PROVEN (do NOT re-derive any of this)" \
  "pass|## 3. What's PROVEN working" \
  "pass|## Known-good configuration" \
  "fail|## Dead ends already ruled out" \
  "fail|## What failed" \
  "narrative|## 5. Key findings" \
  "narrative|## Scope"; do
  want="${pair%%|*}"; head="${pair#*|}"
  got="$("$CLI" import --classify "$head" 2>&1)"
  [ "$got" = "$want" ]; check $? "$want <- $head"
done

out="$("$CLI" import "$TMP/notes" --dry-run 2>&1)"
contains "$out" "DRY RUN" && contains "$out" "3 row"; check $? "import --dry-run counts rows without writing"
[ ! -f "$RECEIPTS_HOME/ledger/currys-antibot.md" ]; check $? "import --dry-run writes nothing"

out="$("$CLI" import "$TMP/notes" 2>&1)"
contains "$out" "imported 1 file"; check $? "import creates the thread"

body="$("$CLI" thread currys-antibot 2>&1)"
contains "$body" "- [PASS]" && contains "$body" "real Chrome"; check $? "a PASS heading yields a PASS row"
contains "$body" "- [FAIL]" && contains "$body" "httpx";       check $? "a dead-end heading yields FAIL rows"
contains "$body" "tags: imported";                              check $? "imported rows are tagged as second-hand"
contains "$body" "Imported from currys-antibot.md";             check $? "provenance is recorded"
! contains "$body" "only appears after the third request";      check $? "an ambiguous heading is NOT guessed into a row"

# ------------------------------------------------------------------- stop gate
printf -- '\n-- the Stop gate\n'
GATE="$HERE/hooks/stop-gate.sh"
payload='{"session_id":"gatetest","hook_event_name":"Stop"}'

rm -f "$RECEIPTS_HOME/state/logged.gatetest" "$RECEIPTS_HOME/state/skip.gatetest"
out="$(printf '%s' "$payload" | "$GATE" 2>&1)"; rc=$?
[ "$rc" = "0" ] && contains "$out" "observe mode"; check $? "unlogged session: observe mode warns but allows (exit 0)"

out="$(printf '%s' "$payload" | RECEIPTS_ENFORCE=1 "$GATE" 2>&1)"; rc=$?
[ "$rc" = "2" ] && contains "$out" "nothing was logged"; check $? "unlogged session: enforce mode BLOCKS (exit 2)"

RECEIPTS_SESSION=gatetest "$CLI" log --thread gated --approach a --outcome pass --evidence "n=1" >/dev/null 2>&1
out="$(printf '%s' "$payload" | RECEIPTS_ENFORCE=1 "$GATE" 2>&1)"; rc=$?
[ "$rc" = "0" ]; check $? "after logging: enforce mode lets the agent finish"

rm -f "$RECEIPTS_HOME/state/logged.gatetest"
RECEIPTS_SESSION=gatetest "$CLI" skip --reason "trivial" >/dev/null 2>&1
out="$(printf '%s' "$payload" | RECEIPTS_ENFORCE=1 "$GATE" 2>&1)"; rc=$?
[ "$rc" = "0" ]; check $? "skip --reason excuses the gate"

# --------------------------------------------------------------- session recall
printf -- '\n-- SessionStart recall hook\n'
out="$("$HERE/hooks/session-start-recall.sh" 2>&1)"; rc=$?
[ "$rc" = "0" ] && contains "$out" "receipts search"; check $? "recall hook prints the search hint and exits 0"
contains "$out" "thread(s)"; check $? "recall hook reports what is on disk"

# ------------------------------------------------------------------ team sync
printf -- '\n-- team mode (local bare repo, no network, NO git identity)\n'
# Reproduce a fresh CI runner / container: no global git identity at all. This is
# what turned CI red while passing locally — `git pull` could not create its merge
# commit, so the union merge silently did nothing. Never trust a green local run
# that depends on your own git config.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_MERGE_AUTOEDIT=no GIT_TERMINAL_PROMPT=0
# --initial-branch=main so the bare HEAD matches what `team init` pushes,
# otherwise a clone lands on an empty `master` and looks mysteriously broken.
git init -q --bare --initial-branch=main "$TMP/remote.git" 2>/dev/null
out="$("$CLI" team init "$TMP/remote.git" 2>&1)"
contains "$out" "merge=union"; check $? "team init sets a union merge driver for appends"
grep -q 'merge=union' "$RECEIPTS_HOME/.gitattributes"; check $? ".gitattributes is written"
grep -q '^state/' "$RECEIPTS_HOME/.gitignore";          check $? "machine-local state is gitignored"

out="$("$CLI" team sync 2>&1)"
contains "$out" "pushed to origin"; check $? "team sync pushes to the remote"
contains "$out" "first sync"; check $? "an empty remote is reported, not an error"

# A sync that cannot reach its remote must FAIL LOUDLY. The first version printed
# "synced with origin/main" and exited 0 even when the push had failed — found by
# pointing it at a real remote for the first time.
( export RECEIPTS_HOME="$TMP/badremote"; mkdir -p "$RECEIPTS_HOME"
  "$CLI" log --thread x --approach a --outcome pass --evidence "n=1" >/dev/null 2>&1
  "$CLI" team init "$TMP/does-not-exist.git" >/dev/null 2>&1
  out="$("$CLI" team sync 2>&1)"; rc=$?
  [ "$rc" != "0" ] && printf '%s' "$out" | grep -qF "PUSH FAILED" )
check $? "a sync that cannot reach its remote fails loudly, not silently"

out="$("$CLI" team status 2>&1)"
contains "$out" "shared ledger" && contains "$out" "Test Runner"; check $? "team status shows the remote and authors"

# second clone must see the rows, and state/ must NOT have travelled
git clone -q "$TMP/remote.git" "$TMP/clone" 2>/dev/null
grep -q "pool size 64" "$TMP/clone/ledger/db-pool.md" 2>/dev/null
check $? "a teammate's clone contains the ledger rows"
[ ! -d "$TMP/clone/state" ]; check $? "runtime state did not sync to the team repo"

# concurrent appends from two clones must BOTH survive the union merge
(
  cd "$TMP/clone" || exit 1
  printf -- '- [FAIL] 2026-12-09 · teammate approach · their evidence · by: Teammate\n' >> ledger/db-pool.md
  git -c user.name=Teammate -c user.email=t@e.com commit -aqm "teammate row" 2>/dev/null
  git push -q origin main 2>/dev/null
)
"$CLI" log --thread db-pool --approach "my later approach" --outcome pass --evidence "mine n=2" >/dev/null 2>&1
"$CLI" team sync >/dev/null 2>&1
body="$(cat "$RECEIPTS_HOME/ledger/db-pool.md")"
contains "$body" "teammate approach" && contains "$body" "my later approach"
check $? "union merge keeps BOTH sides of a concurrent append"

# The normal way to JOIN an existing team ledger is `team init <url>` on your own
# machine — which starts a fresh git history. Pulling then died with "refusing to
# merge unrelated histories" and the joiner was stuck with rows that never left
# their laptop. Found only against a real remote; reproducible here.
( export RECEIPTS_HOME="$TMP/joiner"
  mkdir -p "$RECEIPTS_HOME"
  "$CLI" log --thread joining --approach a --outcome pass --evidence "joiner n=1" >/dev/null 2>&1
  "$CLI" team init "$TMP/remote.git" >/dev/null 2>&1
  "$CLI" team sync >/dev/null 2>&1 || exit 1
  # kept its own thread AND received the team's
  [ -f "$RECEIPTS_HOME/ledger/joining.md" ] && [ -f "$RECEIPTS_HOME/ledger/db-pool.md" ] )
check $? "joining an existing ledger merges both histories, losing nothing"

out="$("$CLI" team init "$TMP/remote.git" 2>&1)"
contains "$out" "joining"; check $? "team init says the remote already has a ledger"

# ------------------------------------------------- installer wires hooks itself
printf -- '\n-- installer wires hooks additively (must never clobber)\n'
if ! command -v jq >/dev/null 2>&1; then
  printf '  --   skipped: jq not installed\n'
else
FAKE="$TMP/settings.json"
cat > "$FAKE" <<'JSON'
{
  "theme": "dark",
  "hooks": {
    "SessionStart": [ { "hooks": [ { "type": "command", "command": "/existing/recall.sh" } ] } ],
    "Stop": [ { "hooks": [ { "type": "command", "command": "/existing/guard.sh" } ] } ]
  }
}
JSON
export RECEIPTS_SETTINGS="$FAKE" RECEIPTS_BIN="$TMP/bin" RECEIPTS_SKILLDIR="$TMP/skill"

out="$("$HERE/install.sh" 2>&1)"
contains "$out" "Hooks wired"; check $? "install wires the hooks itself"
jq -e '.hooks.SessionStart | length == 2' "$FAKE" >/dev/null 2>&1; check $? "SessionStart gained exactly one entry"
jq -e '[.. | .command? // empty] | index("/existing/recall.sh") != null' "$FAKE" >/dev/null 2>&1
check $? "someone else's SessionStart hook survived"
jq -e '[.. | .command? // empty] | index("/existing/guard.sh") != null' "$FAKE" >/dev/null 2>&1
check $? "someone else's Stop hook survived"
jq -e '.theme == "dark"' "$FAKE" >/dev/null 2>&1; check $? "unrelated settings untouched"

out="$("$HERE/install.sh" 2>&1)"
contains "$out" "already wired"; check $? "running install twice is a no-op"
jq -e '.hooks.SessionStart | length == 2' "$FAKE" >/dev/null 2>&1; check $? "no duplicate entry on re-run"

out="$("$HERE/install.sh" --uninstall 2>&1)"
contains "$out" "unwired"; check $? "uninstall unwires the hooks"
jq -e '[.. | .command? // empty] | index("/existing/guard.sh") != null' "$FAKE" >/dev/null 2>&1
check $? "uninstall kept the OTHER tool's hook"
jq -e '[.. | .command? // empty] | map(select(test("receipts/hooks"))) | length == 0' "$FAKE" >/dev/null 2>&1
check $? "uninstall removed only receipts' own hooks"

printf 'not json at all' > "$TMP/bad.json"
out="$(RECEIPTS_SETTINGS="$TMP/bad.json" "$HERE/install.sh" 2>&1)"
contains "$out" "not valid JSON"; check $? "invalid settings.json is refused, not clobbered"
grep -q 'not json at all' "$TMP/bad.json"; check $? "invalid settings.json left byte-identical"

RECEIPTS_SETTINGS="$TMP/new/settings.json" "$HERE/install.sh" >/dev/null 2>&1
jq -e '.hooks.Stop | length == 1' "$TMP/new/settings.json" >/dev/null 2>&1
check $? "a missing settings.json is created and wired"

unset RECEIPTS_SETTINGS RECEIPTS_BIN RECEIPTS_SKILLDIR
fi

# --------------------------------------------- session handoff: CLI <-> gate
printf -- '\n-- session id handoff (gate must not nag a session that logged)\n'
rm -f "$RECEIPTS_HOME/state/"logged.* "$RECEIPTS_HOME/state/"skip.* 2>/dev/null
printf '%s' '{"session_id":"handoff123","source":"startup"}' | "$HERE/hooks/session-start-recall.sh" >/dev/null 2>&1
grep -q 'handoff123' "$RECEIPTS_HOME/state/current-session" 2>/dev/null
check $? "SessionStart records the session id for the CLI"

# CLI with no RECEIPTS_SESSION must pick that id up
( unset RECEIPTS_SESSION; "$CLI" log --thread handoff --approach a --outcome pass --evidence "n=1" >/dev/null 2>&1 )
[ -f "$RECEIPTS_HOME/state/logged.handoff123" ]; check $? "CLI marks the session the hook recorded"

out="$(printf '%s' '{"session_id":"handoff123"}' | RECEIPTS_ENFORCE=1 "$HERE/hooks/stop-gate.sh" 2>&1)"; rc=$?
[ "$rc" = "0" ]; check $? "gate passes that session even in enforce mode"

# ------------------------------------------ scrub gate must see NEW files too
printf -- '\n-- clean-room scrub sees files that are not yet tracked\n'
SG="$TMP/scrubrepo"
mkdir -p "$SG/tests"
cp "$HERE/tests/scrub-check.sh" "$SG/tests/scrub-check.sh"; chmod +x "$SG/tests/scrub-check.sh"
( cd "$SG" && git init -q -b main 2>/dev/null \
  && git add -A >/dev/null 2>&1 \
  && git -c user.name=t -c user.email=t@e.com commit -qm init >/dev/null 2>&1 )
# A brand-new file is the normal state of whatever you are about to commit. A
# tracked-files-only scan reported "clean" while an untracked ADR carried a work
# email, and an external scanner had to refuse the commit instead.
printf 'ACME_INTERNAL_CODENAME\n' > "$SG/leaky.md"
out="$(cd "$SG" && SCRUB_TERMS="ACME_INTERNAL_CODENAME" ./tests/scrub-check.sh 2>&1)"; rc=$?
[ "$rc" = "1" ] && contains "$out" "no identifier: ACME_INTERNAL_CODENAME"
check $? "an untracked file with a private term is caught"

printf 'leaky.md\n' > "$SG/.gitignore"
out="$(cd "$SG" && SCRUB_TERMS="ACME_INTERNAL_CODENAME" ./tests/scrub-check.sh 2>&1)"; rc=$?
[ "$rc" = "0" ]; check $? "a gitignored file is correctly NOT treated as a leak"

# ------------------------------------------------- the clip must stay true
# The README's animated clip is rendered from demo/demo.sh's live output. If the
# CLI's wording changes and nobody re-renders, the front page starts advertising
# output the tool no longer produces — the exact failure this project is about.
# demo/demo.txt is the committed transcript the SVG was built from; a fresh run
# has to still match it. Dates are normalised, since every row carries today's.
printf -- '\n-- the README clip still matches what the CLI prints\n'
if [ -f "$HERE/demo/demo.sh" ] && [ -f "$HERE/demo/demo.txt" ]; then
  norm() { sed -E $'s/\033\\[[0-9;]*[a-zA-Z]//g' | sed -E 's/[0-9]{4}-[0-9]{2}-[0-9]{2}/DATE/g; s/[[:space:]]+$//'; }
  ( DEMO_SPEED=0 bash "$HERE/demo/demo.sh" 2>&1 | norm ) > "$TMP/demo-fresh.txt"
  norm < "$HERE/demo/demo.txt" > "$TMP/demo-committed.txt"
  diff -q "$TMP/demo-fresh.txt" "$TMP/demo-committed.txt" >/dev/null 2>&1
  check $? "demo/demo.txt matches a fresh run (else: ./demo/make-svg.sh)" \
    "$(diff "$TMP/demo-committed.txt" "$TMP/demo-fresh.txt" 2>&1 | head -6)"

  contains "$(cat "$HERE/demo/demo.txt")" "REPEAT"
  check $? "the clip actually contains the repeat warning it advertises"

  if [ -f "$HERE/demo/demo.svg" ]; then
    # Rendered at opacity 1 with the animation hiding lines, never the reverse —
    # otherwise a reduced-motion reader or a static rasteriser sees a blank
    # terminal. Verified by rasterising with prefers-reduced-motion forced.
    grep -q 'prefers-reduced-motion' "$HERE/demo/demo.svg"
    check $? "the clip degrades to full text when animation is off"
  fi
else
  printf '  \033[33mskip\033[0m demo assets not present\n'
fi

# --------------------------------------------------- no phone-home, ever
# A closed-source team has to be able to prove where its ledger goes before it
# will put one sentence of internal evidence in it. "Trust the README" is not an
# answer, so the guarantee is asserted here: no hardcoded destination, no
# network-capable binary other than git, and no default remote to fall back to.
printf -- '\n-- nothing leaves the machine unless you name the destination\n'
SRC_FILES="$HERE/bin/receipts $HERE/install.sh $HERE/hooks/stop-gate.sh $HERE/hooks/session-start-recall.sh"

hits="$(grep -ohE 'https?://[A-Za-z0-9._/-]+' $SRC_FILES 2>/dev/null | sort -u || true)"
[ -z "$hits" ]; check $? "no hardcoded URL in any shipped script" "found: $hits"

hits="$(grep -ohE '\b(curl|wget|nc|netcat|telnet|scp|rsync|ssh)\b' $SRC_FILES 2>/dev/null | sort -u || true)"
[ -z "$hits" ]; check $? "no network binary is ever invoked (git is the only one, via -C \$RECEIPTS_HOME)" "found: $hits"

out="$("$CLI" team init 2>&1)"; rc=$?
[ "$rc" = "2" ] && contains "$out" "need a git remote URL"
check $? "team init refuses rather than defaulting to some remote of its own"

# A fresh home, so this asserts the real pre-init state rather than the shared one.
VHOME="$TMP/virgin"
out="$(RECEIPTS_HOME="$VHOME" "$CLI" team sync 2>&1)"; rc=$?
[ "$rc" = "2" ] && contains "$out" "not a shared ledger yet"
check $? "team sync refuses before a remote is named"

RECEIPTS_HOME="$VHOME" "$CLI" log --thread solo --approach "local only" --outcome pass \
  --evidence "no remote involved" >/dev/null 2>&1
[ ! -d "$VHOME/.git" ]; check $? "logging does not quietly turn the ledger into a git repo"

# ------------------------------------------------------------ repeat detection
# Order matters here: several of these assert "quiet", which only means anything
# while the ledger holds exactly the rows this block put there. The PASS row for
# the zeppelin thread is logged LAST on purpose — add it earlier and every
# following check becomes "Mixed" and passes for the wrong reason.
printf -- '\n-- repeat detection\n'
Z="zeppelin ballast valve 12"
out="$("$CLI" check "$Z" 2>&1)"; rc=$?
[ "$rc" = "0" ] && contains "$out" "new ground"; check $? "check says new ground before anything is logged"

"$CLI" log --thread dup-probe --approach "$Z" --outcome fail \
  --evidence "lift dropped 40% in 3 runs" >/dev/null 2>&1

out="$("$CLI" check "$Z" 2>&1)"; rc=$?
[ "$rc" = "3" ] && contains "$out" "FAILED before"; check $? "check exits 3 on an exact repeat of a failed approach"

out="$("$CLI" check "adjust the zeppelin ballast valve" 2>&1)"; rc=$?
[ "$rc" = "3" ]; check $? "check flags a reworded repeat, not just an identical string"

contains "$out" "differs:"; check $? "a partial match prints which words differ"

out="$(RECEIPTS_DUP_THRESHOLD=101 "$CLI" check "adjust the zeppelin ballast valve" 2>&1)"; rc=$?
[ "$rc" = "0" ]; check $? "RECEIPTS_DUP_THRESHOLD raises the bar"

# The number usually IS the experiment. Scoring "valve 40" as a repeat of
# "valve 12" would flag every step of a sweep as a duplicate of the last one,
# which is how a gate earns itself a --no-verify.
out="$("$CLI" check "zeppelin ballast valve 40" 2>&1)"; rc=$?
[ "$rc" = "0" ] && contains "$out" "new ground"; check $? "a different number is a different experiment, not a repeat"

out="$("$CLI" check "zeppelin hangar doors" 2>&1)"; rc=$?
[ "$rc" = "0" ]; check $? "one word in common is a coincidence, not a repeat"

out="$("$CLI" check "the a an of to" 2>&1)"; rc=$?
[ "$rc" = "0" ]; check $? "an approach of nothing but stopwords matches nothing"

out="$("$CLI" check 2>&1)"; rc=$?
[ "$rc" = "2" ]; check $? "check with no approach exits 2"

# The whole point: this fires without anyone remembering to search first.
err="$("$CLI" log --thread dup-probe --approach "$Z" --outcome fail \
  --evidence "same 40% drop, 2 runs" 2>&1 >/dev/null)"
contains "$err" "REPEAT"; check $? "log warns by itself when the approach was already tried"
contains "$err" "re-paid for a known dead end"; check $? "the log warning names what it cost"

sout="$("$CLI" log --thread dup-probe --approach "$Z" --outcome fail \
  --evidence "third run, 40% again" 2>/dev/null)"
contains "$sout" "recorded in" && ! contains "$sout" "REPEAT"
check $? "the warning goes to stderr and never pollutes stdout"

n="$(grep -c "$Z" "$RECEIPTS_HOME/ledger/dup-probe.md" 2>/dev/null)"; n="${n:-0}"
[ "$n" = "3" ]; check $? "a flagged repeat is still recorded — evidence is never refused"

err="$("$CLI" log --thread dup-probe --approach "$Z" --outcome pass \
  --evidence "lift held 6h after the seal fix" 2>&1 >/dev/null)"
contains "$err" "failed then and passes now"
check $? "a pass over a prior fail reads as a change, not a dead end"

"$CLI" log --thread dup-probe --approach "helium purity 99 sensor" --outcome pass \
  --evidence "lift held for 6h, 0 drift" >/dev/null 2>&1
out="$("$CLI" check "helium purity 99 sensor" 2>&1)"; rc=$?
[ "$rc" = "0" ] && contains "$out" "already WORKED"; check $? "check says reuse it when the match already passed"

# ---------------------------------------------------------------------- doctor
printf -- '\n-- doctor\n'
out="$("$CLI" doctor 2>&1)"
contains "$out" "redaction:   on"; check $? "doctor reports redaction is on"
contains "$out" "shared:      yes"; check $? "doctor reports the shared ledger"

# ----------------------------------------------------------------------- done
printf '\n== %s passed, %s failed ==\n\n' "$PASS" "$FAIL"
rm -rf "$TMP"
[ "$FAIL" = "0" ] || exit 1
