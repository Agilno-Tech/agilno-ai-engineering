---
name: unit-testing
description: "Use when writing, reviewing, or maintaining unit and integration tests with Jest or Vitest. Works with any stack. Enforces behavior-driven testing, tests are written against requirements, never reverse-engineered from implementation."
---

# Skill: Unit & Integration Testing

## When to use

Unit or integration tests need writing, reviewing, or maintaining. Works
with any stack. Enforces behavior-driven testing, tests are written
against requirements, never reverse-engineered from implementation.

> Distinct from `test-coverage-guardian`, which blocks on missing test
> coverage against a fixed threshold. This is the skill that writes the
> unit and integration tests, not the gate that checks whether they exist.

## Related skills

- `testing-quality`, for what to test and how to judge an existing suite
- `debugging`, when diagnosing why tests fail
- `refactoring`, when code needs to be made testable first

## Guardrails

**Never generate tests by reading code alone.** Always establish intent
first:

1. **Ask for requirements before writing.** If no spec exists, ask the
   developer to describe the intended behavior in plain language. Use
   that as the source of truth, not the implementation.
2. **Code review before test writing.** Read the implementation and flag
   anything that looks incorrect before writing a single test. If the
   code appears buggy, stop and ask rather than encoding the bug as
   expected behavior.
3. **Tests must fail first.** Follow red-green-refactor. Write the test,
   confirm it fails, then implement. If a test passes on the first run
   against existing code, treat it as suspicious, review the assertion
   before proceeding.
4. **Test the contract, not the internals.** Assert on inputs, outputs,
   and side effects only. Never assert on internal variable names,
   private methods, or implementation details.
5. **State the why.** For each test, explicitly state which requirement
   or behavior it covers. Never write a test just because the code does
   something.
6. **Flag untestable code.** If the code is tightly coupled, lacks
   dependency injection, or mixes concerns, say so and suggest the
   refactor needed before writing tests. Brittle tests are worse than no
   tests.
7. **Warn on suspicious first-run passes.** If all tests pass immediately
   on existing code, flag this. Recommend running Stryker (mutation
   testing) to verify tests actually catch real bugs.
8. **Coverage is not quality.** Never optimize for line coverage. Focus on
   behavioral coverage: happy path, edge cases, failure modes, and
   boundary conditions.

## For existing completed projects

When adding tests after the fact:

- Ask the developer to describe what the feature is *supposed* to do, not
  what it currently does.
- Write tests against the described intent.
- Run the tests. If they all pass immediately, review each assertion for
  false confidence.
- Suggest mutation testing (Stryker) to validate test quality.
- If code is untestable as-is, recommend targeted refactoring first.

## Method

Use the project's configured test runner (Jest or Vitest). Follow existing
test file conventions and folder structure. Prefer `jest.fn()` and
`jest.spyOn()` over manual mocks where possible. Use `describe` / `it`
blocks with clear behavioral names ("it should...", "when X, it...").
Use `beforeEach` / `afterEach` for setup and teardown. Avoid snapshot
tests unless explicitly requested.

Before writing any tests:

1. Establish what the code is supposed to do, in plain language, as
   requirements, not by reading the implementation and inferring intent.
2. Review the implementation for correctness and flag any issues.
3. Confirm whether these are new tests (TDD) or tests being added to
   existing code, since that changes whether a first-run pass is expected
   or suspicious.

## Output

- Any code correctness issues spotted before testing.
- Test file(s) with complete, runnable test code.
- Mock/fixture setup if needed.
- Notes on what's not covered and why.
- Mutation testing recommendation if adding tests to existing code.

## Runner-specific API

The discipline above is runner-agnostic. Only the mocking and lifecycle
API differ.

| Concern | Jest | Vitest |
|---|---|---|
| Mock a function | `jest.fn()` | `vi.fn()` |
| Spy on a method | `jest.spyOn()` | `vi.spyOn()` |
| Reset between tests | `jest.resetAllMocks()` | `vi.resetAllMocks()` |
| Fake timers | `jest.useFakeTimers()` | `vi.useFakeTimers()` |
| Import the helpers | global by default | `import { vi, describe, it, expect } from 'vitest'` |

Both support `beforeEach` / `afterEach` for setup and teardown. Match
whichever runner the project already uses, check `package.json` before
writing a line of test code, since the wrong helper fails at import and
tells you nothing useful.
