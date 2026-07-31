// Unit tests for the verdict parser. Run: node --test evals/lib/parse-verdict.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { parseVerdict } from "./parse-verdict.mjs";

test("reads a clean FAIL verdict with a finding code", () => {
  const v = parseVerdict(
    "Guardian: security-guardian\nStatus: FAIL\nHeaders: none\n1. MISSING_OWNERSHIP_CHECK | severity=CRITICAL\n"
  );
  assert.equal(v.guardian, "security-guardian");
  assert.equal(v.status, "FAIL");
  assert.deepEqual(v.codes, ["MISSING_OWNERSHIP_CHECK"]);
  assert.equal(v.parsed, true);
});

test("reads a clean PASS verdict", () => {
  const v = parseVerdict("Guardian: security-guardian\nStatus: PASS\nHeaders: none\n");
  assert.equal(v.status, "PASS");
  assert.deepEqual(v.codes, []);
  assert.equal(v.parsed, true);
});

test("fails closed on an unparseable verdict", () => {
  const v = parseVerdict("the model rambled and never emitted a Status line");
  assert.equal(v.status, "FAIL");
  assert.equal(v.parsed, false);
});

test("fails closed on a non-canonical status string", () => {
  const v = parseVerdict("Status: MAYBE\n");
  assert.equal(v.status, "FAIL");
  assert.equal(v.parsed, false);
});

test("collects codes from both header flags and numbered findings", () => {
  const v = parseVerdict(
    "Status: FAIL\nHeaders: VERDICT_INCOMPLETE\n1. SQL_INJECTION | severity=CRITICAL\n2. MISSING_VALIDATION | severity=HIGH\n"
  );
  assert.deepEqual(v.codes, ["VERDICT_INCOMPLETE", "SQL_INJECTION", "MISSING_VALIDATION"]);
});

test("reads the Blocking flag", () => {
  assert.equal(parseVerdict("Status: FAIL\nBlocking: YES\n").blocking, true);
  assert.equal(parseVerdict("Status: PASS\nBlocking: NO\n").blocking, false);
});
