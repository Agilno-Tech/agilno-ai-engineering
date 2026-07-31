// aggregate.mjs. Turn N invocations of one fixture into one outcome, and N
// fixture outcomes into one run outcome.
//
// A guardian is an LLM, so the same fixture can return PASS on one call and
// FAIL on the next. FLAKY is kept as its own result rather than folded into
// FAIL, because instability is a real property of the gate and the most
// interesting number this suite produces. Hiding it would be the one thing
// that makes the score dishonest.

/**
 * @param {number} passes  invocations that matched the expectation
 * @param {number} runs    invocations attempted
 * @returns {"PASS"|"FLAKY"|"FAIL"}
 */
export function aggregate(passes, runs) {
  if (passes === runs) return "PASS";
  if (passes > runs / 2) return "FLAKY";
  return "FAIL";
}

/**
 * @param {Array<{result: string, error?: string}>} fixtureResults
 * @returns {{outcome: "PASS"|"FAILED"|"INCONCLUSIVE", exitCode: 0|1|2, flaky: number}}
 */
export function runOutcome(fixtureResults) {
  // An empty run is not a clean run. Array.prototype.every and .some are
  // vacuously true and false on an empty array, which would otherwise read
  // zero fixtures as a PASS. The caller is expected to guard against this
  // too, but this module does not get to depend on that.
  if (fixtureResults.length === 0) {
    return { outcome: "INCONCLUSIVE", exitCode: 2, flaky: 0 };
  }

  const flaky = fixtureResults.filter((r) => r.result === "FLAKY").length;

  // An infrastructure fault outranks everything. A failed auth or a dropped
  // network that reads as a guardian regression is the fastest way to make
  // people stop trusting the number.
  if (fixtureResults.some((r) => r.error)) {
    return { outcome: "INCONCLUSIVE", exitCode: 2, flaky };
  }

  const clean = fixtureResults.every((r) => r.result === "PASS");
  return clean
    ? { outcome: "PASS", exitCode: 0, flaky }
    : { outcome: "FAILED", exitCode: 1, flaky };
}
