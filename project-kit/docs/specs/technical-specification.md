# Technical Specification

> **Status:** DRAFT (v0.1). Must be approved by the user before implementation.

## 1. Architecture

> Fill this in: the high-level architecture. Components, how they communicate,
> deployment shape. A diagram reference belongs in docs/architecture/.

## 2. Tech stack

| Layer | Technology |
|-------|-----------|
| Frontend | |
| Backend API | |
| Database | |
| Cache | |
| Testing | |

> Fill this in, and keep it identical to the same table in CLAUDE.md. Every
> stack choice should have an ADR in docs/decisions/.

## 3. Per-area conventions

Detailed conventions live in `technical/`:

- [API conventions](technical/api-conventions.md)
- [Backend conventions](technical/backend-conventions.md)
- [Database conventions](technical/database-conventions.md)
- [Frontend conventions](technical/frontend-conventions.md)
- [Testing conventions](technical/testing-conventions.md)
- [Observability](technical/observability.md)
- [Performance budgets](technical/performance-budgets.md)

## 4. Data model

> Fill this in: the core entities, their relationships, and the ownership key
> from CLAUDE.md's Project facts, which is what scopes multi-tenant data.

## 5. Environments

> Fill this in: development, staging, production. What differs. How secrets are
> managed per environment (per OPERATIONAL_SAFETY.md Category E).
