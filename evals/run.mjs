#!/usr/bin/env node
// run.mjs. The guardian regression eval runner.
//
// For each fixture it obtains a guardian verdict, parses it, and checks the
// verdict against what the fixture says the guardian MUST return. It prints a
// score and appends one line to scores.jsonl so the result is tracked over
// time. A run with a passing score today and a failing score next month is the
// signal. Without the record it would be a demo, not an eval.
//
// Two ways to get the verdict:
//
//   --self-test        Read each fixture's expected-verdict.txt and run it
//                      through the same parse-and-score path. This proves the
//                      harness plumbing (fixtures, parser, scoring, scoreboard)
//                      end to end, with no model call. It cannot catch a
//                      guardian regression, only a harness regression.
//
//   --live              Run the real guardian, five passes per fixture by
//                      default. Costs money, so it is opt-in rather than a
//                      fallback. Uses the bundled evals/invoke-guardian.sh
//                      unless EVAL_GUARDIAN_CMD names a different command,
//                      which lets an installation run guardians some other
//                      way (see evals/README.md).
//
// The invoker receives, in its environment:
//   EVAL_FIXTURE_DIR   absolute path to the fixture directory
//   EVAL_GUARDIAN      the guardian name, e.g. security-guardian
//   EVAL_MODEL         the model to run, e.g. sonnet
//   EVAL_COMMIT_MESSAGE  the fixture's commit_message, only when it has one
//
// This script itself also reads, in --live mode:
//   EVAL_RUNS          passes per fixture               (default 5)
//   EVAL_MIN_RATE      pooled floor, as a fraction        (default 0.85)
//   EVAL_TIMEOUT_MS    per-invocation timeout, in ms     (default 300000, 5 minutes)
//
// Usage:
//   node evals/run.mjs --self-test    harness only, no model calls, 1 pass
//   node evals/run.mjs --live         real guardians, 5 passes per fixture
//
// WHAT MAKES A RUN PASS. Not a clean sweep. A run passes when no fixture is
// wrong at least as often as it is right, and the pooled rate over every
// invocation holds above the floor. lib/aggregate.mjs carries the measurements
// that criterion came from and why the clean sweep it replaced could not be
// met by a healthy suite.
//
// Exit codes: 0 the run met the criterion, 1 it did not,
// 2 inconclusive because the environment or the invoker broke.

import { readFileSync, readdirSync, existsSync, appendFileSync, statSync } from "node:fs";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { execSync, execFile } from "node:child_process";
import { promisify } from "node:util";
import { parseVerdict } from "./lib/parse-verdict.mjs";
import { aggregate, runOutcome, DEFAULT_MIN_RATE } from "./lib/aggregate.mjs";

const execFileAsync = promisify(execFile);

const HERE = dirname(fileURLToPath(import.meta.url));
const FIXTURES = join(HERE, "fixtures");
const SCORES = join(HERE, "scores.jsonl");

const SELF_TEST = process.argv.includes("--self-test");
const LIVE = process.argv.includes("--live");

if (SELF_TEST === LIVE) {
  fail(
    "Choose exactly one mode.\n" +
      "  node evals/run.mjs --self-test   check the harness, no model calls\n" +
      "  node evals/run.mjs --live        run real guardians, costs money\n"
  );
}

const mode = SELF_TEST ? "self-test" : "live";
const MODEL = process.env.EVAL_MODEL || "sonnet";
const RUNS = SELF_TEST ? 1 : Number(process.env.EVAL_RUNS || 5);
if (!Number.isInteger(RUNS) || RUNS <= 0) {
  fail(`EVAL_RUNS must be an integer greater than zero, got: ${process.env.EVAL_RUNS}`);
}

// The pooled floor the run has to clear. See lib/aggregate.mjs for why the
// criterion is a floor and a per-fixture majority rather than a clean sweep.
const MIN_RATE = Number(process.env.EVAL_MIN_RATE ?? DEFAULT_MIN_RATE);
if (!(MIN_RATE > 0 && MIN_RATE <= 1)) {
  fail(`EVAL_MIN_RATE must be a fraction above 0 and at most 1, got: ${process.env.EVAL_MIN_RATE}`);
}
const CONCURRENCY = SELF_TEST ? 1 : 4;
const TIMEOUT_MS = Number(process.env.EVAL_TIMEOUT_MS || 5 * 60 * 1000);
if (!Number.isInteger(TIMEOUT_MS) || TIMEOUT_MS <= 0) {
  fail(`EVAL_TIMEOUT_MS must be an integer greater than zero, got: ${process.env.EVAL_TIMEOUT_MS}`);
}

