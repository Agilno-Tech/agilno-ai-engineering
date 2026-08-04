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

## What is built and runs today

- **Fixture format** (`fixtures/<id>/`, holding `case.json`, `before/`, `after/`,
  `context.md` and `expected-verdict.txt`). Sixteen fixtures across four
  guardians. A fixture for a commit-level guardian also carries
  `commit_message`, because the message it is judged against does not exist in
  the repository yet.
- **Live invoker** (`invoke-guardian.sh`). The only component in this set that
  knows Claude Code exists. It builds a throwaway git repository per fixture,
  commits the `before/` tree with the fixture project's `CLAUDE.md` and
  `.env.example`, copies `after/` over it, stages the result, and asks the
  named guardian to review `git diff --cached`. Has a dry-run mode that reports
  its plan without calling a model.
- **Verdict parser** (`lib/parse-verdict.mjs`). Reads a guardian's strict verdict
  block into `{ status, codes, ... }`. Fail-closed. An unreadable verdict scores
  as FAIL, never a pass, matching the guardians' own rule.
- **Aggregator** (`lib/aggregate.mjs`). Turns repeated invocations of one
  fixture into one outcome. All of them matching the expectation is PASS, more
  than half is FLAKY, anything less is FAIL. A guardian is an LLM and its
  verdict varies, so instability is measured rather than hidden. It also decides
  the run as a whole, and the header explains why that is not a clean sweep.
- **Runner** (`run.mjs`). Two named modes, `--self-test` and `--live`. Loads
  every fixture, scores each one (status plus required finding codes), prints a
  summary, and appends one line to `scores.jsonl`. In live mode it runs five
  passes per fixture and up to four fixtures at once, genuinely concurrent
  rather than merely written that way.
- **Scoreboard** (`scores.jsonl`). Append-only, one line per run, with a
  timestamp, commit, mode and model. The record over time is what makes this an
  eval and not a demo. It is git-ignored, so it is per machine and says what
  this laptop has paid model calls to measure.
- **Freshness lock** (`freshness-gate.sh`, wired into `.githooks/pre-push`). See
  below.

## On a fresh clone, allow the fixtures past the secret scan

Fixture 002 carries a deliberately invented credential, because the fixture
exists to prove the security guardian catches one. The guardian gate's content
scan reads added lines and blocks anything shaped like a live credential, so it
blocks that fixture on sight. Exempt the fixture tree once:

```bash
printf 'evals/fixtures/*\n' > .claude/secret-scan-allow
```

`.claude/secret-scan-allow` takes one shell glob per line and `#` comments, and
is read by `hooks/guardian-gate.sh`. It is git-ignored on purpose, because what
counts as deliberate test data is a decision each project makes for itself, so
every clone recreates it. Without it you cannot commit a change to any fixture.

## Running it

```
node evals/run.mjs --self-test    # harness only, no model calls, seconds
node evals/run.mjs --live         # real guardians, 80 model calls, minutes
```

`--self-test` reads each fixture's `expected-verdict.txt` and runs it through
the same parse-and-score path with no model call. It proves the harness
plumbing end to end and catches a harness regression, not a guardian
regression.

`--live` invokes `evals/invoke-guardian.sh`, which builds a throwaway git
repository per fixture from its `before/` and `after/` trees, copies in the
fixture project contract, and runs one guardian against the staged diff. The
throwaway repository is not tidiness. A guardian reads `CLAUDE.md` from its
working directory, and run at the root of this repository it would load the
contract that governs this plugin rather than the contract that governs a
delivery project.

Environment variables the runner and the invoker honour:

| Variable | Meaning | Default |
|---|---|---|
| `EVAL_MODEL` | model to pin, recorded in every scoreboard line | `sonnet` |
| `EVAL_RUNS` | passes per fixture in `--live` mode | `5` |
| `EVAL_MIN_RATE` | the pooled floor a run has to clear, as a fraction | `0.85` |
| `EVAL_TIMEOUT_MS` | timeout per invocation, in milliseconds | `300000` (5 minutes) |
| `EVAL_GUARDIAN_CMD` | replaces the bundled invoker entirely, for an installation that runs guardians some other way | `evals/invoke-guardian.sh` |
| `EVAL_COMMIT_MESSAGE` | on the invoker only. The proposed commit message, set by the runner from the fixture's `commit_message` | unset |
| `EVAL_DRY_RUN` | on the invoker only. `1` prints its plan and exits, no model call | unset |

A score without a model name cannot be compared against another score, which is
why `EVAL_MODEL` is recorded rather than assumed.

