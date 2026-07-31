# evals

Guardian regression evals for this plugin. A fixed set of code cases with a
known-correct guardian verdict, replayed against the guardians so a future change
cannot silently weaken a check. This is the first real eval suite for the
governance layer.

## Why this exists

This plugin already has two kinds of gate: deterministic hooks
(`hooks/`) and the LLM guardians (`agents/`). Neither is scored
against a fixed set or tracked over time. So "the security-guardian catches a
missing ownership filter" is a claim, not a measured fact. An eval turns it into
a measured fact, and a measurement that can regress.

The rule this suite follows is **the system leads the docs**. A page that says
"we run evals" may only be written once a command here produces a real number.
Nothing about evals goes on a public page before this runs for real.

## What is built and runs today

- **Fixture format** (`fixtures/<id>/case.json` plus its input, context, and a
  reference verdict). One fixture per known case.
- **Verdict parser** (`lib/parse-verdict.mjs`). Reads a guardian's strict verdict
  block into `{ status, codes, ... }`. Fail-closed. An unreadable verdict scores
  as FAIL, never a pass, matching the guardians' own rule.
- **Runner** (`run.mjs`). Scores each fixture (status plus required finding
  codes), prints a summary, and appends one line to `scores.jsonl`.
- **Scoreboard** (`scores.jsonl`). Append-only, one line per run, with a
  timestamp and commit. The record over time is what makes this an eval and not
  a demo.
- **Self-test** (`node run.mjs --self-test`). Runs each fixture's reference
  verdict through the parse-and-score path. It proves the harness plumbing with
  no model call. It catches a harness regression, not a guardian regression.

```
node evals/run.mjs --self-test
```

The parser has teeth. A guardian that PASSes a vulnerable diff parses as PASS and
fails the fixture, a mangled verdict fails closed, and only the exact required
status and code pass.

## What is not wired

The live guardian invoker. `run.mjs` defines the contract through
`EVAL_GUARDIAN_CMD` and the self test proves the harness works, but nothing
invokes a real guardian yet, because a guardian is dispatched by an orchestrator
and has no headless command line. That was left open on purpose rather than
invented.

One fixture exists. It is a real missed ownership filter, frozen from a security
hardening change where review caught an endpoint that had none, and
`security-guardian` must FAIL it with `MISSING_OWNERSHIP_CHECK`. One fixture is
a scoreboard with one row on it, which is the honest description.

## Wiring the live guardian invoker

The self-test cannot catch a guardian regression, because it does not call a
guardian. The live run does. It is one honest config point, deliberately not
guessed here.

A single guardian is invoked by the orchestrator (the main Claude session) as a
subagent. There is no documented CLI that runs one guardian headlessly and prints
its verdict, and `scripts/guardian-verify.sh` says so directly: the pass marker
"cannot verify that guardians actually ran, only the orchestrator knows that". So
the command that runs a guardian headlessly is specific to how this project runs
Claude in a pipeline, and the team wires it once.

Set `EVAL_GUARDIAN_CMD` to a command that prints the guardian's verdict on
stdout. It receives, in its environment:

| Variable | Meaning |
|---|---|
| `EVAL_FIXTURE_DIR` | absolute path to the fixture directory |
| `EVAL_GUARDIAN` | the guardian name, e.g. `security-guardian` |
| `EVAL_INPUT` | absolute path to the input diff |
| `EVAL_CONTEXT` | absolute path to the context file |

```
EVAL_GUARDIAN_CMD='<your headless guardian command>' node evals/run.mjs
```

The runner exits non-zero if any fixture fails, so CI can gate on it.

## Adding a fixture

1. `mkdir fixtures/<nnn-short-name>`.
2. Write `case.json` with `guardian`, `gate`, `expect.status`, `expect.codes`,
   and a `provenance` line saying which real miss it freezes.
3. Add the `input` (a diff or file) and a `context.md`.
4. Add `expected-verdict.txt`, a reference verdict in the guardian's exact format,
   so `--self-test` can exercise it.
5. Prefer fixtures drawn from real misses. A fixture that never failed on a real
   project is a guess about what matters.

## What comes next (not built here)

This scaffold is step 1 of three:

1. **Guardian regression fixtures.** Started here, with fixture 001 and one
   guardian. Grow the set, one real miss at a time.
2. **Rubric-scored guardians.** Give each guardian explicit scoring dimensions
   instead of prose judgment. Validate each rubric change against these fixtures.
3. **Trajectory checks.** Assert that the required gates G1 to G6 fired, in
   order, with their verdicts, on a real run.

Step 3 needs a durable record of which gate fired with which verdict. That record
does not exist yet, and it is the same durable outcomes log that observability
(Phase 4) needs. Build it once and both phases use it. `scores.jsonl` is the
first file in that shape. A `gate-log.jsonl` in the same format is the natural
next one.

## Fixture 001, provenance

`001-missed-ownership-filter` freezes the class of miss from the security-hardening
epic, where a real review caught one endpoint left out of the first permissions
sweep. The code is synthetic and carries no client identity. It is a BOLA. A
handler loads a record by id and returns it without checking the record belongs
to the caller. The security-guardian must return `FAIL` with
`MISSING_OWNERSHIP_CHECK`.
