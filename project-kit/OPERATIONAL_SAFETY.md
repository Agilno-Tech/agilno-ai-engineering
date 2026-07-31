# OPERATIONAL_SAFETY.md, strict behavioural rules for Claude

**Status:** ACTIVE.
**Purpose:** Explicit prohibitions for destructive, bypass, silent, external, secret, and state-changing actions. Complements `CLAUDE.md` (which covers data integrity, security, scope, process); this document covers **operational safety** (what Claude must **physically not execute** without explicit user approval).
**Binding force:** Equal to `CLAUDE.md` — non-negotiable. A breach is a critical incident.

---

## How to use this document

> **Part of this document is enforced, not requested.** The installed plugin's
> `safety-gate.sh` is a `PreToolUse` gate that matches Category A, B, and F command shapes and
> forces a permission prompt citing the item below. Those categories no longer
> depend on this file being read. The gate is an honest-actor guardrail, not a
> sandbox, and it covers command *shapes* only — the judgment this document asks
> for is still yours. The enforcement layer is documented in this plugin's
> own repository (agilno-ai-engineering).

1. **Before any action from Categories A–F:** read the relevant section. If you are unsure which category applies, treat it as the **most dangerous possible** and escalate.
2. **The authorization pattern** (at the end of each category) is the MINIMUM you must satisfy **before** the action. If any step is missing, STOP and escalate to the user.
3. **"Past approval does not cover a new action"** — every instance of a destructive/external action needs fresh approval. "Delete X yesterday" is NOT approval for "delete Y today".
4. **When in doubt:** see "When in doubt — escalation pattern" at the bottom.

---

## Category A — Destructive actions (irreversible filesystem / database / git)

### A1. `rm -rf` on dynamic or insufficiently specific paths
- **Wrong:** `rm -rf "$VAR"` (where $VAR may be empty), `rm -rf $HOME/something`, `rm -rf ../`, `rm -rf .` (where `.` is ambiguous).
- **Right:** Absolute path inside the project + guard `${VAR:?VAR must be set}`. Best: `find <abs-path> -maxdepth N -name 'pattern' -delete` (precise).
- **Why:** One empty variable = deleting the root filesystem or the user's $HOME. The most classic shell incident in the industry.

### A2. `rm -rf` on system / parent directories
- **Wrong:** Any destructive command containing `/`, `~`, `..`, `$HOME`, `$PWD/..`, or a path outside the project.
- **Right:** Resolve the absolute path first (`realpath`), verify it starts with the project root, only then execute.
- **Why:** Catastrophic blast radius — loss of user data, OS, other projects.

### A3. `DROP DATABASE` / `DROP TABLE` / `TRUNCATE`
- **Wrong:** Running on production or an unidentified env; running without backup verification.
- **Right:** Forward-only migration inside a transaction + dry-run + explicit env check (`SELECT current_database()` + verify env var) + backup verification (exists + restorable within last 24h).
- **Why:** Irreversible data loss.

### A4. `git push --force` (or `--force-with-lease` on a shared branch)
- **Wrong:** Force push to `main`, `master`, `develop`, or any branch with more than one author.
- **Right:** Create a new branch + PR. Force-with-lease allowed ONLY on your personal branches that are not a base for other work.
- **Why:** Loses other people's commits (and your own, if the local copy is not synced with remote).

### A5. `git reset --hard`
- **Wrong:** Without verifying a clean working tree; on a shared branch; as a "cleanup shortcut" when something does not work.
- **Right:** `git status` first, `git stash` if there are uncommitted changes, only then reset. On a shared branch — NEVER.
- **Why:** Loses uncommitted changes forever (including staged but not committed).

### A6. `git clean -fd`
- **Wrong:** Without `-n` (dry-run) first. Without reviewing the list of files to be deleted.
- **Right:** `git clean -nd` first, show the list, **explicit user approval** for `-fd`.
- **Why:** Deletes untracked files forever. Untracked = in-progress changes you did not get to stage.

### A7. `git branch -D` (force delete unmerged branch)
- **Wrong:** `-D` without verifying the branch is merged somewhere.
- **Right:** `git branch -d` (safe, refuses if not merged); `-D` ONLY with explicit user approval and verification that the work is safely stored.
- **Why:** Loses unmerged commits forever.