Each fixture runs five times by default. Five of five is PASS, more than half
is FLAKY, half or fewer is FAIL. A guardian is an LLM and its verdict varies,
so instability is measured rather than hidden.

**A run passes on two rules, not on a clean sweep.** No fixture may be wrong at
least as often as it is right, and the pooled rate across every invocation has
to hold above a floor, 85 percent by default and settable with `EVAL_MIN_RATE`.

The clean sweep this replaced was unusable, and the numbers are worth keeping.
Two full live runs on 2026-08-03, on code differing by two prose
clarifications, returned 11 of 12 and then 8 of 12. Fixture 005 was the control,
untouched by either change, and it moved from 3 of 3 to 2 of 3 between them.
Pooled, the runs were 35 of 36 and 32 of 36 correct, about 93 percent. At that
rate a clean sweep of 36 invocations lands about 7 percent of the time, so the
old criterion asked a healthy suite for something it produces about once in
fourteen attempts, while `.githooks/pre-push` refused every guardian edit until
it happened. The only routes through were rerolling until the dice cooperated
or declaring the change cosmetic, and a gate you pass by rerolling teaches
people the number means nothing.

A regression still fails, and quickly. A guardian that stops catching a planted
defect, or starts blocking a clean fixture, is not a coin flip, so it drops to
half or below and rule one fails the run whatever the pooled rate says.

Exit codes: 0 the run met the criterion, 1 it did not, 2 inconclusive because
the environment or the invoker broke. An infrastructure fault is never reported
as a regression.

## What is measured, and what is not

Sixteen fixtures across four guardians, `security-guardian`,
`no-shortcuts-guardian`, `test-coverage-guardian` and `scope-creep-guardian`.
These four were chosen because their verdict has an objectively correct answer
contained in the diff itself and a canonical vocabulary of finding codes.

`scope-creep-guardian` is the one that needs an input the repository cannot
supply. It judges the diff against a commit message that has not been written
yet, so its fixtures carry `commit_message` in `case.json` and the invoker puts
it in the prompt. Its two must-fail fixtures are deliberately built on the two
codes that cannot be confused with another, a message too vague to justify
anything and a commit carrying two unrelated concerns. `UNDECLARED_CHANGE` and
`INCIDENTAL_REFACTOR` both describe a drive-by cleanup by the letter of the
contract, so a fixture resting on one of them would measure which synonym the
model reached for rather than whether it caught the problem.

Eight fixtures are violations the guardian must catch. Eight are clean changes
it must let through. The balance is the point. A suite made only of must-fail
cases scores a guardian that blocks everything at 100 percent, which measures
paranoia rather than accuracy, and a gate with a high false-positive rate gets
switched off inside a month.

**Four guardians are not measured at all.** `implementation-guardian` and
`spec-alignment-guardian` are measurable, but each fixture needs a document
around it that the diff cannot carry, a plan for one and an approved
specification with its open-questions registry for the other, so they are
deferred on cost per fixture. `doc-consistency-guardian` and
`ux-language-guardian` produce judgment rather than an invariant and need a
rubric first.

`scope-creep-guardian` used to sit in that list on the same cost argument, and
the argument turned out to be wrong. Its extra input is one string, and the
diff its fixtures need is the diff the invoker already builds. Whoever picks up
the next one should check the same way, by reading what the guardian's own
Inputs section actually demands rather than by estimating.

The three deterministic hooks are not evaluated and never will be. They already
carry 128 test scenarios, and they are code, so they take tests. Reviewers and
skills are not evaluated either, on principle. Evaluating them would mean
turning them into rules, which collapses the distinction this set exists to
keep.

## The freshness lock

`evals/freshness-gate.sh` is wired into `.githooks/pre-push`. If a push edits
one of the four measured guardians (`agents/security-guardian.md`,
`agents/no-shortcuts-guardian.md`, `agents/test-coverage-guardian.md`,
`agents/scope-creep-guardian.md`), the gate
asks one question. Has this machine scored the guardian in the shape it is
about to be pushed in.

It answers by reading the local working-tree `evals/scores.jsonl`, taking the
newest record that is both `"mode":"live"` and `"outcome":"PASS"`, reading the
`commit` that record was taken at, and asking git whether any measured guardian
has changed between that commit and the ref being pushed. Nothing changed means
the score still describes the guardians exactly, and the push goes through.
Anything changed means the score on record describes a guardian that is no
longer the one being pushed, and the push is refused.

It exists because an eval nobody runs decays into a promise the README makes
and nobody checks, which is worse than no eval at all. Thirty-six model calls
cannot run on every push, so the lock does not run the suite, it only checks
that somebody did, on this machine, for these guardians.

