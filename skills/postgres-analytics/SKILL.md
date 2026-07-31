---
name: postgres-analytics
description: "Use when reviewing a query, choosing an index, tuning performance, or designing read-heavy analytics on PostgreSQL."
---

# Skill: PostgreSQL & Analytics

## When to use

A query needs reviewing, an index needs choosing, performance needs
tuning, or read-heavy analytics need designing, on PostgreSQL.

## Method

Establish the workload shape (read-heavy, mixed, or write-heavy) and what
tooling is available, `EXPLAIN (ANALYZE)` at minimum, `pg_stat_statements`
if enabled, from the project rather than assuming. Work from the actual
query or the described performance issue that's in the conversation. Note
any constraints already in force: read-only access, no schema changes
allowed, limited index changes, and factor them into the recommendation
rather than proposing something that can't ship.

## Output

- Recommended SQL (or a rewrite).
- Indexing recommendations.
- Risks/trade-offs.
- How to validate the change (EXPLAIN checks, metrics to watch).