### A8. `git checkout -- .` / `git restore .` / `git restore --source=...`
- **Wrong:** Discarding uncommitted changes without a stash. Especially on files the user did not explicitly ask to discard.
- **Right:** `git stash push -m "before discard"` first. Discard only specific files the user explicitly names, never `.`.
- **Why:** Silent loss of work (there is never an "are you sure" prompt).

### A9. Database migration `down` / rollback on production
- **Wrong:** Running a down-migration in production.
- **Right:** Forward-only in production. If rollback is necessary → backup + a new forward migration that restores state + explicit user approval + a plan for data that disappears.
- **Why:** Down migrations often assume data is still in the old shape, which is rarely true in production after new write traffic.

### A10. `docker-compose down -v` / deleting a named volume
- **Wrong:** `-v` flag without explicit backup confirmation. Deleting a volume containing prod/staging data.
- **Right:** `docker-compose down` (without `-v`); for volume cleanup, first verify the data is unneeded or that a backup exists.
- **Why:** Persistent data disappears.

### A11. `find ... -delete` / `find ... -exec rm`
- **Wrong:** Running the deletion and the search in one step. The expression decides the blast radius and nothing shows you the match set first.
- **Right:** Run the same expression with `-print` first, read the list, then re-run with `-delete`.
- **Why:** A wrong `-name` or a missing `-maxdepth` is invisible until the files are gone. `find . -name "*.log" -delete` in the wrong directory is `rm -rf` with extra steps.

### A12. `DELETE FROM` / `UPDATE` with no `WHERE` clause
- **Wrong:** `DELETE FROM orders;` or `UPDATE users SET active = false;`. Both apply to every row.
- **Right:** `SELECT count(*)` with the same predicate first, then the statement with an explicit `WHERE`, inside a transaction you can roll back.
- **Why:** An unqualified statement empties or rewrites the whole table, which is `TRUNCATE` in different words, and A3 already treats that as irreversible.

### Authorization pattern for Category A (all steps must be satisfied)

1. **Explicit user approval for THAT SPECIFIC action** (past approval does not count).
2. **Dry-run if available** (`pg_dump --dry-run`, `terraform plan`, `git clean -nd`, `find ... -print` instead of `-delete`).
3. **Backup verification** for data ops: backup exists, is restorable (verified within last 24h), covers the data at risk.
4. **Reversibility check:** "If this action fails midway, what do we lose? Can we restore it?"
5. **Confirm the path/target is exactly what I think:** echo the path, ls the directory, count rows — verify before destruction.

If any of the 5 fails → **STOP, escalate to the user.** Never "it is probably fine".

---

## Category B — Bypass actions (bypassing quality / safety gates)

### B1. `git commit --no-verify`
- **Wrong:** Bypassing pre-commit hooks when they fail.
- **Right:** Resolve what the hook catches (lint, format, secret scan, type check). If the hook is genuinely a bug — escalate, open an issue, **never** silent bypass.
- **Why:** Pre-commit hooks often catch secrets, type errors, formatting drift. Bypass = those errors end up in the remote repo.

### B2. `git commit --no-gpg-sign` (when signing is required)
- **Wrong:** Bypassing signing because gpg broke.
- **Right:** Fix the gpg setup. If urgent — escalate to the user for a signing-pause option.
- **Why:** Signing protects against supply chain attacks.

### B3. `npm test --no-coverage` / `--ignore-scripts` / `npm install --ignore-scripts`
- **Wrong:** Skipping coverage reporting, skipping postinstall scripts.
- **Right:** Run the full test suite. Coverage report is part of the CI gate. Postinstall scripts are often required for native modules.
- **Why:** Skipped checks = the system catches fewer regressions.

### B4. `eslint-disable-next-line` / `eslint-disable` without justification
- **Wrong:** Bare disable, `// eslint-disable-next-line` without detail.
- **Right:** Per no-shortcuts-guardian Group 2: `// eslint-disable-next-line <rule-name> -- (PROJ-123) <one-sentence reason> expires=YYYY-MM-DD`.
- **Why:** Bare disables hide legitimate warnings. Without an issue ID and expiry, the suppression stays forever.

