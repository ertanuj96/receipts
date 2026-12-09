<h1 align="center">receipts</h1>

<p align="center">
  <b>Your coding agent has to show its receipts.</b><br>
  It keeps re-running the experiment that already failed. <code>receipts</code> makes it check first — and won't let it finish without writing down what happened.
</p>

<p align="center">
  <a href="https://github.com/ertanuj96/receipts/actions/workflows/ci.yml"><img src="https://github.com/ertanuj96/receipts/actions/workflows/ci.yml/badge.svg" alt="ci"></a>
  <img src="https://img.shields.io/badge/bash-3.2%2B-blue" alt="bash 3.2+">
  <img src="https://img.shields.io/badge/deps-git%20%2B%20jq-lightgrey" alt="deps: git + jq">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT"></a>
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#the-four-things">What it does</a> ·
  <a href="#why-not-just-a-memory-tool">Why not a memory tool</a> ·
  <a href="docs/adr/">Decisions</a> ·
  <a href="ROADMAP.md">Roadmap</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

<p align="center">
  <img src="demo/demo.svg" width="760"
       alt="Terminal: a session logs that pool size 64 failed with p99 1.9s to 3.4s and 12% timeouts. Context is cleared. A new session logs 'raise the pool to 64' — and receipts prints REPEAT, showing the earlier failed row, its evidence, and which words differ, then records the new row anyway.">
</p>

<p align="center">
  <sub>Nobody ran a search. It noticed anyway — and still wrote the row down.<br>
  That clip is generated from <a href="demo/demo.sh"><code>demo/demo.sh</code></a> by
  <a href="demo/make-svg.sh"><code>demo/make-svg.sh</code></a>: real CLI output, regenerate it yourself.</sub>
</p>

---

## The problem

Your agent is brilliant and has no scar tissue.

```
Mon   agent: "let's try bumping the pool size to 64"  → failed, p99 got worse
Wed   agent: "let's try bumping the pool size to 64"  → failed, p99 got worse
Fri   agent: "I'll write a quick script to audit duplicates"
            ...that script already exists. Twice. From Monday and Wednesday.
```

Every session starts at zero. Every teammate starts at zero. The dead end you burned a day
disproving is, to the next session, an exciting new idea.

Memory tools fix **recall** — they remember facts about your repo. Not one of them remembers
**what you tried and what happened.** That's a different thing, and it's the expensive one.

## The four things

### 1. A pass/fail outcome ledger

Every non-trivial attempt is a row, not a vibe:

```
{ thread, approach, outcome: pass | fail, evidence, date, tags }
```

```console
$ receipts search "pool size"
  db-pool                - [FAIL] 2026-12-09 · pool size 64 — p99 1.9s -> 3.4s, 12% timeouts · by: dev · tags: perf,db

You already tried this: 1 prior attempt(s). Read the evidence before re-running.
```

`evidence` is the point. **The number or the log line** — never "it didn't work well."

### 2. It tells you *before* you re-pay, and again if you didn't ask

`search` needs a keyword you thought to try. `check` takes what you're about to do:

```console
$ receipts check "raise the connection pool to 64"
receipts: 1 prior attempt(s) look like this:

  [FAIL] 2026-12-09  66% match  (thread: db-pool)
    pool size 64
    evidence: p99 1.9s -> 3.4s, 12% timeouts
    differs:  that row: size  |  yours: connection raise

This FAILED before. Read the evidence above before spending time on it again.
$ echo $?
3
```

And if nobody remembered to ask, **logging the outcome says so anyway** — which is the one
moment an agent definitely touches the ledger:

```console
$ receipts log --thread db-pool --approach "bump the pool to 64" --outcome fail --evidence "p99 3.4s, same 12% timeouts"

receipts: REPEAT — the ledger already has this approach:
  [FAIL] 2026-12-09  66% match  (thread: db-pool)
    pool size 64
    evidence: p99 1.9s -> 3.4s, 12% timeouts
    differs:  that row: size  |  yours: bump
  -> you just re-paid for a known dead end.
     Next time: receipts check "bump the pool to 64"

receipts: recorded in ~/.receipts/ledger/db-pool.md
  - [FAIL] 2026-12-09 · bump the pool to 64 — p99 3.4s, same 12% timeouts · by: dev
```

Note that **the row is still written.** The warning goes to stderr and nothing is refused —
a ledger that rejects evidence to enforce a heuristic has its priorities backwards, and the
second data point is what proves a result reproduces.

Matching is lexical, with a numeric guard so `pool size 8` isn't read as a repeat of
`pool size 64`. The `differs:` line exists because no threshold can separate "same thing,
reworded" from "same area, different variable" — both score 67%. So it prints the difference
instead of pretending to know. ([ADR 0014](docs/adr/0014-repeat-detection-is-lexical-and-advisory.md))

