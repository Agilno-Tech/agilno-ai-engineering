---
name: api-contract
description: "Use when designing or reviewing API endpoints and schemas, checking backward compatibility, writing OpenAPI/Swagger summaries, or auditing integration contracts. Also the API & Integration Contracts dimension (F) of a full audit."
---

# Skill: API & Contract — API & Integration Contracts

## When to use

Work is needed on this area, or an audit needs its **API & Integration Contracts** dimension (catalog dimension F).

Two modes, same discipline:

- **Build** — an endpoint or schema needs designing or reviewing.
- **Dimension** — the API surface and its integrations need judging, dispatched by `audit`.

## Method

Inherit the investigation discipline in `../audit/method-core.md` (read before grep,
trace features end-to-end, diff siblings, inventory all surfaces, prove the
negative, and its anti-patterns). On top of that, for this dimension:

1. **Inventory the whole surface before judging any part.** Every route, every
   message topic, every webhook, every external call out. One framework's route
   list is not an inventory when a second entry point exists.
2. **Read each contract from the consumer's side.** What must they know that is
   not in the schema? Undocumented enum values, implicit ordering, a field that
   is optional in the type and required in practice.
3. **Diff against the previous version, not against the intent.** Backward
   compatibility is a property of the change, and it breaks in the details:
   a narrowed type, a new required field, a renamed error code.
4. **Trace one failure through the integration.** What the caller sees when the
   dependency is down, slow, or returns something the schema does not describe.
5. **Check the error contract as carefully as the success one.** Error shapes are
   part of the API and are usually undesigned.

## Checklist

- **Versioning** — a stated strategy, actually followed.
- **Backward compatibility** — no narrowed types, no new required fields, no
  removed or renamed fields without a deprecation path.
- **Schema completeness** — request and response fully described, including
  errors and enum values.
- **Error contract** — structured, with proper status codes and stable machine
  codes. Error strings are for humans; codes are for callers.
- **Idempotency** — retryable operations are safe to retry, and say so.
- **Pagination and limits** — every collection endpoint bounded, with a documented
  maximum.
- **Auth per route** — every route's authentication and authorization is explicit.
- **Integration resilience** — timeouts, retry with backoff, and a dead letter
  path for anything asynchronous.

## Anti-patterns (beyond `../audit/method-core.md`)

- **Reviewing the spec instead of the implementation.** They diverge, and the
  implementation is what ships.
- **Treating an internal API as exempt.** An internal consumer breaks just as
  hard and is usually less visible.
- **Missing the second surface.** REST reviewed while a message topic or webhook
  goes unexamined is a partial inventory.
- **Judging naming while the error contract is undefined.**

## Output contract

Inherit the shared contract in `../audit/method-core.md` (five-tier severity, every
finding carrying `file:line` · evidence · impact · fix · verification, and the
mandatory **Checked & clean** section). Lead the report with:

- **Contract verdict** — one line: can a consumer integrate against this without
  reading the source?
- **Breaking changes** — anything a current consumer would not survive.
- **Undocumented surface** — what callers must know that is written nowhere.