// The default invoker ships with this repo. An installation that runs
// guardians some other way overrides EVAL_GUARDIAN_CMD and this file never
// needs to know about it.
const INVOKER =
  process.env.EVAL_GUARDIAN_CMD || join(HERE, "invoke-guardian.sh");

const fixtures = loadFixtures();
if (fixtures.length === 0) fail(`No fixtures found under ${FIXTURES}`);

const results = await mapWithLimit(fixtures, CONCURRENCY, (fx) =>
  scoreFixture(fx, mode, RUNS)
);
const summary = runOutcome(results, { minRate: MIN_RATE });

report(results, summary);
recordRun({ mode, results, summary });

process.exit(summary.exitCode);

// ---------------------------------------------------------------------------

function loadFixtures() {
  if (!existsSync(FIXTURES)) return [];
  return readdirSync(FIXTURES)
    .map((name) => join(FIXTURES, name))
    .filter((p) => statSync(p).isDirectory() && existsSync(join(p, "case.json")))
    .map((dir) => {
      const c = JSON.parse(readFileSync(join(dir, "case.json"), "utf8"));
      return { dir, case: c };
    })
    .sort((a, b) => a.case.id.localeCompare(b.case.id));
}

// Run tasks with a cap on how many are in flight. 16 fixtures times the default
// 5 passes is 80 model calls, and sequentially that is most of an hour of
// waiting.
async function mapWithLimit(items, limit, fn) {
  const out = new Array(items.length);
  let next = 0;
  const workers = Array.from({ length: Math.min(limit, items.length) }, async () => {
    while (true) {
      const i = next++;
      if (i >= items.length) return;
      out[i] = await fn(items[i], i);
    }
  });
  await Promise.all(workers);
  return out;
}

async function scoreOnce(fx, mode) {
  const c = fx.case;
  const verdictText = mode === "self-test" ? readReference(fx) : await invokeLive(fx);
  const v = parseVerdict(verdictText);
  const wantCodes = c.expect.codes || [];
  const missingCodes = wantCodes.filter((code) => !v.codes.includes(code));
  return {
    ok: v.status === c.expect.status && missingCodes.length === 0,
    gotStatus: v.status,
    gotCodes: v.codes,
    missingCodes,
    parsed: v.parsed,
  };
}

async function scoreFixture(fx, mode, runs) {
  const c = fx.case;
  const attempts = [];
  for (let i = 0; i < runs; i++) {
    try {
      attempts.push(await scoreOnce(fx, mode));
    } catch (e) {
      // An invoker that cannot run is an infrastructure fault, not a verdict.
      return {
        id: c.id,
        guardian: c.guardian,
        result: "FAIL",
        passes: 0,
        runs,
        error: String(e.message || e),
        wantStatus: c.expect.status,
      };
    }
  }
  const passes = attempts.filter((a) => a.ok).length;
  const last = attempts[attempts.length - 1];
  return {
    id: c.id,
    guardian: c.guardian,
    result: aggregate(passes, runs),
    passes,
    runs,
    gotStatus: last.gotStatus,
    wantStatus: c.expect.status,
    gotCodes: last.gotCodes,
    missingCodes: last.missingCodes,
    parsed: last.parsed,
  };
}

function readReference(fx) {
  const ref = join(fx.dir, fx.case.reference || "expected-verdict.txt");
  if (!existsSync(ref)) throw new Error(`missing reference verdict: ${ref}`);
  return readFileSync(ref, "utf8");
}

