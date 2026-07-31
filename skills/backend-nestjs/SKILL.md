---
name: backend-nestjs
description: "Use when implementing or extending NestJS services (REST or GraphQL): controllers/resolvers, DTO validation, modules, and integration patterns."
---

# Skill: Backend (NestJS)

## When to use

A NestJS service needs implementing or extending, REST or GraphQL:
controllers/resolvers, DTO validation, modules, or integration patterns.

## What this needs

Before writing anything, establish these from the codebase rather than
asking the developer to enumerate them: the transport (REST or GraphQL),
the auth strategy already in use (JWT, sessions, etc.), the DB access
layer (Prisma, TypeORM, knex, or equivalent) and its conventions, the
project's error handling conventions, and the existing module structure.
Ask the developer only for whatever genuinely isn't answered by reading
the code.

## Conventions

- The codebase uses NestJS with TypeScript.
- Follow existing module boundaries and naming conventions.
- Prefer DTO validation (class-validator, zod, or whatever standard the
  project already uses).
- Keep APIs backward compatible unless explicitly instructed otherwise.
- Include structured error responses.

## Constraints

State any performance, security, or no-breaking-change constraints the
task carries, drawn from the ticket or the developer, before proposing an
approach.

## Output

- The proposed approach, stated briefly.
- Code: modules, controllers, services, DTOs.
- Edge cases and error handling.
- Notes on config/env and migrations, if relevant.
