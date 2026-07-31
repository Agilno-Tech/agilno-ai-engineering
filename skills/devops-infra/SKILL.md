---
name: devops-infra
description: "Use when working on Docker, CI/CD, environment separation, monitoring and logging, or deployment procedures, and when auditing whether a system can be operated safely. Also the DevOps, Infra & Operability dimension (H) of a full audit."
---

# Skill: DevOps & Infrastructure — DevOps, Infra & Operability

## When to use

Work is needed on this area, or an audit needs its **DevOps, Infra & Operability** dimension (catalog dimension H).

Two modes, same discipline:

- **Build** — a pipeline, container, or deployment procedure needs writing.
- **Dimension** — the operational surface needs judging, dispatched by `audit`. Can this be deployed, observed, and recovered?

## Method

Inherit the investigation discipline in `../audit/method-core.md` (read before grep,
trace features end-to-end, diff siblings, inventory all surfaces, prove the
negative, and its anti-patterns). On top of that, for this dimension:

1. **Follow one change from commit to production.** Read the actual pipeline
   definition, not its README. Every gate it passes, every environment it
   touches, every approval it needs or skips.
2. **Ask how a bad deploy is noticed and undone.** If the answer is "a user
   reports it" and "we deploy forward", say so — that is the finding, not a
   missing dashboard.
3. **Trace every secret from where it is stored to where it is read.** Enumerate
   config sources: env files, CI variables, secret managers, baked images.
   Anything reaching an image layer or a log is a finding.
4. **Separate the environments in fact, not in name.** Confirm staging cannot
   write to production data, and that the credentials differ. A shared database
   behind two names is one environment.
5. **Prove the negative on observability.** "There is monitoring" is worthless.
   Name what is alerted on, who receives it, and what an operator does next.

## Checklist

- **Reproducible builds** — pinned base images and locked dependencies; the same
  commit produces the same artifact.
- **Environment separation** — distinct credentials, distinct data, no path from
  a lower environment to production data.
- **Secret handling** — never in the image, the repo, the logs, or a CI echo.
- **Deploy safety** — rollback exists and has been exercised; migrations are
  forward-only in production (`OPERATIONAL_SAFETY.md` A9).
- **Health and readiness** — the orchestrator can tell a starting instance from a
  broken one.
- **Observability** — structured logs, actionable alerts with an owner, and a
  documented first response.
- **Backups** — they exist, and a restore has actually been tested. An untested
  backup is a belief.
- **CI gating** — required checks cannot be bypassed by an admin merge.

## Anti-patterns (beyond `../audit/method-core.md`)

- **Reading the README instead of the pipeline.** The documented process and the
  running one diverge quietly, and only one of them deploys.
- **Accepting "we have monitoring".** Dashboards nobody watches are not
  observability. Ask what pages someone at 03:00.
- **Treating IaC as proof.** Committed Terraform that no longer matches the live
  account is worse than none, because it is trusted.
- **Ignoring the recovery path because nothing has failed yet.**

## Output contract

Inherit the shared contract in `../audit/method-core.md` (five-tier severity, every
finding carrying `file:line` · evidence · impact · fix · verification, and the
mandatory **Checked & clean** section). Lead the report with:

- **Operability verdict** — one line: can this be deployed, observed, and
  recovered by someone who did not build it?
- **Blast radius** — what a bad deploy reaches before anyone notices.
- **Recovery gaps** — what cannot currently be undone.
