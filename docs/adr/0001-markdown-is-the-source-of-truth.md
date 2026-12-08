# 0001. Markdown files are the source of truth, not a database

**Status:** Accepted
**Date:** 2026-12-08

## Context

A ledger of attempts needs to be queryable. The obvious move is a database — SQLite with
FTS, or a vector store — and that is what comparable tools do: `claude-mem` keeps SQLite
plus Chroma, `agentmemory` runs a local server with BM25 and a knowledge graph.

But this data has an unusual property: **its value is measured in years.** A disproof from
eight months ago is exactly the row you want. Any format that needs a specific tool version
to read is a liability on that timescale.

## Decision

Plain markdown under `$RECEIPTS_HOME` is the source of truth. One file per thread, rows
appended as lines. `grep` is a supported interface.

An index may be *derived* later for speed (see Roadmap: SQLite FTS), but it must be
disposable and rebuildable from the markdown.

## Alternatives rejected

- **SQLite as the primary store.** Faster search, but the ledger stops being readable
  without the tool, diffable in git, or editable by hand when the tool has a bug. For a
  shared ledger it also makes concurrent writes a merge problem with no good answer
  (see [0005](0005-shared-ledger-is-git-with-union-merge.md)).
- **A server.** Rejected outright: a daemon you must run is a reason not to adopt, and
  there is nothing here that needs one.
- **Vector search.** Solves a problem we don't have. You search this ledger for a
  capability you can name ("pool size", "cert pinning"), not for fuzzy semantic similarity.

## Consequences

- Anyone can read, diff, grep, sync and delete their own knowledge without us.
- If this project is abandoned, no data is stranded.
- Search is linear. Fine at thousands of rows, and the derived index is the planned answer
  past that — not a rewrite.
- Row format must stay append-only and line-oriented, which constrains the schema. That
  constraint is what makes union merge work.