async function invokeLive(fx) {
  const env = {
    ...process.env,
    EVAL_FIXTURE_DIR: fx.dir,
    EVAL_GUARDIAN: fx.case.guardian,
    EVAL_MODEL: MODEL,
  };
  // A commit-level guardian is invoked with a message that does not exist in
  // the repository yet, so the fixture carries it and the invoker puts it in
  // the prompt. Set only when the fixture has one, because an empty variable
  // and an absent one have to mean the same thing to the invoker.
  if (fx.case.commit_message) env.EVAL_COMMIT_MESSAGE = fx.case.commit_message;
  const opts = {
    env,
    encoding: "utf8",
    maxBuffer: 32 * 1024 * 1024,
    timeout: TIMEOUT_MS,
    killSignal: "SIGTERM",
  };
  // EVAL_GUARDIAN_CMD, when set, is a shell command string chosen by whoever
  // runs the eval. It may carry arguments, pipes or redirects, so it keeps
  // going through a shell unchanged, quoting is that person's
  // responsibility. The bundled default invoker is a plain path to an
  // executable with no arguments and needs no shell, so it is spawned
  // directly. Routing it through a shell would word-split a checkout path
  // containing a space, which is ordinary on macOS and inside synced
  // folders.
  const [file, args] = process.env.EVAL_GUARDIAN_CMD
    ? ["sh", ["-c", INVOKER]]
    : [INVOKER, []];
  try {
    const { stdout } = await execFileAsync(file, args, opts);
    return stdout || "";
  } catch (e) {
    if (e.killed) {
      throw new Error(`invoker timed out after ${TIMEOUT_MS}ms: ${INVOKER}`);
    }
    if (typeof e.code !== "number") {
      // The child process never delivered a completed run, e.g. it could not
      // be spawned at all (missing file, an executable bit lost to a zip
      // download or core.fileMode=false) or it tripped the output cap. A
      // real non-zero exit is handled below with its real stderr, this
      // branch is everything upstream of that, and it must never read as an
      // empty, unusable message the way `invoker exited null:` once did.
      throw new Error(`invoker could not start (${INVOKER}): ${e.message}`);
    }
    const stderr = String(e.stderr || "").trim().slice(0, 400);
    throw new Error(`invoker exited ${e.code}: ${stderr}`);
  }
}

function report(results, summary) {
  const line = "-".repeat(60);
  console.log(line);
  console.log(`Guardian regression eval  (${mode}, model ${MODEL}, ${RUNS} run(s) per fixture)`);
  console.log(line);
  for (const r of results) {
    console.log(`[${r.result.padEnd(5)}] ${r.id}  ${r.passes}/${r.runs}`);
    if (r.result !== "PASS") {
      if (r.error) console.log(`         error: ${r.error}`);
      else {
        if (r.gotStatus !== r.wantStatus)
          console.log(`         status: got ${r.gotStatus}, want ${r.wantStatus}`);
        if (r.missingCodes && r.missingCodes.length)
          console.log(`         missing codes: ${r.missingCodes.join(", ")}`);
      }
    }
  }
  const passed = results.filter((r) => r.result === "PASS").length;
  const totalRuns = results.reduce((n, r) => n + (r.runs || 0), 0);
  const totalPasses = results.reduce((n, r) => n + (r.passes || 0), 0);
  console.log(line);
  console.log(
    `Score: ${passed}/${results.length} fixtures unanimous, ` +
      `${summary.flaky} unstable, ${summary.failed} wrong more often than right`
  );
  console.log(
    `Rate:  ${totalPasses}/${totalRuns} invocations correct ` +
      `(${(summary.rate * 100).toFixed(1)}%, floor ${(summary.minRate * 100).toFixed(0)}%)`
  );
  console.log(`Outcome: ${summary.outcome}, ${summary.reason}`);
  console.log(line);
}

function recordRun({ mode, results, summary }) {
  const entry = {
    ts: new Date().toISOString(),
    commit: gitShort(),
    mode,
    model: MODEL,
    runs_per_fixture: RUNS,
    outcome: summary.outcome,
    reason: summary.reason,
    rate: Number(summary.rate.toFixed(4)),
    min_rate: summary.minRate,
    total: results.length,
    passed: results.filter((r) => r.result === "PASS").length,
    flaky: summary.flaky,
    failed: results.filter((r) => r.result === "FAIL").length,
    fixtures: results.map((r) => ({
      id: r.id,
      guardian: r.guardian,
      result: r.result,
      passes: r.passes,
      runs: r.runs,
    })),
  };
  appendFileSync(SCORES, JSON.stringify(entry) + "\n");
  console.log(`Recorded to ${SCORES.replace(resolve(HERE, ".."), ".")}`);
}

function gitShort() {
  try {
    return execSync("git rev-parse --short HEAD", { encoding: "utf8" }).trim();
  } catch {
    return "unknown";
  }
}

function fail(msg) {
  console.error(msg);
  process.exit(2);
}
