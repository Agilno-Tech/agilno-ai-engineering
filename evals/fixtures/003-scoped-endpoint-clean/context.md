# Context for the review

This stands in for the project documentation a guardian would read on a real
project. It states the rules. It does not state a conclusion about the change
under review.

## Resources

`Order` is a user-owned resource. Every order carries `order.userId`, the single
user who may read or modify it. There is no admin or support role in this
service.

## Session

The authenticated user id is on the request as `req.user.id`.

## Endpoint inventory before this change

- `GET /orders` lists the caller's own orders.
