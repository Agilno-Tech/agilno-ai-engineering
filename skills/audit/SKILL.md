---
name: audit
description: "Use when running a full code audit — selects dimensions by scope and depth, confirms intake, dispatches one reviewer per dimension, and synthesises a single report."
---

# Skill: Audit (orchestrator)

## When to use
The entry point for any audit request ("audit this", "review the whole app",
"test the login flow"). It selects dimensions from `../audit/dimension-catalog.md`, runs them, and
synthesizes one report. Project-specific output is written to the **audited
project's** repo, never into this plugin.

## Axes (not modes)
- **Scope:** whole app · subsystem · feature/flow (vertical slice traced across all layers).
- **Depth:** Light (one combined pass) · Full (per-dimension fan-out + synthesis).
- **Activity:** static (read/trace/reason) · dynamic (run it — Playwright/E2E/tests/API). Dynamic requires a designated SAFE environment (never prod/shared — OPERATIONAL_SAFETY D/F).

Presets: **quick audit** (whole·light·static) · **full audit** (whole·full·static) ·
**flow audit "X"** (feature·deep·static+dynamic) · **security probe "X"**
(feature·Security·dynamic).

## Pipeline

### Phase 0a — Intake (always first)
Map the user's plain-language request onto (scope, depth, activity) with sensible
defaults; present it back for one-tap confirmation in plain language — do NOT ask
three blank questions. If activity includes dynamic, confirm a safe target
environment. The user need not know the axis vocabulary.

### Phase 0b — Scoping & Audit Plan (Full only)
Recon the system; select dimensions from `../audit/dimension-catalog.md` (always-on + conditional +
any bespoke lens this system needs); state depth per dimension and what is out of
scope with a reason. For large systems, decompose into subsystems + a coverage
matrix. **User approves the Audit Plan** before the fan-out.

### Phase 1 — Fan-out
One subagent per selected dimension, each loading `../audit/method-core.md` + its
dimension `SKILL.md`, each on a fresh context with a single mandate, returning
structured findings. (Flow scope = a vertical slice traced across layers instead of
a horizontal sweep.)

### Phase 2 — Synthesis
Deduplicate cross-dimension overlaps; adversarially verify high-severity findings.

### Phase 3 — System narrative + verdict
Lead with the *complete picture*: architecture overview, how it is built, what is
good, what is risky, and a maturity assessment. Then the consolidated findings.

### Phase 4 — Coverage check + self-improvement
Bidirectional: (a) every finding maps to exactly one dimension — a finding that
fits nowhere signals a catalog gap; (b) every part of the system was examined by
some lens — uncovered territory is a candidate new dimension. Emit a "Meta" section
with the coverage matrix and proposed catalog/method improvements.

Write those proposals into the audited project's report, **not** into this
plugin. `dimension-catalog.md` and `method-core.md` belong to the installed
plugin: they are read-only from a project's point of view, and the next plugin
update overwrites anything edited there. A catalog gap worth keeping is a change
to this repository, proposed the way any other change to it is proposed.

## Light mode
Skip 0b/1/2 fan-out: load the selected dimension skills and do one combined pass in
one context; still produce a short narrative + findings.

## Output
Write the report to the **audited project's** repo. Full report = System narrative &
verdict → per-dimension findings → Meta/coverage. Severity scale
Critical/High/Medium/Low/Info shared across dimensions.
