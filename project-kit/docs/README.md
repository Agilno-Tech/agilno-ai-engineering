# Documentation

The canonical layout of `docs/`. `CLAUDE.md` points here rather than
duplicating the tree.

## Structure

```
docs/
├── architecture/    system architecture notes and diagrams, what the master specs point at
├── decisions/       decision log and ADRs, every technical decision with its reasoning
├── roles/           role definitions, nine of them, delete the ones nobody is doing
├── runbooks/        operational runbooks (deploy, restore, job failure)
├── specs/           functional, technical and security specs, plus open questions
│   ├── design/      UX copy and accessibility, what ux-language-guardian reads
│   ├── security/    the five security sub-specs the master spec links to
│   └── technical/   the seven per-area conventions the master spec links to
├── human-and-ai-boundary.md   what the AI never does without a human, and prompt hygiene
└── README.md        this file
```

## Master specs, start here

- [Functional specification](specs/functional-specification.md), what the user
  sees and can do.
- [Technical specification](specs/technical-specification.md), architecture and
  tech stack, linking to the per-area conventions.
- [Security specification](specs/security-specification.md), the security
  baseline, linking to the security sub-specs.

Each one ships with `> Fill this in:` blocks. Those blocks are what the
guardians check an implementation against, so one left unwritten is a check
that cannot run.

## Rules

- Every spec must be approved by the user before implementation starts.
- Every technical decision goes into `decisions/` with the date, the options
  considered, and the reasoning. `doc-consistency-guardian` reads this.
- Open questions that block work live in `specs/open-questions-*.md` and must
  be resolved before building the affected area.
- This tree holds internal documentation only. Client-facing deliverables, if
  there are any, live outside the repository.
