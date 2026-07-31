# Guardian Hardened Tier: HMAC anchors & spoof-resistance

> The hardened option a project can adopt by hand. There is no switch, and
> nothing in the plugin turns it on. This document is what a project's
> guardians actually have to follow to adopt it. It hardens
> the Standard-tier verdict contract so a compromised working agent cannot
> forge a passing verdict, adding two mechanisms: content-digest
> spoof-resistance and HMAC-signed task anchors.

Defined in `docs/guardians.md`, not here: the Standard tier (see "Two rigor
tiers") and the verdict's Evidence block (see "Verdict format"). This
document assumes both and covers only what the Hardened tier changes on top
of them.

## Threat model

The Standard tier trusts that a guardian actually read the files it claims to. A compromised or adversarial working agent could produce a perfectly formatted `Status: PASS` verdict without reading anything. The Hardened tier makes that infeasible.

## Mechanism 1: Content-digest spoof-resistance

Every guardian's Evidence block already includes `Files scanned digest`. In the Hardened tier the orchestrator MUST recompute it independently and require an exact match:

- For each file in the guardian's scope, get `git hash-object <path>` (or `sha256` of the content if not tracked).
- Sort by path, form `path1\tblob_sha1\npath2\tblob_sha2\n...`, compute `sha256`, take the full 64 hex chars.
- Compare to the verdict's digest. Any mismatch → FAIL.

A path-only digest is forbidden. The content blob hash is mandatory, because an attacker who sees the diff scope can produce a path-only digest without reading the bytes. A truncated digest (fewer than 64 hex characters) is forbidden too, because of collision risk.

## Mechanism 2: HMAC-signed task anchors

The `task_base_sha` alone is manipulable if an attacker can write to the workspace. Bind it into a signed anchor.

### Anchor file format

`.claude/task-anchors/<task_id>.txt`:
```
task_id=<uuid>
sha=<task_base_sha>
created_at=<ISO-8601 UTC>
signature=<base64(hmac_sha256(secret, "task_id=...\nsha=...\ncreated_at=..."))>
```

### Orchestrator flow at task start
1. Generate `task_id` (UUID v4).
2. Capture `task_base_sha = git rev-parse HEAD`.
3. Read `secret` from env `GUARDIAN_HMAC_SECRET` (set at session start, never committed).
4. Compute HMAC-SHA-256 over the payload with the secret.
5. Write the anchor file.
6. Pass `task_id` + `task_base_sha` to the guardians.

### HMAC secret requirements
- Minimum 32 random bytes, base64-encoded (≥44 base64 chars). Generate with `openssl rand -base64 32`. Shorter/low-entropy → guardian rejects with `WEAK_HMAC_SECRET`.
- The secret MUST NEVER appear in logs, errors, guardian output, or commit messages. If a guardian's Commands-run block contains `printenv`/`env`/`cat /proc/*/environ`/`set`, the orchestrator treats the verdict as compromised → FAIL.
- Rotate the secret at the start of each session. Prior-session anchors become invalid by design.

### Verification in `implementation-guardian` and `scope-creep-guardian`
1. Read the anchor file. Missing → `MISSING_TASK_ANCHOR`.
2. Verify `sha == task_base_sha` (the passed argument). Mismatch → `TAMPERED_TASK_BASE`.
3. Recompute the HMAC with the env secret. Mismatch → `INVALID_ANCHOR_SIGNATURE`.
4. `created_at` not older than 24h. Stale → `STALE_ANCHOR`.
5. Reachability: `git merge-base --is-ancestor <sha> HEAD`. Fail → `ANCHOR_NOT_ANCESTOR`.

### What this prevents
- Override of the anchor file: the HMAC is invalid because the attacker does not know the secret.
- Copying an anchor into a "newer" task: the timestamp/task_id and reachability checks fail.
- A git history reset: `ANCHOR_NOT_ANCESTOR` fails.

### What this does NOT prevent
- An attacker extracting `GUARDIAN_HMAC_SECRET` from the env. That is already a full-shell-access scenario where guardians could be skipped directly, so this is defense-in-depth, not perfect security. Consider a key vault / FIDO if the stakes warrant it.

## Additional finding codes (Hardened tier)

`MISSING_TASK_ANCHOR`, `TAMPERED_TASK_BASE`, `INVALID_ANCHOR_SIGNATURE`, `STALE_ANCHOR`, `ANCHOR_NOT_ANCESTOR`, `MISSING_HMAC_SECRET`, `WEAK_HMAC_SECRET`, `MISSING_TASK_ID`.

---

## Binding into the orchestration matrix

Orchestration matrix section 4 (cumulative scope rules) is what sets
`task_base_sha` at task start. In the Hardened tier, that same task-start
moment is when the anchor described in "Mechanism 2: HMAC-signed task
anchors" above gets created, so the value section 4's cumulative-diff rule
anchors to and the value the anchor file signs are always the same
`task_base_sha`, verified in lockstep rather than tracked twice.