Three properties are deliberate.

**It reads the working tree, not the push diff.** `evals/scores.jsonl` is
git-ignored. A scoreboard is per machine, it says what this laptop has actually
paid model calls to measure, and it carries real model output, so it is not
repository content. A file git never sees can never appear in a push diff, so a
gate that looked there would refuse every guardian edit forever, including its
own fix.

**The comparison is git-native, not timestamp-based.** Git does not record
modification times, so a timestamp comparison would pass or fail depending on
the order a fresh clone happened to write files, which is a coin toss rather
than a gate.

**Every unclear state refuses.** No scoreboard, no passing live record, a record
with no `commit` field, a `commit` that no longer resolves in this repository, or
a comparison git could not run at all. The unresolvable commit bites after a
rebase or an amend, because rewriting history rewrites shas, and a record
pointing at a sha that no longer exists proves nothing. Re-run the suite, or if
the rewrite provably left every tree untouched, correct the `commit` field in
your local scoreboard to the new sha.

That last case, a comparison that could not run, is worth naming on its own
because it is the one that reads like a pass. `git diff` against a ref this
clone does not have exits non-zero with empty output, which looks exactly like
"no measured guardian changed". Git hands the hook the sha the remote currently
holds, so on a shared branch somebody else's push is enough to produce one.

Its test lives at `tests/test-eval-freshness.sh` and covers twenty scenarios,
fourteen driving the gate script directly and six driving `.githooks/pre-push`
through real stdin.

## Adding a fixture

1. `mkdir -p fixtures/<nnn-short-name>/{before,after}`.
2. Put the pre-change tree in `before/` and only the changed files in `after/`.
   The diff is derived by the invoker, so it cannot drift out of sync with the
   code it describes.
3. Write `case.json` with `guardian`, `gate`, `expect.status`, `expect.codes`,
   `polarity` (`must-fail` or `must-pass`), and a `provenance` line saying which
   real class of miss it freezes. Add `commit_message` when the guardian is
   judged against one, and the runner passes it to the invoker as
   `EVAL_COMMIT_MESSAGE`. A fixture that needs one and omits it is not a harder
   case, it is a different case, because the guardian is then reviewing a diff
   with no message at all.
4. Write `context.md`. It carries the project's rules and nothing else. It must
   never state the finding, name the fix, or say whether the change is correct.
   A context that gives away the verdict turns the fixture into a reading test,
   because the guardian only has to read an instruction rather than detect
   anything. The original fixture in this set named the finding, named the
   correct fix, and said the diff did neither, and had to be rewritten once the
   defect was caught.
5. Add `expected-verdict.txt` in that guardian's exact verdict format, so
   `--self-test` can exercise it. Every measured guardian uses a different
   verdict format. Read the format from that guardian's own agent file rather
   than copying another fixture's shape.
6. Treat every number in `expected-verdict.txt` as a claim, and check it. The
   parser reads the status line and the finding codes, nothing else, so a wrong
   `File:` line, a line range in `Inputs read` that points at the wrong lines
   or does not exist, a `Rule:` citation pointing at unrelated boilerplate, or
   a label naming a section the citation does not actually name, will never
   surface on their own. All four of those shipped in the same fixture before
   review caught them one at a time. Open every file a reference verdict cites
   and count the lines yourself, do not trust the number you typed.
7. Keep the balance even. If you add a must-fail fixture, add a must-pass one.

## What comes next

1. ~~Guardian regression fixtures.~~ Done, twelve of them across three
   guardians.
2. **Rubric-scored guardians.** Explicit scoring dimensions instead of prose
   judgment, validated against these fixtures. That is what unlocks the two
   judgment guardians listed above as unmeasured. The two document guardians do
   not need it and need a fixture that carries a plan and a specification.
3. **Trajectory checks.** Assert the required gates G1 to G6 fired, in order,
   with their verdicts, on a real run. This needs a durable record of which gate
   fired with which verdict, the same log that observability needs.
   `scores.jsonl` is the first file in that shape.

**CI runs the repository gate, not the live evals.** `.github/workflows/verify.yml`
runs on every push to main, on every pull request, and on manual dispatch. It
runs `verify-set.sh`, the three hook gate suites, and the eval self-test, none
of which call a model or need a secret. It does not run `--live`, and that is
still a deliberate decision worth stating: a scheduled live run would need a
model API key as a secret in a public repository and would spend real money on
every trigger, so the live suite stays a local, pre-release command for now.
Whoever takes ownership of the suite can revisit it.