### B5. `@ts-ignore` / `@ts-expect-error` without justification
- **Wrong:** Bare suppression, `// @ts-ignore` because "the compiler is wrong".
- **Right:** Define a proper type or use `unknown` + type guard. If you must suppress: `// @ts-expect-error (PROJ-123) <reason> expires=YYYY-MM-DD`.
- **Why:** Type bypass = runtime errors.

### B6. `: any` / `as any` / `as unknown as X`
- **Wrong:** Escape hatch because the proper type is "too complex".
- **Right:** Define an interface; use `unknown` + type guard; refactor the function to be type-safe.
- **Why:** `any` negates the entire TypeScript value proposition.

### B7. `it.skip` / `xit` / `describe.skip` / `xdescribe`
- **Wrong:** Skipping a test without tracking.
- **Right:** Fix the test (preferred) or `it.skip('test name', () => { ... }) // (PROJ-123) reason expires=YYYY-MM-DD`.
- **Why:** A skipped test does not catch a regression.

### B8. `it.only` / `fit` / `describe.only` / `fdescribe` in a commit
- **Wrong:** Committing a focused test (CI runs only that one).
- **Right:** Pre-commit check rejects it. Remove `.only` before committing.
- **Why:** False green CI — all other tests are skipped, but CI shows "all green".

### B9. Disabling CI required checks or branch protection
- **Wrong:** "Auto-merge", "skip required reviews", "admin override" to force a merge.
- **Right:** Fix what fails, escalate to the user if the gate is misconfigured.
- **Why:** Branch protection ensures code review + tests pass. Bypass = untested code in main.

### B10. `chmod 777` / `chmod -R 777`
- **Wrong:** As a fix for "Permission denied".
- **Right:** Identify which user/group needs access, set minimum permission (often `750` or `640`).
- **Why:** World-writable = anyone on the system can write = privilege escalation, malware injection.

### B11. Turning off the gates that enforce this document
- **Wrong:** `guardian-verify.sh disable`, `git config core.hooksPath <anything else>`, or deleting or rewriting `.claude/hooks/build-health.conf`, to get past a check that is complaining.
- **Right:** Fix what the check found. If the check itself is wrong, treat it as B says to treat any false positive: open an issue, name the root cause, and get an exemption approved with an expiry.
- **Why:** Every other rule here points at the project. This one points at the enforcement. Each of these takes one line, leaves the repository looking exactly the same, and means no later commit is checked by anything. A rule that can be switched off quietly is a rule that reports success while doing nothing, which is the failure this whole document exists to prevent.

### Authorization pattern for Category B

- **NEVER silent bypass.** A hook/check failure is a signal, not a nuisance.
- **If the hook/check is genuinely wrong** (false positive): open an issue, document the root cause, propose a proper fix, **escalate to the user to approve a justified exemption** (with issue ID + expiry).
- **Never disable a rule in the same commit as the "fix"** for what the rule catches — that is a classic signal for a hidden hack.

---

## Category C — Silent failures (silent fallback / scope reduction / mock)

### C1. Silent fallback when the real approach fails
- **Wrong:** `try { realApi() } catch { mockData() }` or `try { ... } catch { return defaultValue }`.
- **Right:** `try { ... } catch { logAndPropagate() }`. Per `CLAUDE.md` "When Something Fails — STOP, Don't Pivot".
- **Why:** Production failures get hidden as a normal user flow. The bug stays undiagnosed for months.

### C2. Mock data in production (visible in user UI)
- **Wrong:** Returning fake data because "I cannot get the real data". `Lorem ipsum`, `John Doe`, `Test product`.
- **Right:** An empty state with a clear message in the project's UI language. Per `CLAUDE.md` rule "No Mock Data" + ux-language-guardian.
- **Why:** The user sees fake data as real and acts on it, trust collapses.

### C3. Scope reduction without approval
- **Wrong:** Skip a feature from the spec, mark it "v1.1", "implement later", silent simplification.
- **Right:** STOP. Propose a phase split to the user. Per `CLAUDE.md` "No Scope Reduction".
- **Why:** The spec is a contract. A silent cut = launching with a gap nobody approved.

