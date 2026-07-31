---
name: database-migration
description: "Use when designing new tables or columns, writing a safe migration, reviewing a schema change, or auditing the data layer. Also the Data & Persistence dimension (E) of a full audit."
---

# Skill: Database & Migrations — Data & Persistence

## When to use

Work is needed on this area, or an audit needs its **Data & Persistence** dimension (catalog dimension E).

Two modes, same discipline:

- **Build** — a schema change or migration needs designing or reviewing.
- **Dimension** — the persistence layer needs judging, dispatched by `audit`.

## Method

Inherit the investigation discipline in `../audit/method-core.md` (read before grep,
trace features end-to-end, diff siblings, inventory all surfaces, prove the
negative, and its anti-patterns). On top of that, for this dimension:

1. **Read the schema before reading the migration.** The change only makes sense
   against the shape it modifies, including the constraints already there.
2. **Ask what the migration does to a table under write load.** A lock on a large
   table is an outage. Establish the row count and the lock behaviour, not just
   the correctness of the DDL.
3. **Trace one entity end to end.** From write, through constraints and indexes,
   to every read path. This is where a missing index and a missing foreign key
   both surface.
4. **Inventory personal data explicitly.** Enumerate every column that holds
   personal data, and for each: is it needed, encrypted at rest, excluded from
   logs, and covered by a retention rule?
5. **Prove the recovery story.** A backup that exists is a claim. State when a
   restore was last verified and how long it took.

## Checklist

- **Integrity** — foreign keys, unique constraints, and NOT NULL where the domain
  requires them. Constraints enforced in application code only are not enforced.
- **Indexing** — every frequent query path covered; no unused indexes paying write
  cost on every insert.
- **Migration safety** — forward-only in production, transactional where the
  engine allows, and lock behaviour understood before it runs
  (`OPERATIONAL_SAFETY.md` A9).
- **Data types** — sized to the domain; money is never a float; timestamps carry
  a timezone.
- **Personal data** — inventoried, minimised, encrypted where required, and
  excluded from logs.
- **Retention** — a stated rule per personal-data column, and something that
  enforces it.
- **Backup and restore** — automated, and the restore has actually been tested.
- **N+1 and unbounded reads** — no query fanning out per row, no collection read
  without a limit.

## Anti-patterns (beyond `../audit/method-core.md`)

- **Reviewing the migration without the schema.** Half a review, and the half
  that misses the constraint that was already missing.
- **Assuming an ORM handles it.** Lazy loading, implicit transactions, and
  cascade behaviour are where ORMs surprise people.
- **Testing a migration on an empty table.** Row count is the variable that
  matters, and an empty table hides it entirely.
- **Treating backups as verified because they are scheduled.**

## Output contract

Inherit the shared contract in `../audit/method-core.md` (five-tier severity, every
finding carrying `file:line` · evidence · impact · fix · verification, and the
mandatory **Checked & clean** section). Lead the report with:

- **Data verdict** — one line: is the data correct, protected, and recoverable?
- **Integrity gaps** — invariants the schema does not enforce.
- **Personal-data inventory** — every column holding it, with its retention rule
  or its absence.
