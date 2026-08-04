# Guardian agents overview

Specialized read-only agents that verify the implementation follows the spec, with no hallucinations, no shortcuts, no scope creep. They never write code. They read, analyze, and issue a verdict.

## Philosophy

1. **Never write code.** They only read, analyze, and issue a verdict with a cited source (`file:line`).
2. **Default is FAIL.** If a guardian is unsure, it blocks rather than letting work through.
3. **The verdict goes to the orchestrator** (the main Claude session, acting as orchestrator), never directly to the working agent. This prevents "negotiating" with a guardian.
4. **English verdicts** for the technical guardians. The `ux-language-guardian` may write its narrative in the project UI language, but its structural tags stay English (see below).

### Structural tag contract (across all guardians, for orchestrator parsing)

Even when a verdict narrative is written in the UI language, the **structural tags MUST stay English** for orchestrator parsing:

- `Status:` is always one of the literals `PASS` / `FAIL` / `SKIPPED`.
- `Headers:` is always English (e.g., `VERDICT_INCOMPLETE`).
- `Blocking:` is always `YES` / `NO`.
- Finding codes are always SCREAMING_SNAKE_CASE English.
- Severity literals are always English (`CRITICAL`, `HIGH`, `MEDIUM`, `WARNING`).

All three Status literals must be exact case-sensitive matches. Any drift (e.g., `Status: pass`, `Status: PASS (with notes)`) → the orchestrator treats it as FAIL.

## The 8 core guardians

### Group A: Spec & scope (3)

| # | Guardian | When | Reads | Blocks if |
|---|----------|------|-------|-----------|
| 1 | `spec-alignment-guardian` | Pre-plan gate | Plan + functional spec + open questions + decisions | An item is not in the spec, contradicts it, or touches an unresolved open question |
| 2 | `implementation-guardian` | Post-code, pre-PR | Plan + git diff | The diff contains more or less than the plan, or an out-of-scope refactor |
| 3 | `scope-creep-guardian` | Pre-commit | `git diff --cached` + commit message | The commit does something other than what its message says |

### Group B: Code-standard non-negotiables (3)

| # | Guardian | When | Reads | Blocks if |
|---|----------|------|-------|-----------|
| 4 | `no-shortcuts-guardian` | Pre-commit and pre-PR | Diff + CLAUDE.md + OPERATIONAL_SAFETY.md | Forbidden phrase, `any`, `@ts-ignore`, mock-in-prod, hardcoded secret, or a Group 6 destructive/bypass command |
| 5 | `security-guardian` | Pre-PR (and pre-commit for auth/secrets files) | Diff + CLAUDE.md + security spec | OWASP Top 10 / API Top 10, missing auth, missing ownership check, missing rate limit, PII in logs |
| 6 | `test-coverage-guardian` | Pre-PR | Diff + spec files + coverage report | New service/endpoint/consumer without a test, coverage <80%, anti-pattern test |

### Group C: Integration & UX (2)

| # | Guardian | When | Reads | Blocks if |
|---|----------|------|-------|-----------|
| 7 | `ux-language-guardian` | Pre-PR if the diff touches frontend | Diff + CLAUDE.md + design spec | Wrong-language text, missing empty/loading/error state, technical jargon, bad copy |
| 8 | `doc-consistency-guardian` | After a spec bump / on suspected drift | All canonical docs | Contradictions, stale citations, version drift, numerical drift |

## Two rigor tiers

### Standard tier (default)

The verdict format below, a fail-closed parser, the orchestration matrix, and multi-guardian conflict resolution. No cryptographic anchoring. Right for normal projects.

### Hardened tier (optional)

Adds HMAC-signed task anchors and content-digest spoof-resistance so a compromised working agent cannot forge a passing verdict. Use for zero-tolerance projects (production data, regulated domains). There is no switch for it. A project adopts the tier by having its guardians follow `docs/hardened-tier.md`, which means the tier is only as real as the practice.

## Verdict format (uniform, strict, machine-parseable, evidence-backed)

All eight guardians emit this same header, Evidence block, and footer. Status is ONLY one of the three literals. No qualifiers. A guardian may add its own detail after the block, and `doc-consistency-guardian` does, but nothing replaces the block: the parser is fail-closed and reads it first.

```
Guardian: <name>
Status: PASS | FAIL | SKIPPED
Headers: <comma-separated list, or "none">

Evidence:
  Commands run:
    - <verbatim shell command>
  Files scanned: <count>
  Files scanned digest: <sha256 of "path\tblob_sha\n..." (sorted by path), first 64 hex>
  Digest scope: diff | spec | mixed
  Inputs read:
    - <file:line range or "full file">
  Diff base SHA: <sha or "n/a">
  Verdict timestamp: <ISO-8601 UTC>

<finding counters where applicable>

(if findings:)
1. <CODE> | severity=<CRITICAL|HIGH|MEDIUM|WARNING>
   File: <file:line>
   ... (guardian-specific fields)
   Rule: <CLAUDE.md:line OR spec-file:section>
   Remediation: <concrete fix>

Blocking: YES | NO
```

### Parsing and cross-check rules (the orchestrator MUST)

1. **Fail-closed parser:** if a verdict does not parse as the structure above → treat as FAIL.
2. **Status must be a literal match** (`PASS`/`FAIL`/`SKIPPED`). Anything else → FAIL.
3. **The enumerated findings are the authority, and the summary is checked against them.** `Status`, `Blocking` and the finding counters are what the guardian *claims*. The numbered finding lines are what it *found*. Where the two disagree, the findings win. So `Blocking: YES` is forced whenever any finding line carries `severity=CRITICAL` or `severity=HIGH`, and a finding line whose severity cannot be read counts as blocking, because "nobody can tell how bad this is" fails closed. Do not key this on a counter: the counters are guardian-specific, from `Findings total: M` to `Findings: M` to a prose line, and a rule that reads them is only as reliable as the spelling. A counter of zero above an enumerated CRITICAL is not a clean verdict, it is a broken one, and rule 4 catches it.
4. **`VERDICT_INCOMPLETE` = automatic FAIL regardless of the Status line.** It arrives two ways. A guardian declares it in `Headers:` when its own analysis is incomplete. Or it is derived, when the summary contradicts the findings under it, which is a guardian misreporting itself and is exactly as unusable as an analysis that never finished. `evals/lib/parse-verdict.mjs` implements both, and keeps the declared `Status` and `Blocking` beside the derived ones so the disagreement stays visible rather than being quietly overwritten.
5. **Evidence digest scope:** each guardian declares its digest scope (diff / spec / mixed). Wrong scope for a guardian → FAIL.
6. **Verdict timestamp** must be within the last 5 minutes (prevents replay of old verdicts).

> The Standard tier verifies the Evidence block structurally. The Hardened tier
> additionally recomputes the content digest and the HMAC anchor signature to make
> verdict spoofing infeasible.

## How to invoke them from the orchestrator

The orchestrator (main Claude session) reads the orchestration matrix (`orchestration-matrix.md`) to decide which guardians are required for a given diff and gate, then invokes each one and aggregates the verdicts.

```
Agent({
  subagent_type: "spec-alignment-guardian",
  description: "Pre-plan gate for <feature>",
  prompt: "Review the following implementation plan against the approved functional spec.\n\n<plan>\n...\n</plan>\n\nReport per the verdict format in your agent definition."
})
```

Multiple guardians run in parallel at the pre-PR gate; the orchestrator deduplicates findings (see the conflict-resolution section of the matrix).
