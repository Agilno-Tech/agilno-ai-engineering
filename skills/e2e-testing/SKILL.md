---
name: e2e-testing
description: "Use when writing, reviewing, or maintaining Playwright end-to-end tests: UI flows, API flows, auth setup, page object models, and CI configuration. Stack-agnostic."
---

# Skill: E2E Testing (Playwright)

## When to use

Playwright end-to-end tests need writing, reviewing, or maintaining: UI
flows, API flows, auth setup, page object models, or CI configuration.
Stack-agnostic.

> Distinct from `test-coverage-guardian`, which blocks on missing test
> coverage against a fixed threshold. This is the skill that writes the
> E2E tests, not the gate that checks whether they exist.

## Related skills

- `testing-quality`, for what to test and how to judge an existing suite
- `qa-bug-analysis`, for understanding what to test from a bug report
- `api-contract`, when testing API flows directly
- `code-review`, for reviewing existing test coverage

## Method

Write tests that reflect real user journeys, not implementation details.

- Use page object models for any page interacted with more than once.
- Prefer `data-testid` attributes over CSS selectors or text matches.
- Avoid arbitrary `waitForTimeout`, use `waitFor`, `expect`, or network
  idle instead.
- Group related tests in `test.describe` blocks.
- Use fixtures for shared setup (auth, test data, API clients).
- Tests must be independently runnable and not share state.

Before writing any tests:

1. Check if Playwright is already installed (`package.json`,
   `playwright.config.ts`).
2. If not installed, set it up first:
   - Run `npm init playwright@latest` or `yarn create playwright` based on
     the project's package manager.
   - Configure `playwright.config.ts` with appropriate baseURL, timeouts,
     and reporters.
   - Add test scripts to `package.json` (`test:e2e`, `test:e2e:ui`,
     `test:e2e:ci`).
   - Add `.gitignore` entries for `test-results/`, `playwright-report/`,
     `.playwright/`.
   - Add a GitHub Actions / CI config for running tests headlessly if a CI
     config already exists in the project.
3. Confirm setup before writing tests.

## Output

- Setup changes (only if Playwright wasn't already installed)
- Test file(s) with full Playwright code
- Page object model(s) if needed
- Fixture setup if needed (auth, data seeding)
- `playwright.config.ts` changes if needed
- Notes on what's not covered and why
