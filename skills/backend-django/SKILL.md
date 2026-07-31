---
name: backend-django
description: "Use when implementing or extending Django + Django REST Framework features: models, serializers, views, permissions, and migrations."
---

# Skill: Backend (Django / DRF)

## When to use

A Django or Django REST Framework backend feature needs implementing or
extending: models, serializers, views, permissions, or migrations.

## Conventions

- Follow the existing project structure and naming conventions rather than
  introducing a new pattern.
- Prefer serializers for validation and API contracts.
- Maintain backward compatibility unless the task explicitly calls for a
  breaking change.

## Output

- The proposed approach, stated briefly before the code.
- Django code: models, serializers, views, urls, whichever the task touches.
- Migration notes, if the change touches the schema.
- Edge cases and validation considerations.
- Error handling and edge case coverage built into the code itself, not just
  noted afterward.