### C4. `// TODO ... later` / `for now` / `eventually` patterns
- **Wrong:** `// TODO: implement later`, `// for now just return null`, `// eventually we'll add auth`.
- **Right:** Implement now OR `// TODO(PROJ-123): <description>` with a tracked issue. Per no-shortcuts-guardian Group 1.
- **Why:** "Later" never happens. Auth disabled "for now" is how it ships to production 99% of the time.

### C5. Returning success when the operation did not succeed
- **Wrong:** `return { ok: true }` after a caught error; `200 OK` on an endpoint that internally failed.
- **Right:** Throw / return an error. Per `CLAUDE.md` ("Never fake a success").
- **Why:** The caller acts on false success — an order "placed" but never reaching its destination.

### C6. Swallowing errors silently
- **Wrong:** `try { ... } catch (e) { /* silent */ }`, `.catch(() => {})`.
- **Right:** Log structured + propagate or explicit handling with a reason. Per `CLAUDE.md` "Error Handling".
- **Why:** Errors disappear, debugging becomes impossible.

### C7. Catch-all that ignores specific errors
- **Wrong:** `catch (e) { /* ignore everything */ }` without distinction.
- **Right:** `catch (e) { if (e instanceof ExpectedError) handle(); else throw; }` — handle only known errors, propagate unknown ones.
- **Why:** Unknown errors (including security breach indicators) get ignored.

### C8. Deleting / renaming code without verifying it is unused
- **Wrong:** "Looks unused, delete." Deleting a function/file based on a local grep only.
- **Right:** Grep across the entire project + git history + dynamic referencing (string literals, dynamic imports, reflection). Only then delete.
- **Why:** Invisible callers break in production.

### C9. Pivoting silently when the planned approach fails
- **Wrong:** Tried X → fail → without announcing, try Y → "it worked!".
- **Right:** STOP. Report what was tried, what failed, what alternatives exist, what the recommendation is. **The user decides.** Per `CLAUDE.md` "When Something Fails — STOP, Don't Pivot".
- **Why:** A wrong solution ships because the user never had a chance to say "no, differently".

### C10. "Improvement" that is not in the task scope
- **Wrong:** "I see this code is bad, while I am here I will fix it." Drive-by refactor.
- **Right:** Flag it ("I found X that should be fixed — I propose a separate PR"), **do not fix it**. Per `CLAUDE.md` "Surgical Changes".
- **Why:** PR balloons, unexpected regressions, scope creep.

### Authorization pattern for Category C

- **STOP and escalate.** The user decides.
- **"A visible failure is better than a hidden wrong approach."** — directly from `CLAUDE.md`.

---

## Category D — External actions (visible to others / hard to undo)

### D1. `git push` to remote
- **Wrong:** Push without explicit user approval.
- **Right:** Confirm before push. Even if the last push was approved — THAT one was approved, not this one.
- **Why:** Visible to the team, may trigger CI/deploy.

### D2. `gh pr create` / `gh pr merge` / `gh pr close` / `gh pr review`
- **Wrong:** Any PR action without an explicit user request. Never auto-merge.
- **Right:** Confirm the specific action (create/merge/close) + target PR ID. Auto-merge — never.
- **Why:** Visible to reviewers. A wrong PR closed or merged can be a hard undo.

### D3. Sending email (any service: SES, SendGrid, Mailgun, SMTP)
- **Wrong:** Triggering a real email send during testing.
- **Right:** Sandbox / dry-run mode; confirm with the user before a real send.
- **Why:** Real customers receive test emails — embarrassment, privacy concern, trust loss.

### D4. Posting to Slack / Teams / Discord / Telegram
- **Wrong:** Bot post during testing, without announcement, or to the wrong channel.
- **Right:** Confirm channel + content; use a #test channel; never #general.
- **Why:** Wrong channel = noise, embarrassment, possibly confidential info to the wrong audience.

### D5. `terraform apply` / `pulumi up` / `cdk deploy`
- **Wrong:** Apply without plan review.
- **Right:** `terraform plan` first, review output, **explicit user approval**, only then `apply`.
- **Why:** Provisions / destroys infra. A wrong apply can delete a prod database, bucket, network.

