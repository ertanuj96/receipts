#!/usr/bin/env bash
# scrub-check — fail if anything that should never be public is in the tree.
#
# This repo was extracted from a private system, so the clean-room rule is
# enforced mechanically rather than remembered.
#
#   ./tests/scrub-check.sh
#   SCRUB_TERMS="acme internal-repo you@work.example" ./tests/scrub-check.sh
#
# It scans every file that WOULD be published — tracked files plus new files that
# are not gitignored. Tracked-only was the first version and it was blind to new
# files, which is the normal state of whatever you are about to commit: an ADR
# containing a work email passed this check while sitting untracked.
# A gitignored local file is not a leak, and treating it as one makes the check
# cry wolf until people stop running it.
#
# tests/ is excluded from the SECRET scan (not the identifier scan): the test
# suite must contain deliberately fake credentials to prove redaction works.
#
# Private-origin terms are supplied by $SCRUB_TERMS or a gitignored .scrub-terms
# file, never hardcoded — writing your employer's name into a public file in
# order to grep for it IS the leak this check exists to prevent. That is not
# hypothetical: it was found by running this check against itself.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$HERE" || exit 2
SELF="tests/scrub-check.sh"
FIXTURES="tests"
RC=0; NCHECK=0; NCLEAN=0

ALL="$(mktemp -t scruball.XXXXXX)"
SEC="$(mktemp -t scrubsec.XXXXXX)"
trap 'rm -f "$ALL" "$SEC" "$ALL.tmp"' EXIT

if git rev-parse --git-dir >/dev/null 2>&1; then
  # --cached --others --exclude-standard == exactly what `git add -A && push` publishes
  git ls-files --cached --others --exclude-standard > "$ALL"
else
  find . -type f -not -path './.git/*' | sed 's|^\./||' > "$ALL"
fi
grep -v "^$SELF$" "$ALL" > "$ALL.tmp" 2>/dev/null; mv "$ALL.tmp" "$ALL"
grep -v "^$FIXTURES/" "$ALL" > "$SEC" 2>/dev/null || : > "$SEC"

scan() { # scan <label> <ere> <file-list>
  label="$1"; pat="$2"; list="$3"
  NCHECK=$((NCHECK+1))
  hits=""
  [ -s "$list" ] && hits="$(tr '\n' '\0' < "$list" | xargs -0 grep -EIHn -- "$pat" 2>/dev/null)"
  if [ -n "$hits" ]; then
    printf '  FAIL  %s\n' "$label" >&2
    printf '%s\n' "$hits" | head -6 | sed 's/^/          /' >&2
    RC=1
  else
    printf '  ok    %s\n' "$label"; NCLEAN=$((NCLEAN+1))
  fi
}

printf '\n== scrub check ==\n'
printf 'scanning %s file(s) that would be published (tracked + new, minus ignored)\n\n' \
  "$(wc -l < "$ALL" | tr -d ' ')"

printf -- '-- real secrets (tests/ excluded: synthetic fixtures)\n'
scan "no github/gitlab tokens"   '(gh[pousr]_[A-Za-z0-9]{16,}|glpat-[A-Za-z0-9_-]{15,})'      "$SEC"
scan "no aws keys"               '(AKIA|ASIA)[0-9A-Z]{12,}'                                   "$SEC"
scan "no google api keys"        'AIza[0-9A-Za-z_-]{30,}'                                     "$SEC"
scan "no openai/anthropic keys"  'sk-(ant-)?[A-Za-z0-9_-]{20,}'                               "$SEC"
scan "no slack tokens"           'xox[baprs]-[A-Za-z0-9-]{10,}'                               "$SEC"
scan "no jwts"                   'eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{4,}' "$SEC"
scan "no private keys"           '\-\-\-\-\-BEGIN[A-Z ]*PRIVATE KEY\-\-\-\-\-'                "$SEC"
scan "no credentialed URIs"      '(mongodb|postgres|postgresql|mysql|redis|amqp)://[^:/@ ]+:[^@ ]+@' "$SEC"

printf -- '\n-- identifiers that would reveal a private origin\n'
terms=""
if [ -f "$HERE/.scrub-terms" ]; then
  terms="$(grep -v '^[[:space:]]*#' "$HERE/.scrub-terms" 2>/dev/null | grep -v '^[[:space:]]*$' | tr '\n' ' ')"
fi
[ -n "${SCRUB_TERMS:-}" ] && terms="$terms ${SCRUB_TERMS}"
if [ -n "$(printf '%s' "$terms" | tr -d '[:space:]')" ]; then
  for t in $terms; do scan "no identifier: $t" "$t" "$ALL"; done
else
  printf '  --    no private-origin terms configured (set SCRUB_TERMS or .scrub-terms)\n'
fi
scan "no absolute home paths" '/Users/[A-Za-z0-9._-]+/(Documents|Desktop|Downloads)' "$ALL"

printf '\n'
if [ "$RC" = "0" ]; then
  printf '== scrub clean (%s/%s) ==\n' "$NCLEAN" "$NCHECK"
  printf 'NOTE: this checks file CONTENT only. Commit metadata leaks too:\n'
  printf "  git log --all --pretty='%%an <%%ae>' | sort -u\n\n"
else
  printf '== scrub FAILED (%s/%s clean) ==\n\n' "$NCLEAN" "$NCHECK"
fi
exit "$RC"
