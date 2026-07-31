---
name: documentation
description: "Use when writing a runbook, architecture note, onboarding doc, release note, or decision record, and when auditing whether a new developer could become productive. Also the Documentation & Onboarding dimension (K) of a full audit."
---

# Skill: Documentation — Documentation & Onboarding

## When to use

Work is needed on this area, or an audit needs its **Documentation & Onboarding** dimension (catalog dimension K).

Two modes, same discipline:

- **Build** — a runbook, ADR, or onboarding doc needs writing.
- **Dimension** — the documentation corpus needs judging, dispatched by `audit`. Could a competent stranger become productive here?

> Distinct from `doc-consistency-guardian`, which is a blocking gate hunting
> contradictions, stale citations and numerical drift across the existing corpus.
> This dimension judges whether the documentation is any good: whether a new
> developer could actually become productive from it.

## Method

Inherit the investigation discipline in `../audit/method-core.md` (read before grep,
trace features end-to-end, diff siblings, inventory all surfaces, prove the
negative, and its anti-patterns). On top of that, for this dimension:

1. **Read as the newcomer, not as the author.** Follow the README from a cold
   start and note the first point where it assumes something it never stated.
   That point is the finding.
2. **Run the setup instructions literally.** Do not fill gaps from what you
   already know about the repo. A step that only works if you already understand
   the system is a broken step.
3. **Check documentation against the code it describes.** Sample the claims and
   verify each. Confidently wrong documentation is more expensive than none,
   because it is trusted.
4. **Look for the decisions, not just the descriptions.** Anyone can read what
   the code does. What is missing is why it was built this way and what was
   rejected — the part that stops the next developer re-litigating it.
5. **Find the knowledge that exists only in someone's head.** Operational
   folklore, deploy quirks, the service that must start first. If it is not
   written, the bus factor is one.

## Checklist

- **Cold start** — a new developer can go from clone to running locally using
  only what is written.
- **Accuracy** — sampled claims match the code. Stale docs are findings, not
  cosmetics.
- **Decision record** — significant choices captured with their reasoning
  (`docs/decisions/`), not just their outcome.
- **Runbooks** — the recurring operational procedures are written down and
  someone other than the author could follow them.
- **Architecture** — the shape of the system is described somewhere above file
  level.
- **Ownership** — it is clear who to ask, and what to do when they are away.
- **Discoverability** — a reader can find the right document without knowing it
  exists first.

## Anti-patterns (beyond `../audit/method-core.md`)

- **Confusing volume with coverage.** A large corpus with no cold-start path
  fails this dimension.
- **Grading prose quality.** The question is whether someone can act on it, not
  whether it reads well.
- **Skipping the run.** Setup instructions are verified by following them, and
  by nothing else.
- **Accepting inline comments as documentation.** They explain a line to someone
  already in the file.

## Output contract

Inherit the shared contract in `../audit/method-core.md` (five-tier severity, every
finding carrying `file:line` · evidence · impact · fix · verification, and the
mandatory **Checked & clean** section). Lead the report with:

- **Onboarding verdict** — one line: could a competent stranger become productive
  here, and where would they stop?
- **First blocker** — the earliest point a newcomer gets stuck.
- **Knowledge with a bus factor of one** — what is written nowhere.
