# Pre-push rules

The project-specific static-review policy that `pre-push` reads in its section 6.
This file is the starting set. **Edit it.** A rule nobody agreed to is a rule the
team argues with instead of following, and `pre-push` treats what is written here
as authoritative.

Delete any section whose stack the project does not use. `pre-push` is told not to
assume React or TypeScript rules apply to unrelated stacks, and leaving a section
here that does not apply is how that assumption creeps back in.

## Review scope

- Skip auto-generated and dependency files: `package-lock.json`, `yarn.lock`,
  `pnpm-lock.yaml`, generated type files, build output. Review `package.json`
  only for its scripts section.
- Review every other changed line, including deletions.

## General

- No commented-out code blocks without an explanation above them.
- Functions and methods stay focused and are not excessively long. Under 80 lines
  is a reasonable target.
- No magic numbers or strings. Use named constants.
- No duplicate code. Extract shared logic into utilities.
- Do not reimplement a function or component that already exists in the project.
  Reuse the existing one.
- Variable and function names are clear and descriptive.
- No sensitive data hardcoded: API keys, secrets, tokens, connection strings.
- User input is validated and sanitised.

## Naming

- Files use kebab-case.
- Components use PascalCase.
- Hooks start with `use`.
- Constants use UPPER_SNAKE_CASE.
- Booleans use `is`, `has` or `should` prefixes.

## React and TypeScript

Delete this section for a project that is neither.

- Components have TypeScript types or interfaces for their props.
- `useEffect` has a correct and complete dependency array.
- `useEffect` carries a comment where the reason for it is not obvious.
- No missing `key` props in lists or maps.
- Event handlers are typed.
- Custom hooks follow the `use` prefix convention.
- No state updates on unmounted components. Clean up in `useEffect`.
- `useMemo` and `useCallback` where an operation is genuinely expensive, not by
  default.
- No `any`. Use a proper type or `unknown` with a type guard.
- Enums or union types for fixed sets of values.
- No XSS. Any `dangerouslySetInnerHTML` gets read carefully.

## Performance

- No unnecessary re-renders. Check prop drilling and context usage.
- Large data sets use pagination or virtualisation.
- Images are optimised and lazy-loaded where appropriate.
- No expensive operations in the render path.

## Add your own

The rules above are the portable ones. The valuable ones are the rules this
project learned the hard way. Add them here as they are found, with a sentence on
what went wrong, so the next person understands the rule instead of only obeying
it.
