// Unit tests for eval aggregation. Run: node --test evals/lib/aggregate.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { aggregate, runOutcome } from "./aggregate.mjs";

test("all passes is PASS", () => {
  assert.equal(aggregate(3, 3), "PASS");
});

test("a majority but not all is FLAKY", () => {
  assert.equal(aggregate(2, 3), "FLAKY");
});

test("a minority is FAIL", () => {
  assert.equal(aggregate(1, 3), "FAIL");
  assert.equal(aggregate(0, 3), "FAIL");
});

test("FLAKY needs more than half, so 1 of 2 is FAIL not FLAKY", () => {
  assert.equal(aggregate(1, 2), "FAIL");
  assert.equal(aggregate(2, 2), "PASS");
});

// Every record below carries real passes and runs, which is what run.mjs
// actually writes. Records that carried only a result were the reason these
// tests went red: rule 2 pools those fields, so no run data meant a pooled rate
// of zero, and a clean run read FAILED over zero invocations. The FLAKY cases
// underneath were green through the same accident rather than on their merits.

test("a clean run exits 0", () => {
  const r = runOutcome([
    { id: "001", result: "PASS", passes: 3, runs: 3 },
    { id: "002", result: "PASS", passes: 3, runs: 3 },
  ]);
  assert.equal(r.outcome, "PASS");
  assert.equal(r.exitCode, 0);
  assert.equal(r.flaky, 0);
  assert.equal(r.rate, 1);
});

test("any FAIL fails the run by rule 1, and the reason names the fixture", () => {
  const r = runOutcome([
    { id: "001", result: "PASS", passes: 3, runs: 3 },
    { id: "002", result: "FAIL", passes: 1, runs: 3 },
  ]);
  assert.equal(r.outcome, "FAILED");
  assert.equal(r.exitCode, 1);
  assert.equal(r.failed, 1);
  assert.match(r.reason, /002 1\/3/);
});

// The criterion says, in aggregate.mjs's own words, that a run can pass with
// flaky fixtures in it. These two cases pin both sides of that: instability the
// pooled rate absorbs, and instability broad enough to sink it.
test("flaky fixtures do not fail a run whose pooled rate clears the floor", () => {
  const r = runOutcome([
    { id: "001", result: "PASS", passes: 5, runs: 5 },
    { id: "002", result: "PASS", passes: 5, runs: 5 },
    { id: "003", result: "PASS", passes: 5, runs: 5 },
    { id: "004", result: "PASS", passes: 5, runs: 5 },
    { id: "005", result: "FLAKY", passes: 4, runs: 5 },
  ]);
  assert.equal(r.outcome, "PASS");
  assert.equal(r.exitCode, 0);
  assert.equal(r.flaky, 1);
  assert.equal(r.failed, 0);
  assert.equal(r.rate, 24 / 25);
});

test("a broad sag fails by rule 2 though no fixture is wrong more often than right", () => {
  const r = runOutcome([
    { id: "001", result: "FLAKY", passes: 3, runs: 5 },
    { id: "002", result: "FLAKY", passes: 3, runs: 5 },
    { id: "003", result: "FLAKY", passes: 3, runs: 5 },
  ]);
  assert.equal(r.outcome, "FAILED");
  assert.equal(r.exitCode, 1);
  assert.equal(r.failed, 0);
  assert.equal(r.flaky, 3);
  assert.match(r.reason, /pooled rate/);
});

test("an infrastructure error is INCONCLUSIVE, never FAILED", () => {
  const r = runOutcome([
    { id: "001", result: "PASS", passes: 3, runs: 3 },
    { id: "002", result: "FAIL", passes: 0, runs: 3, error: "invoker exited 2" },
  ]);
  assert.equal(r.outcome, "INCONCLUSIVE");
  assert.equal(r.exitCode, 2);
});

test("INCONCLUSIVE outranks FAILED so a broken environment never reads as a regression", () => {
  const r = runOutcome([
    { id: "001", result: "FAIL", passes: 1, runs: 3 },
    { id: "002", result: "FAIL", passes: 0, runs: 3, error: "connection refused" },
  ]);
  assert.equal(r.outcome, "INCONCLUSIVE");
});

test("an empty fixture list is INCONCLUSIVE, not a vacuous PASS", () => {
  const r = runOutcome([]);
  assert.equal(r.outcome, "INCONCLUSIVE");
  assert.equal(r.exitCode, 2);
});

// The same argument one step along. A list with fixtures in it but no invocation
// data anywhere is equally unjudgeable, because rule 2 has nothing to pool. It
// used to read FAILED over zero invocations, which is a regression reported
// against a run that was never measured.
test("fixtures with no invocation data are INCONCLUSIVE, not a rule 2 failure", () => {
  const r = runOutcome([
    { id: "001", result: "PASS" },
    { id: "002", result: "PASS" },
  ]);
  assert.equal(r.outcome, "INCONCLUSIVE");
  assert.equal(r.exitCode, 2);
  assert.equal(r.failed, 0);
});

// The precedence is deliberate and this pins it, because either order is
// arguable and both are fail-closed. Missing invocation data outranks rule 1, so
// a FAIL verdict with no data behind it reports the missing data rather than the
// failure. Both exit non-zero, so nothing is waved through either way, and the
// question is only which sentence the person reading it gets. "No invocation
// data" is the one they can act on, because that is the actual defect.
test("missing invocation data outranks a FAIL verdict, and says so", () => {
  const r = runOutcome([
    { id: "001", result: "PASS" },
    { id: "002", result: "FAIL" },
  ]);
  assert.equal(r.outcome, "INCONCLUSIVE");
  assert.equal(r.exitCode, 2);
  assert.match(r.reason, /invocation data/);
});
