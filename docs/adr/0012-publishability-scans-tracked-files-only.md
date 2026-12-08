# 0012. Publishability checks scan everything that *would* be published

**Status:** Accepted (amended 2026-12-09, see Evidence)
**Date:** 2026-12-08

## Context

Moving the scrub terms into a gitignored `.scrub-terms` file ([0011](0011-scrub-terms-supplied-out-of-band.md))
immediately broke the check: it scanned every file in the tree, found the terms file, and
reported each term as a leak. **The terms file matched its own terms.**

The naive fix — add one more `--exclude` — misses the principle. The question
"is this safe to publish?" is not about what is on disk, and not about what is already
committed either. It is about **what will reach the remote.**

## Decision

Publishability checks enumerate files with:

```sh
git ls-files --cached --others --exclude-standard
```

That is tracked files **plus** new files that are not gitignored — precisely the set that a
`git add -A && git push` would publish. Outside a git repo, scan everything.

## Alternatives rejected

- **Exclude the terms file by name.** Fixes one instance, leaves the class: any gitignored
  local file — a scratch note, a `.env.local`, a downloaded fixture — produces a false
  positive, and a check that cries wolf stops being run.
- **`git ls-files` alone (tracked only).** This was the first version of this decision, and
  it was wrong in the most dangerous direction: it is blind to **new** files. A brand-new
  file is the normal state of the thing you are about to commit. See Evidence.
- **Parse `.gitignore` ourselves.** Reimplements git, badly.

## Consequences

- The check answers the question actually being asked, including for files staged for their
  first commit.
- A tracked file that *should* have been gitignored is still caught — correctly, since it
  would be published.
- Content scanning still says nothing about **commit metadata**, which is a separate leak
  surface and a real one here. CI therefore also asserts that every commit author email is
  a noreply address.

## Evidence

**Two leaks, both caught by something other than the check that was supposed to catch them.**

1. Content was clean while the author field was not: this repo's first commit was authored
   with the maintainer's employer email (`<work-handle> <user@employer.tld>`), publicly,
   because the machine's global git identity is the work one and nothing verified it. Fixed
   with a repo-local identity and an amend; CI now gates on it.

2. **This ADR itself originally quoted that work email verbatim as evidence** — publishing
   the identifier in the document arguing against publishing it. The scrub gate reported
   `clean 17/17` at that moment, because this file was untracked and the gate scanned
   tracked files only. The decision recorded here had created the blind spot for the file
   that violated it. An external secret-scanner refused the commit; the gate did not.

Hence the amendment to `--cached --others --exclude-standard`, and the regression test
`an untracked file with a private term is caught`.
