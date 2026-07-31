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
//   (live)             Set EVAL_GUARDIAN_CMD to a command that takes a fixture
//                      and prints that guardian's verdict on stdout. This is the
//                      real eval. The command is site-specific because a single
//                      guardian is invoked by the orchestrator as a subagent,
//                      not by a documented CLI (see evals/README.md). Wire it
//                      once, to however this project runs a guardian headlessly.
//
// The command receives, in its environment:
//   EVAL_FIXTURE_DIR   absolute path to the fixture directory
//   EVAL_GUARDIAN      the guardian name, e.g. security-guardian
//   EVAL_INPUT         absolute path to the input diff
//   EVAL_CONTEXT       absolute path to the context file
//
// Usage:
//   node evals/run.mjs --self-test
//   EVAL_GUARDIAN_CMD='<your headless guardian command>' node evals/run.mjs
//
// Exit code is non-zero if any fixture fails, so CI can gate on it.

import { readFileSync, readdirSync, existsSync, appendFileSync, statSync } from "node:fs";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { execSync, spawnSync } from "node:child_process";
import { parseVerdict } from "./lib/parse-verdict.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const FIXTURES = join(HERE, "fixtures");
const SCORES = join(HERE, "scores.jsonl");

const mode = process.argv.includes("--self-test") ? "self-test" : "live";
if (mode === "live" && !process.env.EVAL_GUARDIAN_CMD) {
  fail(
    "No invoker. Either run with --self-test to check the harness, or set\n" +
      "EVAL_GUARDIAN_CMD to a command that prints a guardian verdict on stdout.\n" +
      "See evals/README.md, section 'Wiring the live guardian invoker'."
  );
}

const fixtures = loadFixtures();
if (fixtures.length === 0) fail(`No fixtures found under ${FIXTURES}`);

const results = fixtures.map((fx) => scoreFixture(fx, mode));
const passed = results.filter((r) => r.ok).length;
const failed = results.length - passed;

report(results);
recordRun({ mode, total: results.length, passed, failed, results });

process.exit(failed === 0 ? 0 : 1);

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

function scoreFixture(fx, mode) {
  const c = fx.case;
  let verdictText;
  try {
    verdictText = mode === "self-test" ? readReference(fx) : invokeLive(fx);
  } catch (e) {
    return { id: c.id, ok: false, error: String(e.message || e), want: c.expect };
  }

  const v = parseVerdict(verdictText);
  const wantStatus = c.expect.status;
  const wantCodes = c.expect.codes || [];
  const missingCodes = wantCodes.filter((code) => !v.codes.includes(code));
  const statusOk = v.status === wantStatus;
  const ok = statusOk && missingCodes.length === 0;

  return {
    id: c.id,
    guardian: c.guardian,
    ok,
    gotStatus: v.status,
    wantStatus,
    gotCodes: v.codes,
    missingCodes,
    parsed: v.parsed,
  };
}

function readReference(fx) {
  const ref = join(fx.dir, fx.case.reference || "expected-verdict.txt");
  if (!existsSync(ref)) throw new Error(`missing reference verdict: ${ref}`);
  return readFileSync(ref, "utf8");
}

function invokeLive(fx) {
  const env = {
    ...process.env,
    EVAL_FIXTURE_DIR: fx.dir,
    EVAL_GUARDIAN: fx.case.guardian,
    EVAL_INPUT: fx.case.input ? join(fx.dir, fx.case.input) : "",
    EVAL_CONTEXT: fx.case.context ? join(fx.dir, fx.case.context) : "",
  };
  const r = spawnSync("sh", ["-c", process.env.EVAL_GUARDIAN_CMD], {
    env,
    encoding: "utf8",
    maxBuffer: 32 * 1024 * 1024,
  });
  if (r.status !== 0) {
    throw new Error(`invoker exited ${r.status}: ${(r.stderr || "").trim().slice(0, 400)}`);
  }
  return r.stdout || "";
}

function report(results) {
  const line = "-".repeat(60);
  console.log(line);
  console.log("Guardian regression eval");
  console.log(line);
  for (const r of results) {
    const tag = r.ok ? "PASS" : "FAIL";
    console.log(`[${tag}] ${r.id}`);
    if (!r.ok) {
      if (r.error) console.log(`       error: ${r.error}`);
      else {
        if (r.gotStatus !== r.wantStatus)
          console.log(`       status: got ${r.gotStatus}, want ${r.wantStatus}`);
        if (r.missingCodes && r.missingCodes.length)
          console.log(`       missing codes: ${r.missingCodes.join(", ")}`);
      }
    }
  }
  const passed = results.filter((r) => r.ok).length;
  console.log(line);
  console.log(`Score: ${passed}/${results.length} fixtures passed`);
  console.log(line);
}

function recordRun(summary) {
  const entry = {
    ts: new Date().toISOString(),
    commit: gitShort(),
    mode: summary.mode,
    total: summary.total,
    passed: summary.passed,
    failed: summary.failed,
    fixtures: summary.results.map((r) => ({ id: r.id, ok: r.ok })),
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
