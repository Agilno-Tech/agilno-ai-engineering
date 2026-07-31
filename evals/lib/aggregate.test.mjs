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

test("a clean run exits 0", () => {
  const r = runOutcome([{ result: "PASS" }, { result: "PASS" }]);
  assert.equal(r.outcome, "PASS");
  assert.equal(r.exitCode, 0);
  assert.equal(r.flaky, 0);
});

test("any FAIL fails the run", () => {
  const r = runOutcome([{ result: "PASS" }, { result: "FAIL" }]);
  assert.equal(r.outcome, "FAILED");
  assert.equal(r.exitCode, 1);
});

test("a FLAKY fixture fails the run and is counted separately", () => {
  const r = runOutcome([{ result: "PASS" }, { result: "FLAKY" }]);
  assert.equal(r.outcome, "FAILED");
  assert.equal(r.exitCode, 1);
  assert.equal(r.flaky, 1);
});

test("an infrastructure error is INCONCLUSIVE, never FAILED", () => {
  const r = runOutcome([{ result: "PASS" }, { result: "FAIL", error: "invoker exited 2" }]);
  assert.equal(r.outcome, "INCONCLUSIVE");
  assert.equal(r.exitCode, 2);
});

test("INCONCLUSIVE outranks FAILED so a broken environment never reads as a regression", () => {
  const r = runOutcome([
    { result: "FAIL" },
    { result: "FAIL", error: "connection refused" },
  ]);
  assert.equal(r.outcome, "INCONCLUSIVE");
});

test("an empty fixture list is INCONCLUSIVE, not a vacuous PASS", () => {
  const r = runOutcome([]);
  assert.equal(r.outcome, "INCONCLUSIVE");
  assert.equal(r.exitCode, 2);
});
