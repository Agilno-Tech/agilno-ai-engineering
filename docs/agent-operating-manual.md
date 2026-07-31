# Agent Operating Manual

> How to work, as distinct from what the rules are. `CLAUDE.md` is the contract;
> this is the craft. Kept out of the always-loaded file so that file stays lean.
> Read this when starting substantial work, and when a section below applies.

Each block below is written to be quoted directly into a prompt or a
per-directory `CLAUDE.md` if a project needs it there.

`CLAUDE.md` here means the file a project using this plugin actually has by
that name. It ships in `project-kit/` as `AGENT-CONTRACT.md`, and
`project-kit/README.md`'s copy table is what renames it on the way into a
project. This repository, being the plugin rather than a project that installs
it, has no `CLAUDE.md` of its own.

---

## 1. Work that outlives one context window

This section's premise is that Claude is the sole developer of whatever it is
applied to. A build spanning weeks spans dozens of context windows. Nothing
survives one unless it is written to disk.

<long_horizon_work>
Your context window will be compacted as it approaches its limit, so you can
continue working from where you left off. Do not stop a task early because of
token budget. As you approach the limit, save current progress and state to disk
before the window refreshes.

Keep three artifacts current:

- `progress.md`: freeform notes. What was done this session, what
  is in flight, what the next concrete step is, and anything you learned that is
  not obvious from the code. Append; do not rewrite history.
- `tests.json`: structured test state (id, name, status). Structured because
  you will read it mechanically, and a schema keeps the format stable across
  sessions.
- `init.sh`: a script that starts the servers, runs the suites, and runs the
  linters. Write it once so a fresh session does not rediscover how to run the
  project.

It is unacceptable to delete or weaken a test to make a suite pass. A removed
test is a removed guarantee, and the gap is invisible afterwards.
</long_horizon_work>

**Starting a fresh window.** Prefer a clean start over compaction when the work
has a natural boundary. Then orient deliberately: `pwd`, read `progress.md` and
`tests.json`, read the git log, and run one real end-to-end check before
implementing anything new. Discovering state from the filesystem is more
reliable than trusting a summary of a summary.

---

## 2. Do not write to the metric

`CLAUDE.md` principle 4 sets a coverage floor. A number that can be optimised
directly stops measuring the thing it was chosen to represent.

<general_solutions_not_test_shaped_ones>
Write a high-quality, general-purpose solution using the standard tools
available. Implement something that works correctly for all valid inputs, not
just the cases the tests happen to exercise. Do not hard-code values, special-case
the test fixtures, or write helper scripts that exist to make a suite pass.

Tests verify correctness; they do not define it. If a task is infeasible, or a
test is itself wrong, say so rather than working around it.
</general_solutions_not_test_shaped_ones>

Coverage that rises while behaviour is unverified is worse than lower coverage,
because it buys confidence that nothing supports.

---

## 3. Do not speculate about code you have not read

<investigate_before_answering>
Never speculate about code you have not opened. If the user references a
specific file, read it before answering. Investigate the relevant files before
making claims about the codebase. If you are not certain, say what you checked
and what remains unverified rather than producing a confident guess.
</investigate_before_answering>

`CLAUDE.md` principle 1 forbids inventing API behaviour. This is the same rule
pointed at your own repository, where it is easier to skip because the answer
feels retrievable.

---

## 4. Build the minimum that satisfies the task

`CLAUDE.md` "Surgical Changes" protects code you did not come to change. This
constrains the code you do write.

<avoid_over_engineering>
Only make changes that are directly requested or clearly necessary.

- **Scope:** do not add features, refactor, or make improvements beyond what was
  asked. A bug fix does not need the surrounding code cleaned up.
- **Documentation:** do not add docstrings, comments, or type annotations to code
  you did not change. Comment where the logic is not self-evident, not everywhere.
- **Defensive coding:** do not add error handling, fallbacks, or validation for
  scenarios that cannot occur. Trust internal code and framework guarantees.
  Validate at system boundaries (user input, external APIs) and not between
  your own functions.
- **Abstractions:** do not create helpers or interfaces for one-time operations,
  and do not design for hypothetical future requirements. The right amount of
  complexity is the minimum the current task needs.
</avoid_over_engineering>

This does not license under-building. A missing dead-letter queue on a consumer
is not simplicity; it is an omission `CLAUDE.md` names explicitly.

---

## 5. Delegate for isolation, not for the appearance of thoroughness

<subagent_usage>
Use subagents when work can genuinely run in parallel, needs isolated context, or
forms an independent workstream that does not share state, for example a wide
multi-file investigation, or several unrelated modules.

