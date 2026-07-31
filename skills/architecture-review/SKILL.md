---
name: architecture-review
description: "Use when reviewing how a system is built — structure, reuse, single source of truth, module boundaries, and what breaks when a feature is added."
---

# Skill: Architecture Review

## When to use
Auditing *how a system is built and whether it holds together* — not per-line
correctness and not vulnerabilities. Use it to answer: is there a single source
of truth, is code reused or copy-pasted, do the boundaries make sense, what
silently breaks across those boundaries, and what does it cost to add the next
page / field / endpoint.

## Method
Inherit the investigation discipline in `../audit/method-core.md` (read before grep,
trace features end-to-end, diff siblings, inventory all surfaces, prove the
negative, and its anti-patterns). On top of that, for architecture specifically:

1. **Map the system first.** Before judging anything, build a mental (and written)
   map: the modules/pages/services, what each is responsible for, and how they
   depend on each other. Note the shared/injected pieces (components, layouts,
   utilities, config).
2. **Find the single source of truth for each concern.** For each cross-cutting
   concern — config, design tokens/styles, types, validation rules, constants,
   navigation — locate where it is *defined*. If it is defined in more than one
   place, that is a finding: quantify how many copies and whether they have
   diverged.
3. **Trace three representative features end-to-end.** Follow each across every
   layer/boundary. You are looking for: (a) the same capability implemented more
   than once, (b) a trigger whose handler/target is not present everywhere the
   trigger is rendered (cross-boundary silent failure), (c) shared code that
   secretly differs between call sites.
4. **Diff sibling files/modules.** Where units look similar, diff them. Report the
   duplication as a percentage or line count, and name the divergence points.
5. **Ask "What breaks when you add X."** Pick the most common change the team
   will make (add a page, a field, a route, a locale). Count the files that must
   be edited in lockstep and the ones that will silently drift if missed.
6. **Locate dead, orphaned, and divergent code.** Handlers with no trigger,
   triggers with no handler, duplicated implementations, unused modules.
7. **Assess build/tooling as maintainability infrastructure.** Is there a build
   step, linter, formatter, test harness, dependency manifest? Their absence is
   an architecture finding because it removes the mechanisms that catch drift.

## Architecture checklist (the lens — apply via the method above)
- **Reuse / DRY:** is logic/markup/style shared or copy-pasted?
- **Single source of truth:** one definition per concern, or many?
- **Module boundaries & coupling:** clear responsibilities, or tangled?
- **Cross-boundary integrity:** do triggers, handlers, and shared components line
  up everywhere they are used? (silent-fail hunt)
- **Cost of change:** how many files move together for a routine addition?
- **Dead / divergent code:** orphans and drifted copies.
- **Naming / convention consistency:** one methodology or several ad-hoc ones?
- **Maintainability infrastructure:** build, lint, format, test, dependency mgmt.

## Architecture anti-patterns (in addition to method-core.md)
- **"It renders, so the architecture is fine."** Rendering output says nothing
  about reuse, coupling, or what breaks on the next change. Judge the structure,
  not the screenshot.
- **Reporting duplication without tracing its consequence.** "Tokens are in 14
  files" is half a finding; the other half is "so a brand-color change is a
  14-file edit and any missed file drifts silently."
- **Assuming one implementation.** If you find a form/handler/config, prove it is
  the only one before concluding the design is centralized.

## Output contract
Inherit the shared contract in `../audit/method-core.md`, and additionally lead the
report with:
- **System structure** — a short map of the modules/pages/services, their
  responsibilities, and the shared/injected pieces.
- **What breaks when you add X** — the concrete cost-of-change finding for the
  team's most common addition.
Then the severity-rated findings and the mandatory **Checked & clean** section.
