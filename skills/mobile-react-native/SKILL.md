---
name: mobile-react-native
description: "Use when building React Native screens, navigation flows, state management, API integration, or UI components."
---

# Skill: Mobile (React Native)

## When to use

A React Native screen, navigation flow, state-management pattern, API
integration, or UI component needs building.

## What this needs

Before writing anything, establish these from the codebase rather than
asking the developer to enumerate them: the RN setup (Expo vs bare,
navigation library), the state management approach in use (React Query,
Redux, Zustand, etc.), the internal design system/components, and the API
base URLs and auth flow at a high level. Ask the developer only for
whatever genuinely isn't answered by reading the code.

## Conventions

- React Native with TypeScript.
- Follow existing component structure and naming.
- Keep UI consistent with the existing design system.
- Handle loading, error, and empty states.
- Use accessible components and platform-safe patterns.

## Constraints

Note any offline/low-bandwidth requirements, performance targets, or
device-support constraints the task carries before proposing an approach.

## Output

- Screen/component code.
- Navigation + deep link notes (if relevant).
- API hooks/services and types.
- Testing notes (unit/e2e where applicable).
