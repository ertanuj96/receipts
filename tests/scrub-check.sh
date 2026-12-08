#!/usr/bin/env bash
# scrub-check — fail if anything that should never be public is in the tree.
#
# This repo was extracted from a private system, so the clean-room rule is
# enforced mechanically rather than remembered: no real secrets, and no
# identifiers from the private origin.
#
#   ./tests/scrub-check.sh
#
# tests/ is EXCLUDED from the secret scan on purpose: it contains deliberately
# fake credentials (ghp_AAAA..., SuperSecret123) used to prove redaction works.
# They are synthetic by construction — that is the point of the fixtures.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$HERE" || exit 2
RC=0

scan() { # scan <label> <ere> [extra-exclude-dir]
  label="$1"; pat="$2"; extra="${3:-}"
  args=(-rIn --exclude-dir=.git --exclude-dir=node_modules)
  [ -n "$extra" ] && args+=(--exclude-dir="$extra")
  if grep -E "${args[@]}" -- "$pat" . 2>/dev/null | grep -v '^\./tests/scrub-check.sh:'; then
    printf '  FAIL  %s\n' "$label" >&2
    RC=1
  else
    printf '  ok    %s\n' "$label"
  fi
}

printf '\n== scrub check ==\n\n'

printf -- '-- no real secrets (tests/ excluded: synthetic fixtures)\n'
scan "no github/gitlab tokens"   '(gh[pousr]_[A-Za-z0-9]{16,}|glpat-[A-Za-z0-9_-]{15,})' tests
scan "no aws keys"               '(AKIA|ASIA)[0-9A-Z]{12,}'                               tests
scan "no google api keys"        'AIza[0-9A-Za-z_-]{30,}'                                 tests
scan "no openai/anthropic keys"  'sk-(ant-)?[A-Za-z0-9_-]{20,}'                           tests
scan "no slack tokens"           'xox[baprs]-[A-Za-z0-9-]{10,}'                           tests
scan "no jwts"                   'eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{4,}' tests
scan "no private keys"           '-----BEGIN[A-Z ]*PRIVATE KEY-----'                      tests
scan "no credentialed URIs"      '(mongodb|postgres|postgresql|mysql|redis|amqp)://[^:/@ ]+:[^@ ]+@' tests

printf -- '\n-- no identifiers from the private origin\n'
scan "no employer identifiers"   '(commerceiq|ciq[_-]platform|bot-utils|OTR-Technologies)'
scan "no private project name"   '[Aa]kasha'
scan "no work email / handle"    '(tanuj\.s@|abd-tanujsharma)'
scan "no absolute home paths"    '/Users/[A-Za-z0-9._-]+/Documents'

printf '\n'
if [ "$RC" = "0" ]; then printf '== scrub clean ==\n\n'; else printf '== scrub FAILED ==\n\n'; fi
exit "$RC"
