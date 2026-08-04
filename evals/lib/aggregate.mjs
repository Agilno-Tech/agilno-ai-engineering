// aggregate.mjs. Turn N invocations of one fixture into one outcome, and N
// fixture outcomes into one run outcome.
//
// A guardian is an LLM, so the same fixture can return PASS on one call and
// FAIL on the next. FLAKY is kept as its own result rather than folded into
// FAIL, because instability is a real property of the gate and the most
// interesting number this suite produces. Hiding it would be the one thing
// that makes the score dishonest.
//
// WHY THE RUN CRITERION IS NOT "EVERY FIXTURE UNANIMOUS". That is what it was
// until 2026-08-03, and it made the scoreboard unusable as a gate. Two full
// live runs that day, on code that differed by two prose clarifications,
// returned 11 of 12 and then 8 of 12. The control is fixture 005, which nobody
// had touched and which moved from 3 of 3 to 2 of 3 between them. Pooled, the
// two runs were 35 of 36 and 32 of 36 correct invocations, about 93 percent.
//
// At that rate the chance of all 36 invocations landing correct is roughly 7
// percent. So the old criterion demanded an event that a perfectly healthy
// suite produces about once in fourteen attempts, and `.githooks/pre-push`
// refuses a guardian edit until it happens. The only ways through are to run
// the suite until the dice cooperate, which is gaming the gate, or to declare
// the change cosmetic and skip the gate, which is worse. A gate people can only
// pass by rerolling teaches them the number means nothing.
//
// So the criterion is now two rules that a regression trips and noise does not:
//
//   1. NO FIXTURE MAY BE WRONG MORE OFTEN THAN IT IS RIGHT. A fixture at or
//      below half is FAIL, and one FAIL fails the run. A guardian that stops
//      catching a planted defect, or starts blocking a clean one, lands here
//      almost immediately, because a real regression is not a coin flip.
//   2. THE POOLED RATE HOLDS ABOVE A FLOOR. Rule 1 reads each fixture alone,
//      so a broad sag that leaves every fixture just above half would slip
//      past it. The pooled rate over every invocation catches that shape.
//
// FLAKY still counts, still prints, and still goes into the record. A run can
// pass with flaky fixtures in it, and the number of them is the trend worth
// watching. What changed is that instability is now reported rather than
// treated as a failure, which is the honest reading of what it is.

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

/** The pooled floor, as a fraction of all invocations. Overridable per run. */
export const DEFAULT_MIN_RATE = 0.85;

/**
 * @param {Array<{result: string, passes?: number, runs?: number, error?: string}>} fixtureResults
 * @param {{minRate?: number}} [opts]
 * @returns {{outcome: "PASS"|"FAILED"|"INCONCLUSIVE", exitCode: 0|1|2, flaky: number,
 *           failed: number, rate: number, minRate: number, reason: string}}
 */
export function runOutcome(fixtureResults, opts = {}) {
  const minRate = opts.minRate ?? DEFAULT_MIN_RATE;

  // An empty run is not a clean run. Array.prototype.every and .some are
  // vacuously true and false on an empty array, which would otherwise read
  // zero fixtures as a PASS. The caller is expected to guard against this
  // too, but this module does not get to depend on that.
  if (fixtureResults.length === 0) {
    return {
      outcome: "INCONCLUSIVE",
      exitCode: 2,
      flaky: 0,
      failed: 0,
      rate: 0,
      minRate,
      reason: "no fixtures ran",
    };
  }

  const flaky = fixtureResults.filter((r) => r.result === "FLAKY").length;
  const failed = fixtureResults.filter((r) => r.result === "FAIL").length;

  const totalRuns = fixtureResults.reduce((n, r) => n + (r.runs || 0), 0);
  const totalPasses = fixtureResults.reduce((n, r) => n + (r.passes || 0), 0);
  const rate = totalRuns ? totalPasses / totalRuns : 0;

  const base = { flaky, failed, rate, minRate };

  // An infrastructure fault outranks everything. A failed auth or a dropped
  // network that reads as a guardian regression is the fastest way to make
  // people stop trusting the number.
  if (fixtureResults.some((r) => r.error)) {
    return { ...base, outcome: "INCONCLUSIVE", exitCode: 2, reason: "an invocation errored" };
  }

  // Rule 2 pools passes and runs, so with no invocation data at all there is no
  // pooled rate and nothing for the floor to compare against. Falling through,
  // that shape read FAILED with the reason "pooled rate 0.0% is below the 85%
  // floor, over 0 invocations", a sentence that describes nothing and reports a
  // regression that was never measured. It gets the same answer as the empty
  // list above, on the same argument: an input this module cannot judge is
  // inconclusive rather than a failure.
  //
  // run.mjs writes both fields on every record it produces, including for an
  // errored invocation, so this holds the caller contract rather than guarding
  // against any run the suite actually performs.
  if (totalRuns === 0) {
    return {
      ...base,
      outcome: "INCONCLUSIVE",
      exitCode: 2,
      reason: "no fixture carried any invocation data",
    };
  }

  // Rule 1.
  if (failed > 0) {
    const names = fixtureResults
      .filter((r) => r.result === "FAIL")
      .map((r) => `${r.id || "?"} ${r.passes}/${r.runs}`)
      .join(", ");
    return {
      ...base,
      outcome: "FAILED",
      exitCode: 1,
      reason: `wrong at least as often as right: ${names}`,
    };
  }

  // Rule 2.
  if (rate < minRate) {
    return {
      ...base,
      outcome: "FAILED",
      exitCode: 1,
      reason:
        `pooled rate ${(rate * 100).toFixed(1)}% is below the ` +
        `${(minRate * 100).toFixed(0)}% floor, over ${totalRuns} invocations`,
    };
  }

  return {
    ...base,
    outcome: "PASS",
    exitCode: 0,
    reason: flaky
      ? `${flaky} fixture(s) unstable but none wrong more often than right`
      : "every fixture unanimous",
  };
}
