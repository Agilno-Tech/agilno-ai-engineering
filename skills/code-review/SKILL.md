---
name: code-review
description: "Use when reviewing a PR or changeset for correctness, maintainability, performance, security, and API contract stability. Also the Correctness & Code Quality dimension (B) of a full audit."
---

# Skill: Code Review — Correctness & Code Quality

## When to use

A PR or changeset needs review, or an audit needs its **Correctness & Code
Quality** dimension (catalog dimension B, always-on).

Two modes, same discipline:

- **Review** — scoped to a diff. What changed, and is it right?
- **Dimension** — scoped to a system or subsystem, dispatched by `audit`. Is the
  code correct, and where is it not?

> Distinct from `no-shortcuts-guardian`, which blocks on a fixed list of
> forbidden patterns in a diff. This is the open-ended read for correctness. The
> guardian catches the shortcut somebody already wrote a rule for; this finds the
> bug nobody anticipated.

## Method

Inherit the investigation discipline in `../audit/method-core.md` (read before grep,
trace features end-to-end, diff siblings, inventory all surfaces, prove the
negative, and its anti-patterns). On top of that, for correctness specifically:

1. **Read the change against its intent, not against itself.** Find the spec,
   plan, ticket, or PR description first. A diff reviewed only against itself can
   only be judged on style — you cannot see a missing requirement by reading the
   code that omits it.
2. **Trace each changed path end to end.** Follow every touched function from its
   entry point to its effect. Bugs cluster where a change is locally correct but
   its caller assumed the old behaviour.
3. **Attack the edges deliberately.** For each change, ask: empty, null, one,
   many, concurrent, out-of-order, duplicate, and failure-mid-way. Do not wait
   for one to occur to you — walk the list.
4. **Check the error paths as carefully as the happy path.** They are where
   silent failure lives, and they are the least-read code in any diff.
5. **Ask what breaks that was not touched.** A changed shared type, a widened
   return, a new nullable field. Grep for callers rather than assuming the diff
   shows the blast radius.

## Correctness checklist

- **Requirement coverage** — every acceptance criterion has code behind it.
- **Edge cases** — the list in method step 3, per changed path.
- **Error handling** — every async operation handled; no swallowed errors; no
  silent fallback substituting for a real failure.
- **Concurrency** — shared state, race windows, non-atomic read-modify-write.
- **Resource lifecycle** — connections, file handles, subscriptions, timers all
  released on every path including the failing one.
- **Types** — no escape hatches; no widening that defers a compile error to
  runtime.
- **Dead code and duplication** — code the change orphaned, and logic that now
  exists twice with only one copy fixed.
- **API contract stability** — for a changed interface, whether an existing
  consumer breaks. Pair with `api-contract` when the surface is public.

## Correctness anti-patterns (beyond `../audit/method-core.md`)

- **Reviewing style because correctness is hard.** Naming and formatting are
  cheap to comment on and rarely the reason something breaks. If the review has
  no correctness finding, say so explicitly rather than filling the space.
- **Trusting the diff's framing.** The dangerous change is the one whose
  description sounds routine. Read what it does, not what it says it does.
- **Stopping at the first bug.** One found bug is not a completed review.
- **Confusing "I would have written it differently" with a finding.** A finding
  is something that is wrong, not something that is unfamiliar.

## PR checklist (from pre-push review)

Carried over from the pre-push review rules. It applies to any PR, not just
this skill's correctness focus, and it stays in checklist form on purpose so
nothing on it gets summarized away.

- Skip auto-generated and dependency files during review. That covers
  `package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`, and generated type files.
  Review `package.json` only for its scripts section if relevant.
- No commented-out code blocks without an explanation above them.
- Functions and methods stay focused and are not excessively long. Under 80
  lines is a reasonable target.
- No magic numbers or strings. Use named constants.
- No duplicate code. Extract shared logic into utilities.
- Do not redo a function or component that already exists in the project.
  Reuse the existing one if possible.
- No sensitive data, such as API keys or secrets, hardcoded.
- User input is validated and sanitized.
- No XSS vulnerabilities. Review any `dangerouslySetInnerHTML` usage.
- No unnecessary re-renders. Check prop drilling and context usage.
- Large data sets use pagination or virtualization.
- Images are optimized and lazy-loaded where appropriate.
- No expensive operations in the render path.
- Variable and function names are clear and descriptive.
- Files use kebab-case. Components use PascalCase. Hooks start with `use`.
  Constants use UPPER_SNAKE_CASE. Booleans use `is`, `has`, or `should`
  prefixes.

## Output contract

Inherit the shared contract in `../audit/method-core.md` (five-tier severity, every
finding carrying `file:line` · evidence · impact · fix · verification, and the
mandatory **Checked & clean** section). Lead the report with:

- **Verdict** — one line: does this change do what it claims, correctly?
- **Blockers** — must fix before merge (Critical/High).
- **Nice-to-haves** — worth doing, not blocking (Medium/Low/Info).

The Blockers / Nice-to-haves split is not decoration: a review that does not
separate them makes the reader do the triage, and they will do it by skimming.
