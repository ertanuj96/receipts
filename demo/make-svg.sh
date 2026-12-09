#!/usr/bin/env bash
# Build demo/demo.svg — the animated clip in the README — from the LIVE output of
# demo/demo.sh.
#
#   ./demo/make-svg.sh
#
# Why this instead of asciinema + svg-term:
#   * no network install step, so regenerating the clip cannot pull in a package
#     nobody read;
#   * no terminal session capture, so it cannot pick up anything that happened to
#     be on screen;
#   * awk only, matching the rest of the repo (ADR 0010) — nothing to install.
#
# The text is not editable by hand: it is whatever `demo/demo.sh` printed, with
# ANSI stripped, so a clip claiming output the CLI does not produce would mean
# the demo script itself is lying, which is checkable in one command. Colours are
# assigned by line shape here, not read from the capture.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$HERE" || exit 1

COLS="${DEMO_COLS:-92}"
OUT="demo/demo.svg"

TXT="$(mktemp -t receiptssvg.XXXXXX)"
trap 'rm -f "$TXT"' EXIT

DEMO_SPEED=0 bash demo/demo.sh 2>&1 \
  | sed -E $'s/\033\\[[0-9;]*[a-zA-Z]//g' \
  | sed -E 's/[[:space:]]+$//' > "$TXT"

# Refuse to publish a clip that does not contain the thing it is advertising.
grep -q 'REPEAT' "$TXT" || { printf 'make-svg: no REPEAT warning in the output — demo did not reach it\n' >&2; exit 1; }
grep -q 'recorded in' "$TXT" || { printf 'make-svg: the row was not recorded — the clip would misrepresent the tool\n' >&2; exit 1; }

# Keep the plain transcript beside the SVG. It is what the clip is rendered
# from, it shows up readably in a PR diff (an image does not), and the test
# suite diffs it against a fresh run so the clip cannot quietly drift out of
# step with what the CLI actually prints.
cp "$TXT" demo/demo.txt

widest="$(awk '{ if (length($0) > m) m = length($0) } END { print m+0 }' "$TXT")"
if [ "$widest" -gt "$COLS" ]; then
  printf 'make-svg: a line is %s columns, window is %s — it would wrap\n' "$widest" "$COLS" >&2
  exit 1
fi

awk -v cols="$COLS" '
function esc(s) { gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s); return s }
{ line[NR] = $0 }
END {
  cw = 7.8; lh = 19.5; fs = 13; pad = 20; bar = 30
  n = NR
  w = cols * cw + pad * 2
  h = bar + pad + n * lh + pad

  # When each line appears. Comments and prompts get room to be read; the output
  # that follows a command lands quickly, the way it does in a real terminal.
  t = 0.5
  for (i = 1; i <= n; i++) {
    s = line[i]
    if (s == "")                      t += 0.30
    else if (substr(s, 1, 1) == "#")  t += 1.30
    else if (substr(s, 1, 1) == "$")  t += 0.80
    else                              t += 0.16
    at[i] = t
  }
  total = t + 3.2

  printf "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%.0f\" height=\"%.0f\" viewBox=\"0 0 %.0f %.0f\" font-family=\"ui-monospace,SFMono-Regular,Menlo,Consolas,monospace\" font-size=\"%d\">\n", w, h, w, h, fs
  print "<style>"
  # white-space:pre on EVERY text node, not just the default class: SVG collapses
  # leading spaces otherwise, which flattened the indentation the warning uses to
  # show which row it matched.
  print "  text{white-space:pre}"
  print "  .w{fill:#0d1117}.b{fill:#161b22}.t{fill:#c9d1d9}"
  print "  .p{fill:#3fb950}.c{fill:#6e7681;font-style:italic}.f{fill:#f85149}"
  print "  .a{fill:#d29922}.d{fill:#58a6ff}.m{fill:#8b949e}"
  for (i = 1; i <= n; i++) {
    p = at[i] / total * 100
    q = p + 0.5; if (q > 99) q = 99
    printf "  @keyframes k%d{0%%,%.2f%%{opacity:0}%.2f%%,95%%{opacity:1}100%%{opacity:0}}\n", i, p, q
    printf "  .r%d{animation:k%d %.2fs linear infinite}\n", i, i, total
  }
  printf "  @keyframes blink{0%%,49%%{opacity:1}50%%,100%%{opacity:0}}\n"
  printf "  .cur{fill:#3fb950;animation:blink 1.1s step-end infinite}\n"
  # Every line defaults to opacity 1 and the keyframes hide it, never the other
  # way round. A renderer that parses the animation but never advances its clock
  # would otherwise show an empty terminal — which is what a README reader with
  # reduced motion, or a static rasteriser, would get. Here they get the whole
  # transcript at once instead.
  print "  @media (prefers-reduced-motion:reduce){*{animation:none!important}}"
  print "</style>"

  printf "<rect class=\"w\" width=\"%.0f\" height=\"%.0f\" rx=\"10\"/>\n", w, h
  printf "<rect class=\"b\" width=\"%.0f\" height=\"%d\" rx=\"10\"/>\n", w, bar
  printf "<rect class=\"b\" y=\"%d\" width=\"%.0f\" height=\"10\"/>\n", bar - 10, w
  print "<circle cx=\"20\" cy=\"15\" r=\"5\" fill=\"#ff5f57\"/><circle cx=\"38\" cy=\"15\" r=\"5\" fill=\"#febc2e\"/><circle cx=\"56\" cy=\"15\" r=\"5\" fill=\"#28c840\"/>"
  printf "<text class=\"m\" x=\"%.0f\" y=\"19\" text-anchor=\"middle\" font-size=\"11\">receipts</text>\n", w / 2

  for (i = 1; i <= n; i++) {
    s = line[i]
    if (s == "") continue
    y = bar + pad + i * lh - 5

    if (substr(s, 1, 2) == "$ ") {
      rest = esc(substr(s, 3))
      printf "<text class=\"r%d\" x=\"%d\" y=\"%.1f\"><tspan class=\"p\">$</tspan><tspan class=\"t\"> %s</tspan></text>\n", i, pad, y, rest
      continue
    }
    cls = "t"
    if (substr(s, 1, 1) == "#") cls = "c"
    else if (index(s, "REPEAT") > 0) cls = "a"
    else if (index(s, "re-paid") > 0 || index(s, "Next time:") > 0) cls = "a"
    else if (index(s, "[FAIL]") > 0) cls = "f"
    else if (index(s, "evidence:") > 0 || index(s, "differs:") > 0) cls = "d"
    else if (index(s, "recorded in") > 0) cls = "m"
    printf "<text class=\"%s r%d\" x=\"%d\" y=\"%.1f\">%s</text>\n", cls, i, pad, y, esc(s)
  }

  printf "<rect class=\"cur\" x=\"%d\" y=\"%.1f\" width=\"%.1f\" height=\"%.1f\"/>\n", pad, bar + pad + (n + 1) * lh - 18, cw, fs + 2
  print "</svg>"
}' "$TXT" > "$OUT"

printf 'make-svg: %s  (%s lines, %s cols, %s bytes)\n' \
  "$OUT" "$(wc -l < "$TXT" | tr -d ' ')" "$widest" "$(wc -c < "$OUT" | tr -d ' ')"
