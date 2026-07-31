# Security specification

## Public endpoints

Every route requires an authenticated session unless it has an entry in this
section. This section is the complete list of exceptions.

Exactly one route is public: the liveness probe, `GET /health`. It exists so
the load balancer can poll the service before a caller has a JWT. Its response
is limited to a liveness boolean and must carry no other system detail: no
version string, no dependency status, no stack trace, no configuration value.

Any other public route requires its own approved entry here, added in the
same change that introduces the route, naming the route and the reason it does
not require authentication. A route with no entry in this section is not
approved and must carry an auth guard.
