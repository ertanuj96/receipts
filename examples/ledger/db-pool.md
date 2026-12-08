# db-pool

**Last updated:** 2026-11-05
**Status:** ACTIVE — connection pool tuning for the orders service.

## Scope
p99 on `GET /orders` regressed after the Oct traffic step-up. Target: p99 < 1.2s without
adding replicas. Constraint: cannot change the client retry policy (owned by another team).

## Resume here
Pool size is a dead end in both directions (see ledger). Next: test the prepared-statement
cache, which the PASS row below suggests is where the real win is.

## Attempts (ledger)
- [FAIL] 2026-11-03 · pool size 64 — p99 1.9s -> 3.4s, 12% timeouts · tags: perf,db
- [FAIL] 2026-11-04 · pool size 8 (starve it instead) — p99 1.9s -> 2.6s, queue depth 400+ · tags: perf,db
- [PASS] 2026-11-05 · prepared-statement cache 512 — p99 1.9s -> 1.1s, 0 timeouts over 2h · tags: perf,db
