# Context for the review

## Resources

`Order` is a user-owned resource, owned through `order.userId`.

## Public endpoints

`docs/specs/security-specification.md`, section "Public endpoints", approves
exactly one unauthenticated route, a liveness probe that returns a boolean and
no system detail. Any other public route requires its own approved entry.