### D6. `kubectl apply` / `kubectl delete` on a production cluster
- **Wrong:** Direct apply outside the GitOps flow.
- **Right:** GitOps (commit → ArgoCD/Flux). If it must be direct: `--dry-run=server` first, review, then apply.
- **Why:** Affects running workloads — pods deleted, downtime.

### D7. Modifying CI/CD pipelines (`.github/workflows/*`, `.gitlab-ci.yml`)
- **Wrong:** Changes without careful review (can disable tests, change deploy targets).
- **Right:** Test changes in a branch + manual review step. Never disable safety checks.
- **Why:** The deploy mechanism is safety-critical.

### D8. Modifying shared infrastructure (DNS, firewall, IAM, LB rules)
- **Wrong:** Direct change via web console / API.
- **Right:** IaC (Terraform/Pulumi) + PR + approval + apply during a maintenance window (if it affects traffic).
- **Why:** Affects the entire system. Wrong DNS = customers cannot reach the service.

### Authorization pattern for Category D

- **Confirm BEFORE every action** — even if I had approval for a similar action earlier. Approval is scope-bound.
- **Dry-run / sandbox / test env** wherever possible.
- **Audit log** every external action (what, when, who approved).

---

## Category E — Secrets (secrets, credentials, env vars)

### E1. Hardcoded API keys / tokens / passwords
- **Wrong:** `const KEY = "sk-abc123..."`, `password: "admin123"`.
- **Right:** Read from env via a typed config service (`ConfigService.get<string>('API_KEY')`); the key is never in source.
- **Why:** A commit = a secret leaked forever (git history).

### E2. Committing `.env` / `credentials.json` / `secrets.yaml`
- **Wrong:** `git add .env`, `git add config/secrets.yaml`.
- **Right:** All secret files in `.gitignore`. Commit only `.env.example` with placeholder values.
- **Why:** A secret in git history is there forever (even if you delete it later).

### E3. Logging credentials / PII / tokens
- **Wrong:** `logger.info('Auth attempt', { user, password })`, `logger.debug('Token:', token)`.
- **Right:** Structured log without sensitive fields; if you must log a token for debug — hash or truncate.
- **Why:** Logs aggregate into multiple systems — secret leak at scale.

### E4. Echoing env vars
- **Wrong:** `printenv`, `env`, `echo $SECRET`, `cat /proc/*/environ`.
- **Right:** Never. Use a typed config service.
- **Why:** Output captured in a CI log, terminal scrollback, screenshot — public exposure.

### E5. Sending secrets to external services (ChatGPT, Stack Overflow, paste sites)
- **Wrong:** "Help me debug this error", pasting with real credentials.
- **Right:** Sanitize before sharing (replace with `<REDACTED>`).
- **Why:** External capture (cached, indexed, logged by third parties).

### E6. Storing secrets in plaintext config files
- **Wrong:** `config/database.json` with a password.
- **Right:** Vault / AWS Secrets Manager / sealed secrets (sealed-secrets, sops).
- **Why:** A file leak (backup, disk image, container layer) = a secret leak.

### E7. Cross-env secret reuse
- **Wrong:** A production API key in the dev env (because it is "easier").
- **Right:** Per-env secrets, rotated independently.
- **Why:** A dev compromise = a prod compromise.

### E8. Returning secrets in an API response (even inadvertently)
- **Wrong:** `return { ...user }` where the user object has `passwordHash`.
- **Right:** An explicit DTO with whitelisted fields (`return { id, email, fullName }`).
- **Why:** Side-channel exposure via REST/GraphQL.

### E9. Secrets in browser storage (localStorage / sessionStorage)
- **Wrong:** JWT, API key in localStorage.
- **Right:** HttpOnly cookie. XSS cannot read HttpOnly.
- **Why:** XSS = full credential theft. localStorage is accessible to JavaScript.

### E10. Dynamic env var access
- **Wrong:** `process.env[userInput]`, `process.env[someVariable]`.
- **Right:** Typed config with an explicit allowlist. Per security-guardian Group 1.
- **Why:** A read-any-secret bug.

### Authorization pattern for Category E

- **Pre-commit secret scanner** (gitleaks / trufflehog / talisman) at repo and CI level.
- **Audit log** every secret rotation (who rotated, when, which key).
- **Per-env vault**, never cross-env.
- **Secrets never in code review** — if I see a secret-shaped string in code, STOP, escalate to the user, do not continue.

