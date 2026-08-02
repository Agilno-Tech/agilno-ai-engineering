# The Enforcement Layer

> How this project turns "must never happen without approval" from prose into a
> guarantee. Read this before editing anything in `hooks/`.

## The principle

An instruction is advisory. A hook is a guarantee.

Anthropic's prompting guidance is explicit that constraints of the form "must
never happen without approval" belong in deterministic hooks and permissions,
not in natural-language instructions. Prose is obeyed imperfectly and its
adherence varies with context length, model version, and how much else is
competing for attention. A hook runs every time, in every session, regardless.

`OPERATIONAL_SAFETY.md` is 398 lines of prose. Without a gate, every one of them
is a request. That is the gap this layer closes.

## What is wired today

| Gate | Blocks | Needs setup? |
|---|---|---|
| `safety-gate.sh` | Categories A, B, F command shapes | no (active immediately) |
| `guardian-gate.sh` (staged secrets) | a commit staging `.env*`, `*.pem`, `*.key`, `secrets/**` | no (active immediately) |
| `guardian-gate.sh` (staged secret content) | added lines containing a private key block, an AWS, GitHub, Slack, Stripe or OpenAI style key, a connection string carrying its own credential, or a secret-named field assigned a long literal | no (active immediately) |
| `guardian-gate.sh` (`commit -a` guard) | `git commit -a` while unstaged tracked changes exist | no (active immediately) |
| `guardian-gate.sh` (guardian pass) | commit / PR without a fresh guardian verdict | **yes** (opt-in) |
| `build-health-gate.sh` | commit / PR when the project does not build | **yes** (needs a config) |

All three are `PreToolUse` on `Bash`, in that order.

Two of the three are always on. Build health stays inert until a project
configures it, because a gate that fires on a project with no stack yet teaches
people to switch gates off.

### The secret content scan, and its one escape hatch

The path check reads filenames. That is enough for `.env` and `key.pem` and
useless for a private key pasted into `src/config.ts`, which is the shape most
leaks actually take. The content check reads the added lines instead, so the
filename stops mattering.

Two limits are deliberate and worth knowing before you trust it.

**It reads added lines only.** A commit whose whole purpose is to remove a
leaked credential must not be blocked by the credential it is removing.

**It is heuristics, not proof.** It matches shapes that are a secret and
nothing else: a `BEGIN ... PRIVATE KEY` block, an AWS key id, a GitHub or Slack
token, the Stripe and OpenAI prefix family, a URL carrying its own password, and
a field named like a secret assigned a long opaque literal. A connection string
whose password is the word `password` reads as a documentation placeholder and
passes, which is the right call far more often than not, and is still a gap you
should know about.

The prefix family is matched only at a token boundary, because its bare form is
two letters and a separator and turns up inside ordinary identifiers. Without
that boundary an ordinary `task_` variable with a long name would trip the gate,
and a check that fires on normal code is a check somebody switches off.

A project whose test data contains realistic fake credentials lists those paths
in `.claude/secret-scan-allow`, one glob per line, `#` for comments:

```
# deliberate fake credentials, they are the test data
evals/fixtures/*
docs/examples/*
```

Without that file the check is unshippable to anyone doing security testing,
and making it a file rather than a flag means every exemption is written down
where the next person can read it.

### Why two checks are opt-in

A gate that blocks by default would brick a fresh project.

The **guardian pass** requires a recorded verdict for HEAD. The guardian
ceremony is a process this set *describes*; forcing the marker before a
project has adopted it would block its very first commit. So the check stays
dormant until `.claude/guardian-pass/` exists:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/guardian-verify.sh" enable    # turn the requirement on
"${CLAUDE_PLUGIN_ROOT}/scripts/guardian-verify.sh" pass      # record a verdict for HEAD + staged diff
"${CLAUDE_PLUGIN_ROOT}/scripts/guardian-verify.sh" status    # what is enabled, and is the pass fresh
"${CLAUDE_PLUGIN_ROOT}/scripts/guardian-verify.sh" disable   # turn it back off
```

The script lives inside the plugin, not the project, so a bare
`scripts/guardian-verify.sh` does not resolve from a project's own root.
`${CLAUDE_PLUGIN_ROOT}` is set for a Claude Code session with this plugin
installed, the same variable `hooks/hooks.json` uses to locate the gates
themselves.

A recorded pass expires (default 1800s, `GUARDIAN_PASS_TTL`) and is bound to the
staged diff by digest. Both matter: without expiry a verdict silently covers
work done hours later; without the digest it covers a diff it was never issued
for. The marker cannot prove guardians ran (only the orchestrator knows that),
but it can stop a stale or mismatched verdict passing as a current one.

Markers are gitignored. A verdict is about *this* working tree; one arriving
from someone else's checkout would assert a review that never happened here.

**Build health** needs commands, and a fresh project has no stack. It reads
`.claude/hooks/build-health.conf` (one command per line, `#` comments ignored)
and allows everything when the file is absent. The project writes that file
itself, once it can actually build. Nothing writes it for you, which means the
third gate is inert until somebody decides otherwise, and that is the intended
state rather than an oversight.

