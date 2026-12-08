# 0010. Target bash 3.2, the macOS system shell

**Status:** Accepted
**Date:** 2026-12-08

## Context

macOS has shipped **bash 3.2.57 (2007)** as `/bin/bash` ever since bash moved to GPLv3.
Most developers on macOS have bash 5 from Homebrew, so a script that needs bash 4+ works on
the author's machine and fails for anyone relying on the system shell — including CI and
anything launched from a minimal environment.

This project's whole premise is honesty about what has been verified. Shipping a tool that
only runs on the author's shell would be the first thing to contradict it.

## Decision

The CLI, the hooks and the installer target **bash 3.2**. In practice that bans:

- `mapfile` / `readarray`
- `${var^^}` / `${var,,}` case modification (use `tr`)
- associative arrays
- `${arr[@]}` on a possibly-empty array under `set -u`

Temp files plus `xargs -0` replace arrays. CI runs the suite on macOS (3.2) **and** Ubuntu
(bash 5), because targeting the old shell must not break the new one.

## Alternatives rejected

- **Require bash 4+.** Forces every macOS user to install Homebrew bash before a 60-second
  tool does anything. A non-starter for adoption.
- **Rewrite in Python.** Portable, and adds an interpreter, a version matrix and a
  packaging story to a tool whose entire storage format is `grep`-able text.
- **POSIX `sh` only.** Would cost `local`, `[[ ]]` and arrays entirely for no real gain —
  bash 3.2 is present everywhere that matters.

## Consequences

- Runs on a stock Mac with nothing installed.
- The code is more verbose: temp files where an array would read better.
- Every new script needs the same discipline, so CI syntax-checks all of them on both shells.

## Evidence

A first draft of a helper used `mapfile`, and on this machine produced:

```
line 63: mapfile: command not found
line 68: CODE: unbound variable
```

`bash --version` → `3.2.57(1)-release (arm64-apple-darwin26)`. Rewritten with temp files and
`xargs`; the same script then ran clean. This is also why `${#arr[@]}` is banned: on 3.2 it
trips `set -u` on an empty array.
