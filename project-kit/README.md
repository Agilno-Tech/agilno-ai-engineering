# Project kit

A reusable operating system for a new development project. Governance
(`CLAUDE.md`, `OPERATIONAL_SAFETY.md`, `SECURITY.md`), a docs skeleton
(conventions, spec templates, decision records, runbooks, role definitions),
and nothing else. It carries no application code and is not tied to any single
project.

There is no generator and no init command. You copy the files, fill in one
table, and delete what your project does not need. That is the whole process,
and it is deliberately something you can read in one sitting rather than a
mechanism you have to trust.

## Where these files go in your project

Copy them to your repository root, and note the first line, because it is the
one that goes wrong quietly.

| From here | To your project root as | Why |
|---|---|---|
| `AGENT-CONTRACT.md` | **`CLAUDE.md`** | This is the behavioural contract. It is named differently here only because the repository you are reading has its own `CLAUDE.md` for the plugin itself. Claude Code loads `CLAUDE.md` automatically and will never read a file called `AGENT-CONTRACT.md`. |
| `OPERATIONAL_SAFETY.md` | `OPERATIONAL_SAFETY.md` | The contract and the safety gate both reference it by this name. |
| `SECURITY.md` | `SECURITY.md` | Same. |
| `docs/` | `docs/` | Conventions, spec templates, decision records, runbooks and role definitions. |
| `.claude/pre-push-rules.md` | `.claude/pre-push-rules.md` | The static-review policy `pre-push` reads. Ships as a starting set, meant to be edited. |

The skills and guardians in this plugin reference `CLAUDE.md` and
`OPERATIONAL_SAFETY.md` by those names, in your project, not in this
repository. That is why the names on the right matter and the names on the left
do not.

## Then fill in four things

1. **The Project facts table at the top of `CLAUDE.md`.** Seven rows. Two of
   the review gates read it: `ux-language-guardian` needs the end user and the
   UI language, `security-guardian` needs the ownership model and the ownership
   key. Everything else in the kit refers back to this table instead of
   repeating it, so it is the one place a project fact is written down.
2. **The tech stack table in `CLAUDE.md`,** and the identical one in
   `docs/specs/technical-specification.md`. Keep the two in step.
3. **The two values in `SECURITY.md` marked `TO BE FILLED IN`,** the disclosure
   address and the in-scope domain. A disclosure policy with no address is
   worse than no policy at all.
4. **The `> Fill this in:` blocks** in the three master specs under
   `docs/specs/`. These are the specs the guardians check an implementation
   against, so a block left unwritten is a check that cannot run.

## Then delete what does not apply

- **`docs/specs/technical/language-profile-python.md`** unless the project is
  written in Python. It replaces the TypeScript escape-hatch and coverage rules
  in `CLAUDE.md` with the Python equivalents.
- **`docs/specs/technical/frontend-conventions.md`** if the project has no
  user-facing frontend.
- **Role definitions in `docs/roles/` that the project has no one doing.** Nine
  ship. `orchestrator`, `backend-developer`, `quality-reviewer`,
  `devops-engineer` and `technical-writer` apply to essentially every project.
  `frontend-developer` and `designer` apply when there is a frontend.
  `business-analyst` and `marketing` are the two most often not needed.

Guardians, hooks and skills are not on either list. They arrive with the
installed plugin, they are not copied into your project, and they are not
yours to delete.

## Turning on the build-health gate

The plugin ships three gates. Two are live the moment the plugin is installed.
The third, build health, does nothing until the project tells it what to run,
because a fresh project has no stack and a gate that blocks by default teaches
people to switch gates off.

Write `.claude/hooks/build-health.conf` when the project can actually build.
One shell command per line, blank lines and `#` comments ignored, each run from
the repository root, a non-zero exit blocks the commit:

```
npm run typecheck
npm run lint
```

Whole-project commands only, never a filtered subset, because filtering is the
exact failure this gate exists to catch. No test suites either, they are too
slow for a per-commit hook and belong to the review ceremony and to CI.

See `docs/enforcement-layer.md` in this repository for what each gate does and,
more usefully, what none of them covers.
