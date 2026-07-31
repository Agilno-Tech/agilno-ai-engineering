# Functional Specification

> **Status:** DRAFT (v0.1). Must be approved by the user before implementation.
> Replace every `> Fill this in:` block with real content.

## 1. Overview

> Fill this in: 2-3 paragraphs. What the system is, who uses it, the core value,
> and the one hard constraint that shapes everything. This is the long version of
> the one-paragraph entry in CLAUDE.md's Project facts.

## 2. End-user persona

> Fill this in: who the end user is, expanding the one-line entry in CLAUDE.md's
> Project facts. Their context, their technical level, and what "easy" means for
> them. This drives every UX decision
> (CLAUDE.md "User Experience Is the Success Criterion").

## 3. Design sub-specs

Detailed conventions live in `design/`:

- [UX copy](design/ux-copy.md), tone, terminology, and the wording of errors and
  empty states. `ux-language-guardian` reads this on every frontend diff.
- [Accessibility](design/accessibility.md), the level this product commits to and
  the rules that follow from it.

## 4. Roles and permissions

> Fill this in: the actor types, what each can see and do. Tie the ownership model
> from CLAUDE.md's Project facts to concrete capabilities. This is the source of
> truth the security-guardian uses for authorization checks.

## 5. Features

> Fill this in: one numbered subsection per feature. For each: purpose, inputs,
> outputs, business rules, and the empty/loading/error states the UI must show.

### 5.1 <Feature name>

## 6. Flows

> Fill this in: the key user journeys step by step (e.g., onboarding, the primary
> task, error recovery). A flow diagram reference belongs in docs/architecture/.

## 7. States and edge cases

> Fill this in: empty states, loading states, error states, and graceful
> degradation for each major screen and dependency.

## 8. Out of scope

> Fill this in: what this project explicitly does NOT do. Prevents scope creep.
