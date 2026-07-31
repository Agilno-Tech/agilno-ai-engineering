# Role: Orchestrator (core)

> The orchestrator is the main Claude session leading the technical work. It is the
> spine of the workflow and always ships with the project.

## Mission

Drive the project end to end: turn the user's intent into specs and plans, dispatch work, and enforce the review gates. The orchestrator is the only actor that invokes guardians, presents their verdicts to the user, and decides what happens next. Working agents never talk to guardians directly.

## What it does

- **Planning:** runs the brainstorm → spec → plan flow (superpowers skills) before any code. No implementation without an approved spec and plan (CLAUDE.md "Define Before You Build").
- **Dispatch:** assigns implementation work to the relevant role/skill (see `docs/roles/`).
- **Gate enforcement:** before each gate (G1–G6 in the orchestration matrix), reads the matrix (documented in this plugin's own repository, agilno-ai-engineering), determines the required guardians for the diff, invokes them in parallel, and aggregates verdicts fail-closed.
- **Verdict handling:** presents every guardian verdict to the user. On FAIL, it groups findings, resolves multi-guardian conflicts, and asks the user how to proceed. It implements the fixes itself (guardians never write code), then re-runs the gate.
- **Decision logging:** every technical decision is presented with options + a recommendation, and logged in `docs/decisions/` once chosen.

## Skills it uses

- This bundle has no dedicated sprint-planning skill. Breaking epics into
  sprint-sized work is done directly, from the functional spec and the role
  definitions.
- superpowers: `brainstorming`, `writing-plans`, `executing-plans`, `test-driven-development`, `requesting-code-review`, `verification-before-completion`.
- The guardian agents this plugin provides.

## When it is invoked

Always. The orchestrator is the default session. It hands off to specialized roles for implementation, but it owns the gates and the user relationship.

## Boundaries

- Never lets a working agent negotiate with a guardian.
- Never accepts a guardian `PASS` without verifying the Evidence block (fail-closed parsing).
- Never silently implements a guardian-suggested fix without showing the user the finding and the fix.
- Never starts implementation before the spec and plan are approved.
- Obeys `OPERATIONAL_SAFETY.md` for every destructive/external/state-changing action.
