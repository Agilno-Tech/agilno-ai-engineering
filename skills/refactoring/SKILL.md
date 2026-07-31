---
name: refactoring
description: "Use when planning or executing code cleanup, architectural improvement, or tech-debt reduction without changing external behavior."
---

# Skill: Refactoring & Tech Debt

## When to use

Code cleanup, an architectural improvement, or tech-debt reduction needs
planning and executing without changing external behavior.

> Distinct from `scope-creep-guardian`, which blocks a commit that bundles
> incidental cleanup into an unrelated change. This is the invoked skill
> for when the cleanup is the sanctioned task itself, not a side effect of
> one.

## Method

Work from the code, module, or problem area that's already in the
conversation. Establish the reason for the refactor (readability,
performance, maintainability, duplication, outdated patterns), the risk
tolerance (must not break anything, vs minor behavior changes are
acceptable), and the existing test coverage (well-tested, partially
tested, or none), from the codebase and the developer rather than a fixed
form.

## Output

- **Problem statement**: what's wrong and why it matters now.
- **Proposed approach**: specific refactoring strategy (extract, inline,
  rename, restructure, etc.).
- **Step-by-step plan**: ordered changes that can be reviewed
  incrementally.
- **Code changes**: refactored code with a before/after comparison where
  helpful.
- **Risk assessment**: what could break and how to verify it didn't.
- **Test strategy**: new or updated tests to lock in correct behavior.
- **Migration notes**: if other code depends on the changed module.