### 3. A runnable tool library

The probes, audits and one-off harnesses your agent writes get registered with what they're
for, how to run them, and **what they actually returned when they ran.** Next time it searches
before it writes.

```console
$ receipts tool search "duplicate"
  mongo-dupe-audit   —  count duplicate orders by key
    usage:     mongo-dupe-audit <collection>
    returned:  4,812 dupes in orders (2026-11-03)
```

### 4. Enforcement — the part nobody else does

A Stop-hook gate: the agent **cannot call it done** while a substantive attempt is unlogged or
a new script is unregistered. Memory you have to *remember* to write is memory you don't have.

> **The loop:** enforced write of the outcome → context becomes disposable → auto-resume.
> Clearing or compacting costs you nothing, *because the write already happened.*

## Install

```bash
git clone https://github.com/ertanuj96/receipts.git && cd receipts && ./install.sh
```

That's the whole setup. It links the CLI, installs the Claude Code skill, and **wires the
hooks itself** — printing every path it touches.

The hook wiring is **additive and idempotent**, which matters because that file probably
isn't empty:

- your existing hooks are **preserved**, never replaced — it appends, it doesn't rewrite
  the `hooks` block
- running it twice adds nothing
- it backs the file up first, and **refuses to touch it** if it isn't valid JSON
- it needs `jq`; without it, it prints what to add instead of hand-editing your JSON

Skip it, or undo everything:

```bash
./install.sh --no-hooks
```

```bash
./install.sh --uninstall
```

`--uninstall` surgically removes **only** receipts' own hook entries — every other tool's
hooks stay exactly where they were. Your ledger is never deleted.

Enforcement is **observe-only** until you ask for it, so wiring the hooks can't block work
you're already doing. Watch what it *would* block first, then:

```bash
export RECEIPTS_ENFORCE=1
```

## Usage

```bash
receipts log --thread db-pool --approach "pool size 64" --outcome fail --evidence "p99 1.9s -> 3.4s, 12% timeouts"
```

```bash
receipts check "raise the connection pool to 64"
```

```bash
receipts search "pool size"
```

```bash
receipts list
```

```bash
receipts thread db-pool --section "Resume here"
```

```bash
receipts tool add ./audit-dupes.sh --name mongo-dupe-audit --usage "mongo-dupe-audit <coll>" --returned "4,812 dupes in orders"
```

```bash
receipts doctor
```

Everything is plain markdown under `$RECEIPTS_HOME` (default `~/.receipts`). Git it, sync it,
grep it, delete it. No server, no database you can't read, no lock-in.

## Pick up where you left off

This is what makes clearing context free — the write already happened, so a fresh session
reads the thread back off disk:

```bash
receipts resume
```

It prints the newest `ACTIVE` thread's `Resume here` step, its last attempts, and the
keywords to search. Wire it to `SessionStart` and `/clear` stops costing you anything.

## Bring your own history

You almost certainly already have notes — the `import` command turns them into a ledger:

```bash
receipts import ~/notes --dry-run
```

It walks markdown files and **classifies by heading**: a bullet under *"What's proven
working"* becomes a `PASS` row, one under *"Dead ends ruled out"* becomes `FAIL`. Anything
it can't classify with confidence stays narrative — **it never invents an outcome.**
Imported rows are tagged `imported`, so second-hand history stays distinguishable from
something you verified yourself.

**It is deliberately low-yield.** Any negation in a heading (`not verified`, `NOT PROVEN`,
`not working`) forces narrative, and headings longer than 80 characters are treated as prose
rather than labels. Audited against 4,089 real headings, an earlier looser version produced
**47 PASS rows for things explicitly recorded as not proven** — a fake receipt for a
disproven approach is worse than no row at all. Expect a lot of narrative and few rows
unless your notes use consistent headings. Run `--dry-run` first, and
`receipts import --classify "<heading>"` to see how any heading will be read.

## Teams

A shared ledger is just a git repo:

```bash
receipts team init git@github.com:you/team-ledger.git
```

```bash
receipts team sync
```

Two details that matter:

- **Appends never conflict.** `team init` writes `.gitattributes` with `ledger/*.md
  merge=union`, so when two people log against the same thread, **both rows survive.** No
  one resolves a conflict to record a fact.
- **It lives on the default branch.** A ledger on a feature branch is invisible from every
  other branch, which defeats the point. `team sync` warns you if you've drifted off it.

Rows carry `by: <author>`, so `team status` shows who's actually contributing knowledge.
Machine-local runtime state (`state/`) is gitignored and never syncs.

## Where your data goes

Short version: **nowhere, until you name the destination yourself.** If you're evaluating
this for a closed-source team, these are the properties that matter — each one is pinned by
a test in `tests/run-tests.sh`, so it cannot regress quietly:

