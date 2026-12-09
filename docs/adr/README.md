# Architecture Decision Records

Every non-obvious decision in `receipts`, with the reasoning and — where there was one —
the evidence that forced it. Written for someone arriving in six months with no access to
the conversation that produced them.

This is the same discipline the tool itself enforces: **record the outcome and the evidence,
including the approaches that were rejected.** An undocumented decision gets re-litigated;
an unrecorded dead end gets walked into again.

## Index

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-markdown-is-the-source-of-truth.md) | Markdown files are the source of truth, not a database | Accepted |
| [0002](0002-evidence-is-mandatory.md) | A row cannot be written without evidence | Accepted |
| [0003](0003-one-file-two-views.md) | One thread file holds both narrative and ledger rows | Accepted |
| [0004](0004-enforcement-is-observe-first.md) | Enforcement is observe-first and opt-in | Accepted |
| [0005](0005-shared-ledger-is-git-with-union-merge.md) | A shared ledger is a git repo with `merge=union` | Accepted |
| [0006](0006-redact-before-writing.md) | Redact secrets before writing, on by default | Accepted |
| [0007](0007-installer-never-rewrites-user-config.md) | The installer edits user config additively or not at all | Accepted |
| [0008](0008-session-id-handoff.md) | `SessionStart` hands the session id to the CLI | Accepted |
| [0009](0009-import-never-invents-an-outcome.md) | Import classifies by heading and never invents an outcome | Accepted |
| [0010](0010-target-bash-3-2.md) | Target bash 3.2, the macOS system shell | Accepted |
| [0011](0011-scrub-terms-supplied-out-of-band.md) | Private-origin scrub terms are never hardcoded | Accepted |
| [0012](0012-publishability-scans-tracked-files-only.md) | Publishability checks scan everything that *would* be published | Accepted (amended) |
| [0013](0013-ledger-git-calls-carry-identity-and-never-open-an-editor.md) | Ledger git calls carry an identity and never open an editor | Accepted |
| [0014](0014-repeat-detection-is-lexical-and-advisory.md) | Repeat detection is lexical, and advises rather than blocks | Accepted |
| [0015](0015-ledger-is-local-first-and-sharing-is-opt-in.md) | The ledger is local-first; sharing is opt-in to a remote you name | Accepted |

## Writing a new one

Copy [`0000-template.md`](0000-template.md), take the next number, add a row above.
Never edit an accepted ADR to change its decision — supersede it with a new one and mark
the old one `Superseded by NNNN`. The history of what we believed is the point.
