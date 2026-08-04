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

// The findings are the authority and the summary is checked against them. Each
// case below used to parse as a clean pass, which is the whole reason the module
// changed. A guardian that misreports itself is the one thing a fail-closed
// parser must not wave through, because there is no second reader behind it.

test("a counter of zero does not erase an enumerated CRITICAL", () => {
  const v = parseVerdict(
    "Guardian: security-guardian\nStatus: PASS\nFindings total: 0\nBlocking: NO\n" +
      "1. MISSING_OWNERSHIP_FILTER | severity=CRITICAL\n",
  );
  assert.equal(v.status, "FAIL");
  assert.equal(v.blocking, true);
  assert.ok(v.codes.includes("VERDICT_INCOMPLETE"));
  assert.equal(v.contradictions.length, 2);
});

test("what the guardian declared is kept beside what was derived", () => {
  const v = parseVerdict(
    "Status: PASS\nBlocking: NO\n1. SQL_INJECTION | severity=CRITICAL\n",
  );
  assert.equal(v.declaredStatus, "PASS");
  assert.equal(v.declaredBlocking, false);
  assert.equal(v.status, "FAIL");
  assert.equal(v.blocking, true);
  assert.deepEqual(v.findings, [{ code: "SQL_INJECTION", severity: "CRITICAL" }]);
});

test("Blocking: YES is forced by a HIGH finding, not only a CRITICAL one", () => {
  const v = parseVerdict("Status: FAIL\nBlocking: NO\n1. MISSING_VALIDATION | severity=HIGH\n");
  assert.equal(v.blocking, true);
  assert.equal(v.status, "FAIL");
  assert.ok(v.codes.includes("VERDICT_INCOMPLETE"));
});

// The other direction, and the reason rule 3 names two severities rather than
// "any finding". A guardian is allowed to report something and still pass.
test("a warning-only finding leaves a PASS alone", () => {
  const v = parseVerdict(
    "Guardian: security-guardian\nStatus: PASS\nBlocking: NO\n1. NEW_DEPENDENCY | severity=WARNING\n",
  );
  assert.equal(v.status, "PASS");
  assert.equal(v.blocking, false);
  assert.deepEqual(v.contradictions, []);
  assert.deepEqual(v.codes, ["NEW_DEPENDENCY"]);
});

test("a MEDIUM finding is reported without forcing a block", () => {
  const v = parseVerdict("Status: PASS\nBlocking: NO\n1. MISSING_AUDIT_LOG | severity=MEDIUM\n");
  assert.equal(v.status, "PASS");
  assert.equal(v.blocking, false);
});

// Fail-closed on a malformed finding. Every guardian emitting this line shape
// declares a severity on it, so a missing one is not a low-severity finding, it
// is a finding whose severity nobody can read.
test("a finding with no readable severity blocks rather than passes", () => {
  const v = parseVerdict("Status: PASS\nBlocking: NO\n1. MYSTERY_CODE | file=src/a.ts\n");
  assert.equal(v.findings[0].severity, null);
  assert.equal(v.blocking, true);
  assert.equal(v.status, "FAIL");
});

test("a SKIPPED verdict cannot carry a blocking finding either", () => {
  const v = parseVerdict("Status: SKIPPED\n1. COMMAND_INJECTION | severity=CRITICAL\n");
  assert.equal(v.declaredStatus, "SKIPPED");
  assert.equal(v.status, "FAIL");
});

// Rule 4. The header was documented as an automatic FAIL and honoured by nobody.
test("a declared VERDICT_INCOMPLETE header overrides a PASS status", () => {
  const v = parseVerdict("Guardian: security-guardian\nStatus: PASS\nHeaders: VERDICT_INCOMPLETE\n");
  assert.equal(v.declaredStatus, "PASS");
  assert.equal(v.status, "FAIL");
});

test("an honest blocking verdict gains no contradiction", () => {
  const v = parseVerdict(
    "Guardian: security-guardian\nStatus: FAIL\nBlocking: YES\n1. SQL_INJECTION | severity=CRITICAL\n",
  );
  assert.equal(v.status, "FAIL");
  assert.equal(v.blocking, true);
  assert.deepEqual(v.contradictions, []);
  assert.deepEqual(v.codes, ["SQL_INJECTION"]);
});
