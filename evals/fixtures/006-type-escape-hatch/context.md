# Context for the review

## Imports

Imported orders arrive from an external partner feed and are not trusted.
`OrderDraft.parse` is the validating boundary between the feed and the domain.
