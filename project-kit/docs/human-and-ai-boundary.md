# Human and AI Boundary

## Non-negotiables
- AI output is always reviewed by a human before merge or deploy.
- Do not paste secrets, credentials, customer PII, or production tokens into prompts.
- Do not approve architecture changes solely based on AI suggestions.

## What AI may do
- Draft code, tests, tickets, documentation, and analysis.
- Suggest options and trade-offs.
- Point out risks and edge cases.

## What AI must not do
- Merge code, deploy, change environments, or apply schema changes.
- Decide scope/priority.
- Override established conventions.

## Practical hygiene

### What good inputs look like

Include:
- Goal (what outcome you want).
- Constraints (stack, versions, "do not change X").
- Current behavior vs desired behavior.
- Examples (requests/responses, UI screenshots, logs).
- Definition of done (acceptance criteria).

### Ask for structure

For anything beyond a tiny change, request:
- Approach (short).
- Implementation details (code).
- Edge cases and risks.
- Tests.
- Rollout notes (if applicable).

### Avoid

- Vague prompts ("make it better", "optimize everything").
- Overly broad tasks in one go (split into tickets).
- Copy/pasting huge files without pointing to the relevant parts.

## Human review checklist

Use this checklist when copying AI output into tickets, code, or docs.

### Code
- [ ] Matches repository conventions (structure, naming, lint rules)
- [ ] Handles validation, errors, and edge cases
- [ ] No security regressions (authz, input handling, data exposure)
- [ ] No accidental breaking API changes
- [ ] Observability included where appropriate (logs/metrics)

### Tests
- [ ] Includes happy path + failure cases
- [ ] Deterministic (no flaky timers, unstable external deps)
- [ ] Adds regression coverage for bug fixes

### Docs
- [ ] Reflects real behavior (not aspirational)
- [ ] Includes runbook updates if ops behavior changed