```
# .claude/hooks/build-health.conf
pnpm typecheck
pnpm lint
```

Run whole-project commands, never a `--filter` subset: filtering is the exact
failure this gate exists to catch. Tests are deliberately not here, because a
full suite is too slow per-commit and belongs to the review ceremony and CI.

**That config is trusted input, and it travels in the repository.** Each line is
run as a shell command, which is the point, because build commands are shell and
no useful subset of shell survives being locked down. The consequence is worth
stating rather than leaving implied. Clone a repository that already carries a
`build-health.conf`, make one commit with this plugin installed, and whatever
that file contains executes. Read a config before you inherit it, the same way
you would read a `Makefile` or a `package.json` script. It is listed in
`SECURITY.md` under known limits, so it is a documented boundary rather than an
unreported one.

### Why build health exists at all

The guardian gate verifies review happened and the safety gate verifies
approval, but neither verifies the code still compiles, because guardians are
read-only diff analysts and none of them runs a compiler, by charter.

On the origin project a non-compiling line survived roughly ten commits and five
review gates, surfacing only at merge. The author *had* run typecheck after
every change, but filtered to the package being edited rather than the package
containing the file. "Remember to widen the filter" does not fix that. A gate
does.

## `safety-gate.sh`

Wired in this plugin's own `hooks/hooks.json`, invoked via
`bash "${CLAUDE_PLUGIN_ROOT}/hooks/safety-gate.sh"`. That is what makes it
active for everyone who installs the plugin, not something that depends on
any particular project's own `.claude/settings.json` or
`.claude/settings.local.json`.

A per-project `settings.local.json` is machine-local by convention and is
gitignored on most setups (often by a global ignore rule, not the project's
own), so a gate wired there would silently not exist for anyone else. Wiring
the gate in this plugin's own manifest instead removes that risk entirely:
installing the plugin is what turns it on, and every install gets the same
`hooks.json`.

### Why "ask" and not "deny"

`OPERATIONAL_SAFETY.md` does not forbid these actions. It forbids running them
*without explicit approval*, per the authorization pattern at the end of each
category. Those patterns are not all the same length, so read the one for the
category in hand. `permissionDecision: "ask"` maps that doctrine exactly: the
user sees the command plus the category citation and decides.

This also makes false positives cheap. A wrong prompt costs one keystroke; a
missed destructive command costs an incident. The patterns therefore over-match
on purpose.

### What it is not

**Not a sandbox.** Quoted or constructed forms (`$(echo rm) -rf`, shell
aliases, base64-decoded commands) still evade the match. It is an honest-actor
guardrail against *accidental* destructive shapes.

The complementary control is `no-shortcuts-guardian` Group 6, which catches the
same shapes in committed files, including obfuscated reconstructions. One
catches intent at review time; this one catches accidents at execution time.
Neither replaces the other.

### What "categories A, B and F" actually covers

`OPERATIONAL_SAFETY.md` defines 33 numbered items across those three categories.
Saying the gate turns all three into a permission prompt would be an overclaim,
so here is the real split. It is worth stating plainly, because a reader who
assumes 33 of 33 will trust the gate for something it structurally cannot see.

**Gated, 24 of 33.** A1 to A12, B1, B2, B3, B9, B10, B11, F1, F3, F5, F6, F8, F9.

Three of those were added after an outside review pointed at the gap between
what the gate claimed and what it matched, and each one had been reachable in a
way the earlier count did not admit:

| Item | What was walking through |
|---|---|
| **A11** `find -delete` / `find -exec rm` | Bulk deletion with no `rm -rf` anywhere in the command, so the A1/A2 check never saw it. |
| **A12** `DELETE FROM` / `UPDATE` with no `WHERE` | A3 matched `DROP` and `TRUNCATE` only, and an unqualified `DELETE` empties the same table. |
| **B11** turning the gates off | `guardian-verify.sh disable`, `core.hooksPath`, and rewriting `build-health.conf` were all ungated. The gate was pointed at the project and never at itself. |

Two more shapes now match under items that already existed. `git commit -n` is
`--no-verify` in short form and only the long spelling was scanned (B1), and a
leading `+` on a refspec is a force push carrying no flag for A4 to find.

