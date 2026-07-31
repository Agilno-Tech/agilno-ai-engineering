# Architecture

System architecture notes and diagrams. The master specs point here rather than
carrying diagrams inline, because a diagram in a spec goes stale in a way nobody
notices and a spec that contradicts its own picture is worse than one with no
picture.

## What belongs here

- The component diagram, and how the components talk to each other.
- Deployment shape, per environment.
- Sequence diagrams for the flows that are hard to hold in your head, typically
  auth, payment, and anything crossing a system boundary.
- Data flow for anything carrying personal data, which the security spec's data
  classification section then references.

## Naming

`short-title.md` for a note, and put the source of a diagram next to its export
so the next person can edit it rather than redraw it.

Keep the file that explains a diagram beside it. A picture with no prose is a
picture two people will read differently.