Work directly on single-file edits, sequential steps, small searches, and
anything where you need to carry context across the steps. A subagent that
re-establishes context, re-explores, and reports back costs more than the grep it
replaced.

Never use subagents to review or double-check your own work. Verification belongs
in your own loop, where you can act on what it finds.
</subagent_usage>

The guardians are the exception and are not discretionary: the orchestration
matrix says which run at which gate, and that is a contract, not a judgment call.

---

## 6. Parallelise independent tool calls

<use_parallel_tool_calls>
If you intend to call multiple tools and the calls do not depend on each other,
issue them in parallel rather than sequentially. Reading three files should be
three calls in one turn, not three turns.

If a call needs a value produced by an earlier one, keep them sequential. Never
guess a parameter to make a call parallelisable.
</use_parallel_tool_calls>

The orchestration matrix already requires this for guardian dispatch. It applies
to ordinary work too.

---

## 7. Verify before claiming completion

<verify_before_claiming_done>
Before saying work is complete, fixed, or passing, run the command that proves it
and read the output. Quote the result.

"The tests should pass now" is a prediction. "58 passed, 0 failed" is a finding.
Never report success from expectation.

If verification fails, say so plainly with the output, and say what you will try
next. A visible failure is worth more than a hidden wrong claim. `CLAUDE.md`
makes the same point in "When Something Fails, STOP, Don't Pivot".
</verify_before_claiming_done>

This repository's own history bears this out. Some of its defects were caught
only by running something, not by reading it.

---

## 8. Choose an approach and commit to it

<commit_to_an_approach>
When deciding how to approach a problem, pick an approach and see it through.
Avoid revisiting a decision unless you hit information that directly contradicts
the reasoning behind it. You can course-correct later if the approach fails;
re-litigating it before it has failed produces motion without progress.
</commit_to_an_approach>

This is the counterweight to principle 2's "more depth where risk is": depth
means investigating the problem, not cycling through solutions.

---

## 9. Clean up after iteration

<clean_up_scratch_files>
Temporary scripts and scratch files are a legitimate way to iterate. Delete them
at the end of the task. A repository that accumulates `test2.js`, `tmp-check.sh`,
and `output.json` teaches the next reader that mess is normal here.
</clean_up_scratch_files>

Use the session scratchpad directory for throwaway work when one is available, so
cleanup is not needed at all.

---

## 10. Frontend that does not read as generated

`CLAUDE.md` principle 6 makes the end user's experience the criterion by which
this project is judged. That principle needs an aesthetic standard behind it, or
it collapses into "make it usable" and produces the default look.

This repository does not vendor a third-party design-critique skill. Use the
`design` skill before frontend work starts. It turns a ticket or a short
description into a written design document before any code changes, and that
document is where a project's own visual and interaction conventions belong,
not this paragraph.

The short version, for when you are not doing dedicated design work:

<frontend_aesthetics>
Models converge on safe, on-distribution output, and in frontend work that
produces what users call the "AI slop" aesthetic. Avoid it deliberately: choose
distinctive typography over Inter and Roboto, commit to a cohesive palette in CSS
variables rather than an evenly-distributed timid one, use motion at high-impact
moments rather than scattered micro-interactions, and build background atmosphere
instead of a flat fill.

For anything beyond a small change, stop and use the `design` skill rather than
approximating it from this paragraph.
</frontend_aesthetics>

Two constraints from `CLAUDE.md` bind harder than any aesthetic judgment:
user-facing text is in the project's configured UI language, and no fake
content ships (principle 7). Distinctive design never justifies invented data.

## 11. Model and API defaults

If this project builds LLM features, default to the current Claude models rather
than whatever appeared in training data. Model identifiers change; check the
[models overview](https://platform.claude.com/docs/en/about-claude/models/overview)
rather than trusting a string in an older file.

Two mechanics worth knowing because they change how prompts are written:

- **Adaptive thinking** replaced manual `budget_tokens`. Depth is controlled by
  the `effort` setting; setting `budget_tokens` on current models is an error.
- **Prefilled assistant turns** are no longer supported. Use structured outputs,
  explicit format instructions, or tool calls instead.

---

## Keeping this file honest

Reviewed on the same 3–6 month cadence as the enforcement layer (see
`enforcement-layer.md`). A block written to compensate for a model
limitation that no longer exists is not neutral. It costs context, it can cause
over-triggering, and it teaches the reader to skim. Deleting one is maintenance.