**Structurally out of reach, 6.** B4 (`eslint-disable`), B5 (`@ts-ignore`), B6
(`: any`), B7 (`it.skip`), B8 (`it.only`) and F7 (hand-edited lockfile) are
patterns **inside a file**, not shapes of a shell command. This is a
`PreToolUse` hook on `Bash`, so it never sees them, and no amount of pattern
work here would change that. A guardian reads the diff, which is the correct
layer for a code pattern, and between them they cover all six:
`no-shortcuts-guardian` Group 2 takes B4, B5 and B6, its Group 6.C takes F7, and
`test-coverage-guardian` takes B7 and B8. The two control types are
complementary by design, not redundant.

**Deliberate carve-outs, 3.** Each is a decision with a reason, and each is
listed in the gate's own header too, so the file explains itself.

| Not gated | Why |
|---|---|
| `npm install -g` (F2), `kill -9` (F10) | Routine local tooling; blast radius is the developer's own machine. |
| `rm -rf <node_modules…>` in a **simple** command (F4) | Reinstalling dependencies is routine. The simple-command condition is load-bearing: in a chained command a second destructive segment could otherwise ride the exemption. Tested both ways. |

Plain `git push` is Category D, which this gate does not claim at all. Push
approval is a conversational-process control rather than a command-shape one,
and gating it would prompt on every feature-branch push inside an
already-approved plan.

A project that wants any carve-out gated adds it to the pattern block. That is
the only edit needed.

**Two things the migration gate cannot know.** A9 and F3 match the rollback
shapes the common tools use (`alembic downgrade`, `migration:revert`,
`migrate:rollback`, a bare `down` verb, `--rollback`). A project whose migration
script is named something else entirely will not match, and the gate cannot tell
production from staging, so it asks on either. Both are the over-matching
direction on purpose.

### Fail-closed

A gate that cannot run is not a pass. If the hook crashes before reaching a
decision it exits 2, which blocks the command, and prints why to stderr.

The mechanism is a sentinel variable checked in an `EXIT` trap, not `$?`. On
bash 3.2 (the macOS default and this project's floor), a `set -u` abort hands
the trap `$? == 0`, so `$?` alone would silently fail *open*. The test suite
proves this by breaking `tr`, which the gate uses during normalisation before
any decision is possible.

## Testing

```bash
bash tests/test-safety-gate.sh        # 110 scenarios
bash tests/test-guardian-gate.sh      # 47 scenarios, against real throwaway repos
bash tests/test-build-health-gate.sh  # 18 scenarios
```

Between them: every gated category, both sides of every carve-out boundary,
command normalisation (line continuations, tabs, unspaced pipes), fail-closed
behaviour under fault injection, and the packaging bit below.

The first section of each guardian/build-health suite asserts the gate is
**inert by default**. A fresh repo can make its first commit, and an
unconfigured build-health gate allows everything. That property is the one
that must never regress: if it breaks, every project that installs this plugin
is bricked at commit one.

### The executable bit is load-bearing

Each hook is invoked by path from `hooks/hooks.json`. Without the executable
bit the invocation fails, and `PreToolUse` treats a non-0/2 exit as a
**non-blocking error**, so the gate fails *open*: silently absent.

This actually shipped once, on 2026-07-22, and was caught only by exercising
the gate in a real session. Three defences now: the git mode is `100755`,
`hooks.json` invokes via `bash "<path>"` so the bit is not strictly required,
and every suite asserts the git mode.

**Run it after any edit to the gate.** A gate without a test is a gate nobody
can safely change, which means it will eventually be switched off instead of
fixed.

The suite feeds the hook the exact `PreToolUse` payload shape Claude Code sends,
so a pass means the contract is satisfied. It does not prove the harness has
*loaded* the hook. For that, run a matching command in a real session and
confirm the prompt appears. If it does not, confirm the plugin is installed
and enabled, then start a fresh session: hooks declared in a plugin's
`hooks.json` are read at session start, not hot-reloaded mid-session.

## Maintaining this layer

**Review cadence: every 3–6 months, and after any major model release.**

Check each rule, guardian, and hook for decay. Rules written to compensate for a
limitation that current models no longer have are not neutral. They cost
context, they cause over-triggering, and they train the reader to skim. Removing
a rule that has stopped earning its place is maintenance, not regression.

Record the outcome in the commit message for the review, what was checked,
what changed, and why, so the next review can see what the last one
concluded. This repository has no `docs/decisions/` of its own, that
directory is `project-kit/docs/decisions/`, which a project copies for its own
decision log, not a place to log this plugin's own maintenance.
