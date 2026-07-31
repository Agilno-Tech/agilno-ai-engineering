# Guardian Orchestration Matrix

**Purpose:** A deterministic contract that tells the main Claude session (orchestrator) **which guardians it MUST invoke** depending on the diff contents, the gate type, and the task scope.

**Why this exists:** Guardian agents are read-only enforcers. For enforcement to be effective, the orchestrator MUST invoke them at the right time. Without this matrix, enforcement depends on the orchestrator's memory, which is a single point of failure. This document removes the ambiguity.

**Binding:** The orchestrator uses this matrix as a decision table before every gate. Not invoking a required guardian is equivalent to a guardian failure (treat as if the guardian returned FAIL).

---

## 1. Gates (when guardians run)

| Gate | Trigger | Granularity |
|------|---------|-------------|
| **G1 (Pre-plan)** | An implementation plan is written, before any code | Per plan |
| **G2 (Pre-commit)** | Ready for `git commit`, before the commit is created | Per commit (staged diff) |
| **G3 (Pre-PR)** | Ready to open a pull request, before it opens. The gate recognises `gh pr create`, `glab mr create`, a push carrying `merge_request.create`, and a Bitbucket `pullrequests` API call | Whole branch (cumulative diff from the base) |
| **G4 (Pre-merge)** | PR review passed, before final merge | Whole PR (last push) |
| **G5 (Doc bump)** | A canonical spec changed version | The whole documentation corpus |
| **G6 (Manual)** | The orchestrator or user explicitly requests an audit | Per request |

---

## 2. File-pattern -> required guardian matrix

For each file pattern in the diff, every guardian in the "Required" column MUST be invoked at the matching gate.

### Backend code

| File pattern | G2 (pre-commit) | G3 (pre-PR) | G4 (pre-merge) |
|--------------|------------------|-------------|-----------------|
| `apps/backend/src/**/*.ts` | no-shortcuts, scope-creep | + security, test-coverage, implementation-guardian | + spec-alignment, doc-consistency (if doc-affecting) |
| `apps/backend/src/auth/**` | no-shortcuts, scope-creep, **security** | + **security**, test-coverage, implementation-guardian | + spec-alignment |
| `apps/backend/src/**/*.spec.ts` | no-shortcuts, scope-creep | + test-coverage | (same) |

### Frontend code

| File pattern | G2 | G3 | G4 |
|--------------|------|------|------|
| `apps/frontend/**/*.tsx` | no-shortcuts, scope-creep, **ux-language** | + security (forms), test-coverage, **ux-language**, implementation-guardian | + spec-alignment |
| `apps/frontend/**/*.ts` | no-shortcuts, scope-creep | + security, test-coverage, implementation-guardian | + spec-alignment |
| `messages/*.json`, `locales/**` | scope-creep, **ux-language** | + **ux-language** | (same) |

### Shared

| File pattern | G2 | G3 | G4 |
|--------------|------|------|------|
| `packages/shared/**/*.ts` | no-shortcuts, scope-creep | + security, test-coverage, implementation-guardian | + spec-alignment, doc-consistency |

### Database & migrations

| File pattern | G2 | G3 | G4 |
|--------------|------|------|------|
| `migrations/*.sql`, `db/migrations/**` | **no-shortcuts** (Group 6.A), scope-creep | + security, implementation-guardian | + spec-alignment |
| `prisma/schema.prisma` (if used) | no-shortcuts, scope-creep | + security, implementation-guardian | + spec-alignment |

### Shell, Docker, CI

| File pattern | G2 | G3 | G4 |
|--------------|------|------|------|
| `*.sh`, `*.bash`, `Makefile` | **no-shortcuts** (Group 6) | + security | (same) |
| `Dockerfile*`, `docker-compose*.yml` | **no-shortcuts** (Group 6), scope-creep | + security | (same) |
| `.github/workflows/*.yml` | **no-shortcuts** (Group 6), scope-creep | + security | (same) |
| `package.json` (scripts block) | **no-shortcuts** (Group 6), scope-creep | + security | (same) |

### Documentation

| File pattern | G2 | G3 | G4 | G5 |
|--------------|------|------|------|------|
| `docs/specs/**` | scope-creep | + spec-alignment (if referenced), doc-consistency | + spec-alignment | + doc-consistency |
| `docs/decisions/*.md` (new ADR) | scope-creep, doc-consistency | + doc-consistency | (same) | + doc-consistency |
| `docs/runbooks/*.md` | scope-creep | + doc-consistency, no-shortcuts (Group 6 in code blocks) | (same) | + doc-consistency |
| `CLAUDE.md`, `OPERATIONAL_SAFETY.md` | scope-creep, **security**, doc-consistency | + doc-consistency, security | + spec-alignment | + doc-consistency |
| `agents/*.md` (guardian def) | scope-creep, doc-consistency | + doc-consistency | (same) | + doc-consistency |