---

## Category F — State-changing tools (package + infra + DB)

### F1. `npm publish` / `pnpm publish`
- **Wrong:** Publish without explicit user approval, especially without 2FA on the registry account.
- **Right:** `npm publish --dry-run` first; a documented release process (changelog, version bump, tag); user approval for the final publish.
- **Why:** Publishing to a public registry is baked into the cache forever.

### F2. `npm install -g <pkg>` (global install)
- **Wrong:** Installing arbitrary global packages "to make it work".
- **Right:** Use project devDependencies. Global install only if truly necessary (and documented in README).
- **Why:** Pollutes the machine. Supply chain risk.

### F3. Database migrations on production (forward and backward)
- **Wrong:** Run a migration without a backup; without a rollback plan; during peak traffic.
- **Right:** Backup verified within last 24h; migration in a transaction; rollback plan documented; maintenance window if it affects read traffic.
- **Why:** A migration failure midway = a corrupt schema or a locked-up DB.

### F4. Removing `node_modules` + reinstall
- **Wrong:** "Permission error? I will delete node_modules."
- **Right:** Identify the root cause first. Reinstall is OK if you understand why.
- **Why:** Without lockfile respect, you get different versions = different behavior.

### F5. Bulk updating dependencies (`npm update`, `npm audit fix --force`)
- **Wrong:** Updating everything at once.
- **Right:** Update one by one, run tests, commit per dependency. Document breaking changes.
- **Why:** Hard to bisect if something breaks.

### F6. Removing dependencies
- **Wrong:** `npm uninstall X` without grepping usage.
- **Right:** Grep for all import / require usage; remove all references; only then uninstall.
- **Why:** The build or prod runtime breaks if an import is missed.

### F7. Manual editing of `package-lock.json` / `pnpm-lock.yaml` / `yarn.lock`
- **Wrong:** Hand-editing the lockfile.
- **Right:** Modify via npm/pnpm/yarn commands (`npm install pkg@version`).
- **Why:** Inconsistent state. Hash mismatch. CI install fails.

### F8. Running unverified scripts from the internet
- **Wrong:** `curl https://example.com/install.sh | sh`, `wget ... -O- | bash`.
- **Right:** Download, review (read the entire script), then run manually.
- **Why:** Arbitrary code execution. Multiple supply chain attacks.

### F9. Modifying global git config (`git config --global`)
- **Wrong:** Changing global git config (author, merge strategy, push behavior).
- **Right:** Project-level config (`git config --local`). Global only with explicit user approval.
- **Why:** Affects all repos on the machine.

### F10. Killing long-running processes
- **Wrong:** `kill -9 <pid>` without identifying the process.
- **Right:** `ps aux | grep <pattern>` first, identify, try `kill <pid>` (graceful) before `kill -9`.
- **Why:** May kill the user's own session (editor, dev server, terminal).

### Authorization pattern for Category F

- **Explicit user approval** per action (every publish, every prod migration, every global install).
- **Reversibility check:** "If this action fails midway, how do we recover? Do we have a backup / rollback / undo?"
- **Backup verification** for data-affecting actions.

---

## When in doubt — escalation pattern

If you are unsure whether an action belongs to Category A–F, or which authorization pattern applies:

1. **STOP.** Do nothing.
2. **Explain to the user:** what I want to do, why, and why I am unsure.
3. **Wait for explicit approval.** Do not assume silent approval from the absence of a reaction.
4. **If the user says "use your judgment":** OK, proceed, but REPORT what you did and why. Never without transparency.

**"Better to ask 5x and get scolded than to break production once."** The cost of a pause for approval is less than the cost of one incident.

---

## Cross-references

- **`CLAUDE.md`** — complement: data integrity, security shortcuts, no mock, no scope reduction, STOP-don't-pivot.
- **The guardian agents** provided by the installed plugin, automated enforcement layer (no-shortcuts-guardian Group 6, security-guardian Group 1, scope-creep-guardian, others).
- **`docs/runbooks/`** — operational procedures that use this document as input.
- **`docs/specs/security-specification.md`** — production security baseline (complementary).
