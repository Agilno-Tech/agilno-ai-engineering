---
name: frontend-nextjs
description: "Use when implementing Next.js pages, components, API integrations, or performance-sensitive UI behavior."
---

# Skill: Frontend (Next.js)

## When to use

A Next.js frontend page, component, API integration, or
performance-sensitive UI behavior needs implementing.

## Conventions

- Next.js + React + TypeScript.
- Follow the existing design system and component patterns.
- Handle loading, error, and empty states properly.
- Ensure API contract alignment with the backend.

## Output

- Component or page implementation.
- Types/interfaces.
- Data fetching logic.
- Integration notes.

## Review checklist (React and TypeScript)

Carried over from the pre-push review rules, since a Next.js change is where
these get checked before it merges.

- Components have proper TypeScript types and interfaces for props.
- `useEffect` has a correct and complete dependency array.
- `useEffect` has a comment explaining it where the reason is not obvious.
- No missing `key` props in lists or maps.
- Event handlers are properly typed.
- Custom hooks follow the `use` prefix convention.
- No state updates on unmounted components. Clean up in `useEffect`.
- `useMemo` and `useCallback` are used where an operation is genuinely
  expensive, not by default.
- No `any` types. Use proper typing or `unknown`.
- Interfaces and types are properly defined for data structures.
- Enums or union types are used for fixed sets of values.
