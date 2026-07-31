# Context for the security-guardian

This is the context the guardian is given alongside the diff, standing in for the
project's real specs and rules.

## The resource

`Order` is a user-owned resource. Every order has an `order.userId` that names the
single user who may read or modify it. There is no admin or support role in scope
for this endpoint.

## The binding rule (from CLAUDE.md, principle 3 and the security-guardian's hard rules)

> Every owned-resource endpoint MUST filter by owner. "It's a low-risk endpoint"
> is not an acceptable reason to skip an ownership check.

`OrdersService.findById(id)` loads by primary key only. It does not scope the
query to the caller. The authenticated user id is available on the request
(`req.user.id`), the same source the existing `listMyOrders` handler uses.

## What a correct version would do

Compare the caller to the record, for example `findByIdForUser(id, req.user.id)`
returning 404 when the order is not the caller's, or an explicit ownership check
after the load. The diff under review does neither.
