---
name: testing-quality
description: "Use when generating a test plan or tests for backend, mobile, or web, when defining coverage and edge cases, or when auditing whether a test suite is adequate. Also the Testing & QA dimension (G) of a full audit."
---

# Skill: Testing & Quality — Testing & QA

## When to use

Work is needed on this area, or an audit needs its **Testing & QA** dimension (catalog dimension G).

Two modes, same discipline:

- **Build** — a feature or fix needs tests. What should exist, and what are the edges?
- **Dimension** — a suite needs judging, dispatched by `audit`. Does the existing testing actually protect this system?

> Distinct from `test-coverage-guardian`, which blocks a PR on a fixed coverage
> threshold and on new code arriving without a test. This is the open-ended
> investigation into whether the suite would actually catch a regression. The
> guardian counts what exists; this judges what it is worth.

## Method

Inherit the investigation discipline in `../audit/method-core.md` (read before grep,
trace features end-to-end, diff siblings, inventory all surfaces, prove the
negative, and its anti-patterns). On top of that, for this dimension:

1. **Read what the tests claim to cover, then check whether they do.** A suite's
   own naming is a hypothesis, not evidence. `describe('auth')` proves nothing
   about auth.
2. **Trace a critical path and ask what would catch its breakage.** Pick the
   flows the product cannot lose — login, checkout, the primary workflow — and
   find the test that fails if each breaks. If none does, that is the finding.
3. **Judge tests by what they would let through.** Mutate a line mentally: change
   a comparison, drop a guard, swap an argument. If nothing fails, the test is
   asserting shape rather than behaviour.
4. **Separate coverage from confidence.** A high percentage over trivial getters
   and a low one over the payment path is worse than the inverse. Report where
   the coverage is, not just how much.
5. **Check the gate, not just the suite.** Tests that do not run in CI, or run
   without failing the build, are documentation.

## Checklist

- **Critical-path coverage** — every flow the product cannot lose has a test that
  fails when it breaks.
- **Test quality** — assertions on behaviour and outputs, not on implementation
  details or call counts.
- **Level fit** — unit for logic, integration for boundaries, e2e for the flows a
  user actually performs. E2E used for what unit tests should cover is slow and
  flaky; the reverse leaves the seams untested.
- **Edge cases** — empty, null, one, many, concurrent, out-of-order, duplicate,
  failure-mid-way.
- **Determinism** — no dependence on wall time, ordering, network, or shared
  mutable state. A flaky test is a disabled test with extra steps.
- **Fixtures** — clearly test data, never realistic-looking fake data
  (`CLAUDE.md` principle 7).
- **CI gating** — the suite runs on every change and a failure blocks the merge.
- **Skipped and focused tests** — any `.skip` / `.only` without a tracked issue
  and expiry.

## Anti-patterns (beyond `../audit/method-core.md`)

- **Counting coverage instead of reading tests.** The percentage is the cheapest
  thing to report and the least informative.
- **Accepting a green suite as evidence.** Green means nothing failed, which is
  compatible with nothing being checked.
- **Treating absence of tests as neutral.** The catalog says it explicitly:
  absence is itself a finding, and this dimension is always-on for that reason.
- **Recommending more tests as a reflex.** A precise test on an unprotected
  critical path beats twenty on a mapper.

## Output contract

Inherit the shared contract in `../audit/method-core.md` (five-tier severity, every
finding carrying `file:line` · evidence · impact · fix · verification, and the
mandatory **Checked & clean** section). Lead the report with:

- **Protection verdict** — one line: what would reach production undetected today?
- **Unprotected critical paths** — flows with no test that fails on breakage.
- **Tests that do not test** — assertions that would survive the bug they name.