| | |
|---|---|
| Default storage | `~/.receipts` — plain markdown on your disk. Not a git repo until you make it one. |
| Network calls when you `log`, `check`, `search`, `resume`, `import` | **none** |
| Hardcoded hostnames or URLs anywhere in the shipped code | **none** |
| Telemetry, analytics, crash reporting, update checks | **none — there is no code to send any** |
| Network-capable binaries invoked | `git` only, and only ever as `git -C ~/.receipts` |
| `receipts team init` with no URL | refuses, exit 2 — there is **no default remote to fall back to** |
| `receipts team sync` before you've set one | refuses, exit 2 |

So a private team's ledger syncs to **the remote that team typed** — their GitHub
Enterprise, their self-hosted GitLab, their Bitbucket, a bare repo on an internal
box. This repo has no part in it and never sees it. Updating the tool (`git pull` in your
clone of *this* repo) and syncing your ledger (`receipts team sync`, inside `~/.receipts`)
are two different directories with two different remotes; they never touch.

Verify it yourself rather than taking the table's word for it:

```bash
grep -rE 'https?://|curl|wget|nc |ssh ' bin/ hooks/ install.sh   # expect: no matches
```

Two limits worth stating plainly, because they're yours to manage and not something the
tool can decide for you:

- **The ledger is plaintext in a git repo.** Anyone who can read that repo reads every
  piece of evidence in it. Scope its access the way you'd scope an internal wiki.
- **Redaction is pattern-based**, so it catches the common credential shapes (see
  [Secrets](#secrets)) but cannot know your organisation's bespoke token format. If you
  have one, add it to your own pre-commit scanning on the ledger repo.

## Secrets

Evidence is exactly where somebody pastes a token by accident, so **every string is redacted
before it touches disk** — credentialed URIs, GitHub/GitLab/AWS/Google/Slack/OpenAI keys,
JWTs, bearer headers, private keys, and `*_TOKEN=` / `*_SECRET=` / `*_PASSWORD=` assignments.

The test suite asserts the secret is *not* on disk rather than trusting the regex:

```bash
./tests/run-tests.sh
```

## Does it replace checkpoints?

No — it's two views of one effort. The **thread file** stays a human-readable narrative with a
`Resume here` section (that's what a fresh session reads). The **ledger** is the structured,
queryable index of attempts inside it. One `receipts log` writes both, because if logging were
double work, the gate would just be something you learn to resent.

## Why not just a memory tool?

Honest comparison. The three right-hand columns are the entire reason this exists:

| | Recall / observations | Runnable tool library | Enforced (can't skip) | Pass/fail outcome ledger |
|---|:---:|:---:|:---:|:---:|
| Built-in agent memory (Claude · Codex · Copilot) | ✅ | ❌ | ❌ | ❌ |
| claude-mem | ✅ | ❌ | ❌ | ❌ |
| agentmemory | ✅ | ❌ | ❌ | ❌ |
| ai-memory | ✅ | ❌ | ❌ | ❌ |
| **receipts** | ✅ | **✅** | **✅** | **✅** |

If you want great general-purpose recall, use one of those — they're good, and `receipts` sits
happily beside them. Use this when your real cost isn't *forgetting the codebase*, it's
**repeating work you already paid for.**

## Design principles

1. **Store the result, not the intent.** "p99 1.9s → 3.4s", never "it didn't work well."
2. **Disproofs are first-class.** An unrecorded dead end gets rediscovered as a bright idea.
3. **Recall is a ritual the harness enforces,** not a doc you hope somebody reads.
4. **Fetch the slice, not the file.** Context is the scarce resource — return sections, not transcripts.
5. **Plain text, no lock-in.** If this tool dies, you still have everything it ever learned.

## Status

Early — `v0.1`, interfaces may move. The engine is extracted from a private system run daily for
~6 months against live anti-bot targets, where re-running a failed bypass costs real money. That
is exactly how these ideas got sharp. Issues and arguments welcome.

## Docs

- **[Architecture decisions](docs/adr/)** — 13 ADRs, each with the evidence that forced it
  and the alternatives that lost. If you're wondering *why* something works the way it does,
  start here.
- **[Roadmap](ROADMAP.md)** — what's shipped, what's next, and the explicit non-goals.
- **[Changelog](CHANGELOG.md)**
- **[Contributing](CONTRIBUTING.md)** — the hard constraints, and how to run the suite.
- **[Security](SECURITY.md)** — exactly what this touches on your machine, and the honest
  limits of secret redaction.

## License

MIT — see [LICENSE](LICENSE).

---

<p align="center">
  <b>⭐ Star it the first time it says “you already tried this.”</b>
</p>
