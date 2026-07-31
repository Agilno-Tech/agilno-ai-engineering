# Dimension Catalog — v3

The exhaustive list of audit dimensions. The `audit` orchestrator selects the
applicable subset per project; excluded dimensions are marked N/A **with a reason**
in the Audit Plan, so completeness never depends on memory. The coverage /
self-improvement loop appends new dimensions here and bumps the version.

## Catalog

| # | Dimension (family) | Core question | Applies when |
|---|---|---|---|
| A | **Security** | Can this be attacked or leak? | always |
| B | **Correctness & Code Quality** | Does it work; edge cases, error handling, complexity, dead code, tech debt? | always |
| C | **Architecture & Maintainability** | How is it built; reuse, single source of truth, coupling, what breaks when you add X? | always |
| D | **Performance & Scalability** | Runtime/asset/query cost, behavior under load, SPOFs, resilience? | always |
| E | **Data & Persistence** | Schema, migrations, integrity, indexing, PII, backup/recovery? | there is a datastore |
| F | **API & Integration Contracts** | Design, versioning, backward-compat, external integrations? | there is an API / integrations |
| G | **Testing & QA** | Coverage, test quality, types, CI gating? | always (absence is itself a finding) |
| H | **DevOps, Infra & Operability** | CI/CD, env/secret separation, IaC, deploy safety, monitoring/logging/observability? | always |
| I | **Dependencies & Supply Chain** | Deps, CVEs, licenses, bus factor, external runtime deps? | always |
| J | **Frontend Quality** | a11y, SEO, semantic HTML, responsive? | there is a web UI |
| K | **Documentation & Onboarding** | README, ADRs, runbooks; can a new dev become productive? | always |
| L | **Compliance & Privacy** | GDPR, licensing, consent? | handles personal data / regulated |

Plus a light **Engineering Process** lens (git hygiene, commit/PR quality) when relevant.

## The reviewer for each dimension

| # | Dimension | Dedicated skill |
|---|---|---|
| A | Security | `security-review` |
| B | Correctness & Code Quality | `code-review` |
| C | Architecture & Maintainability | `architecture-review` |
| D | Performance & Scalability | `performance-review` |
| E | Data & Persistence | `database-migration` |
| F | API & Integration Contracts | `api-contract` |
| G | Testing & QA | `testing-quality` |
| H | DevOps, Infra & Operability | `devops-infra` |
| I | Dependencies & Supply Chain | `dependencies-review` |
| J | Frontend Quality | `frontend-quality-review` |
| K | Documentation & Onboarding | `documentation` |
| L | Compliance & Privacy | `compliance-privacy-review` |

**All twelve dimensions have a reviewer.** Each inherits `method-core.md` and
emits the shared output contract, so findings aggregate across dimensions without
the synthesiser normalising anything.

Seven of them are dual-mode: the same skill builds and judges, because the
discipline is the same in both directions — you cannot review a migration well
without knowing how to write one. The `## When to use` section of each names its
two modes.

## How the orchestrator uses this
- Always-on: A, B, C, D, G, H, I, K. Conditional: E, F, J, L (per "Applies when").
- Every excluded dimension is listed in the Audit Plan as `N/A — <reason>`.
- The Phase 0 scoping step also asks: "what is unusual about THIS system that
  needs a bespoke lens not in this catalog?" — the completeness backstop.

## Changelog
- v3 (2026-07-22) — full coverage. Promoted `testing-quality` (G),
  `devops-infra` (H), `documentation` (K), `api-contract` (F) and
  `database-migration` (E) to dual-mode dimension skills, and added
  `compliance-privacy-review` (L), which had neither a skill nor a fallback.
  Twelve of twelve dimensions now have a reviewer inheriting `method-core.md`.
- v2 (2026-07-22) — added the coverage table. The catalog declared twelve
  dimensions while four reviewers existed, including none for two always-on
  dimensions; `code-review` and `security-review` were promoted to full
  dimensions, bringing coverage to six, and the remaining six are now labelled
  with their fallback rather than implied to have a reviewer.
- v1 (2026-07-01) — initial catalog (A–L + Engineering Process).