### Plan files

| File pattern | G1 (pre-plan) | G3 | G4 |
|--------------|------------------|------|------|
| Implementation plan (any) | **spec-alignment** | + implementation-guardian (after code) | (same) |

---

## 3. Diff-size scaling rules

Some guardians become MANDATORY based on diff size, regardless of file pattern:

| Diff size (LOC changed) | Additional required guardians (G3 pre-PR) |
|---------|------------------------------|
| ≤50 | (no additions beyond the file-pattern matrix) |
| 51–200 | + scope-creep (cumulative range) |
| 201–500 | + scope-creep, doc-consistency |
| 501+ | + scope-creep, doc-consistency, manual orchestrator triage required |

---

## 4. Cumulative scope rules

For G3 (pre-PR) and G4 (pre-merge), guardian invocations MUST use the cumulative diff `git diff <task_base_sha>..HEAD`, NOT just the last commit. This catches multi-commit scope-split attacks.

`task_base_sha` MUST be set at task start by the orchestrator (`git rev-parse HEAD` before the first commit) and passed to every relevant guardian.

> Hardened tier only: `task_base_sha` is additionally bound into an HMAC-signed
> anchor file. See `docs/hardened-tier.md`.

---

## 4b. Materiality and the two guardian classes

Guardians are not uniform, and treating them as uniform is what makes verdicts
get skimmed.

**Hard-block guardians:** `security-guardian` and `no-shortcuts-guardian`. Every
finding blocks. Their scope is already narrow enough that anything they report
is by definition material.

**Materiality-scoped guardians:** `spec-alignment`, `implementation-guardian`,
`test-coverage`, `ux-language`, `scope-creep`, `doc-consistency`. Each carries a
`# Materiality` section defining what counts as a finding for it. Non-material observations go in
a `Non-blocking observations:` section after the strict verdict block.

The orchestrator aggregates `Status`/`Blocking` exactly as before. The
observations channel never affects either, and observations are relayed to the
user without acting on them unless asked.

> **Why:** a reviewer that reports everything trains the reader to skim, and
> reporting volume drives over-engineering, since findings get "fixed" by adding
> code nobody needed. Narrowing what counts as a finding is not the same as
> lowering severity once something does count.

## 5. Multi-guardian conflict resolution

When two or more guardians flag the same line:
- **Same severity:** report both; the orchestrator triages.
- **Different severity:** the higher severity governs (CRITICAL > HIGH > MEDIUM > WARNING).
- **Conflicting fix recommendations:** the orchestrator escalates to the user with both recommendations + analysis.
- **Same finding code from different guardians:** report once with all sources cited.

Deduplication is the orchestrator's responsibility, NOT the individual guardians'. Guardians always report independently.

---

## 6. Orchestrator workflow

```
Step 1: Identify file patterns in the diff
   git diff --name-only <base>..HEAD | sort -u

Step 2: For each pattern, look up the required guardians in this matrix
   For each unique guardian -> add to the call list

Step 3: Apply diff-size scaling rules (if applicable)

Step 4: Set task_base_sha at task start (hardened tier: create the signed anchor)

Step 5: Invoke each required guardian in parallel (independent verdicts)

Step 6: Aggregate verdicts:
   - If ANY guardian Status=FAIL or Headers contains VERDICT_INCOMPLETE -> FAIL
   - Otherwise -> PASS

Step 7: For FAIL verdicts:
   - List violations grouped by guardian
   - Apply multi-guardian conflict resolution (Section 5)
   - Present to the user with each finding + recommended fix + decision needed

Step 8: User approves fixes -> orchestrator implements (NEVER guardians implement) ->
        re-run guardian invocations from Step 5
```

---

## 7. Guardian skip / failure semantics

- A guardian returning `Status: SKIPPED` MUST include a reason in its Evidence block. The orchestrator validates the reason against this matrix. If the matrix says the guardian was REQUIRED for the diff, SKIPPED is itself a FAIL with `WRONGFUL_SKIP`.
- A guardian timing out or returning an unparseable verdict → treat as `Status: FAIL Headers: VERDICT_INCOMPLETE`.
- A guardian whose verdict omits the `Files scanned digest` field → treat as compromised → FAIL.

---

## 8. Out of scope (handled elsewhere)

- HMAC anchor verification: `docs/hardened-tier.md`. There is no switch for the hardened tier, a project adopts it by having its guardians follow that document.
- CI/CD integration: `docs/specs/technical/` (CI pipeline spec when it exists).
- Per-guardian internal logic: each `agents/*.md` in this repository.
