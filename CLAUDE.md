# Agilno AI Engineering, working on this repository

> This file governs work **on this set**. It is not the contract a project gets.
> Read the next section before anything else, because the name is overloaded.

## The name collision, read this first

`CLAUDE.md` means two different documents around here, and confusing them is
the single easiest mistake to make in this repository.

| File | Governs | Loaded when |
|---|---|---|
| **This file**, at the root | how this repository is built and changed | you are working in this repository |
| **`project-kit/AGENT-CONTRACT.md`** | how an agent behaves inside a delivery project | never here. A project copies it to its own root **as `CLAUDE.md`** |

The contract carries a name that is not `CLAUDE.md` for exactly one reason:
Claude Code loads `CLAUDE.md` automatically, and a behavioural contract written
for somebody else's project must not govern this one. `project-kit/README.md`
holds the copy table that renames it on the way in.

## What this is

A Claude Code plugin. The repository **is** the plugin, the manifests sit at
the root, and it is installed rather than cloned:

```
/plugin marketplace add agilno-tech/agilno-ai-engineering
/plugin install agilno@agilno-ai-engineering
```

Nothing here is generated, filled in, or initialized. There is no template
engine and no init step, by decision. Everything either runs on install or is
a document a human copies and edits by hand.

## Layout

| Directory | Holds | Notes |
|---|---|---|
| `skills/` | 34 skills, flat, one directory each | `SKILL.md` plus any helper `.md` beside it. No thematic subfolders. Routing happens at runtime through the frontmatter description |
| `agents/` | 8 guardians | read-only review gates, every one returns a verdict and none writes code |
| `hooks/` | 3 gates plus `hooks.json` | wired through `${CLAUDE_PLUGIN_ROOT}`, so they travel with the install and work in any repository |
| `scripts/` | `guardian-verify.sh` | the guardian-pass marker, opt-in |
| `tests/` | one suite per gate, plus `verify-set.sh` | the proof the gates actually fire |
| `evals/` | the guardian regression suite | sixteen fixtures across four guardians, eight must-fail and eight must-pass, a fail-closed verdict parser, and a live invoker. Four guardians are named as unmeasured rather than left silent |
| `project-kit/` | the copyable project scaffolding | not plugin material. A leaf that a project copies, referenced by no skill, guardian or hook |
| `docs/` | the enforcement layer, guardians, orchestration matrix, hardened tier, operating manual | what is a hard guarantee and what is prose you are asked to honour |

## The gate you cannot skip

`tests/verify-set.sh` is the deterministic gate for this repository, and
`.githooks/pre-push` refuses any push it does not pass. Run it before you think
you are finished, not after:

```bash
./tests/verify-set.sh
```

**On a fresh clone, wire the hook first.** Git does not read `.githooks`. It
reads `.git/hooks`, and `.git/` is not tracked, so until somebody points git at
the tracked directory the pre-push gate is a file nobody runs. One command does
it, and it is safe to run again:

```bash
bash scripts/bootstrap.sh
```

That sets `core.hooksPath` to `.githooks`, makes sure the hooks are executable,
and runs the gate once so you find out now rather than on your first push.
Nothing else in the repository depends on it, which is exactly why it is easy to
skip and worth saying out loud. `.github/workflows/verify.yml` runs the same
checks on every push and pull request, so the wiring is a local convenience
rather than the only line of defence.

It asserts, in order: no template placeholders anywhere, no forbidden client
identifier in content, in a path, in commit author metadata **or anywhere in
committed history**, no long dash in the documentation a person reads, every
pointer inside the kit resolves, no reference to a private source repository's
internals, the directory and manifest structure, 34 skills with matching
frontmatter, 8 correctly named guardians, 3 gates each with a test, and that
every test file is named both in the CI workflow and in the pre-push hook, so a
suite cannot sit there with nothing running it.

Two things about it are deliberate and look like bugs until you know why.

**The forbidden-term list is not in this repository.** It lives at
`tests/forbidden-terms.local`, which is git-ignored, because a list of client
names with their internal identifiers is exactly the material the gate exists
to keep out of a public repository.

If that file is absent the gate falls back to `tests/forbidden-terms.example`
and says so loudly on every run, naming which list it used and how many terms
it read. It is never a quiet pass. The fallback exists because a contributor
cloning this repository has no local list, and failing outright there would
mean nobody outside Agilno can pass the repository's own gate or push at all.
To point at a list somewhere else, set `FORBIDDEN_TERMS_FILE`. CI does that
explicitly rather than relying on the fallback.

**The script scans itself and must pass.** So it may not contain a literal
specimen of anything it hunts for. If you add a check, describe the pattern,
do not paste an example of it.

## Hard rules for changing this repository

### 1. Change a gate, run its suite
```bash
bash tests/test-safety-gate.sh        # 144 scenarios
bash tests/test-guardian-gate.sh      # 54 scenarios, against real throwaway repos
bash tests/test-build-health-gate.sh  # 18 scenarios
```
`.githooks/pre-push` runs all three for you, along with every other
deterministic suite, so forgetting one is caught before the push rather than by
CI afterwards. Running them by hand while you work is still faster than finding
out at push time.
A gate without a passing test is a gate nobody can safely change, which means
it eventually gets switched off instead of fixed. The first section of the
guardian and build-health suites asserts the gate is **inert by default**. That
property must never regress, because if it breaks, every project that installs
this plugin is bricked at commit one.

### 2. Never claim a gate works without running it
The suites feed the hook the exact `PreToolUse` payload Claude Code sends, so a
pass means the contract is satisfied. It does not prove the harness has
**loaded** the hook. For that, run a matching command in a real session.

### 3. Naming is a contract, not decoration
- Everything in `agents/` ends in `-guardian`. The suffix says this thing can
  block you.
- Nothing in `skills/` carries a type suffix, and above all not `-agent`. In
  Claude Code an agent is a subagent in `agents/`, so an `-agent` skill name is
  not merely inconsistent, it is wrong about what the thing is.
- A skill is named for the work, not for its layer. The layer belongs in the
  frontmatter description, which is what the harness reads when it routes.
- A skill's `name:` must match its directory. The gate checks this.
- Hook scripts end in `-gate.sh`.

### 4. No paste-and-fill prompt templates in a skill
A skill has no blank to fill. The task arrives in the conversation. A
`## Prompt template` heading or a `[DESCRIBE ...]` slot is a leftover from a
delivery mechanism that is gone, and the gate fails on both.

### 5. No skill may refuse to run on an unrecognised git host
Detecting a host in order to choose a command is correct. Exiting because the
remote is not one specific forge is not, and it breaks the set on arrival for
everyone using a different one. An unknown host degrades to instructions.

### 6. House voice
No long dash in `README.md`, in this file, or in `docs/*.md`. The scope is
deliberately narrow. Agent-facing prompt files keep their source punctuation
until a later pass, because rewriting roughly 1800 instances inside working
review gates buys style at the cost of risk. Widen that scope on purpose, never
quietly.

### 7. Surgical changes
Edit only what the task needs. Do not refactor, rename or improve surrounding
code on the way past. If you see something unrelated that needs fixing, say so,
do not fix it.

### 8. Three layers that must not be merged
Guardians, workflow skills and reviewers overlap on subject and are not
interchangeable. A guardian is deterministic and blocking. A reviewer is
open-ended, so an audit finds more than what somebody already wrote a rule for.
A workflow skill is invocable and sequenced. Collapsing any two breaks all
three. `skills/security-review/SKILL.md` states this distinction in its own
words and is the reference.

## What this repository is not

- **Not a starter kit.** Nothing is cloned, initialized or filled in.
- **Not a project.** It has no `docs/decisions/` of its own. That directory is
  `project-kit/docs/decisions/`, which a project copies for its own decision
  log. Record maintenance reasoning in the commit message instead.
- **Not a home for vendored third-party code.** Dependencies are declared and
  linked, never copied in.

## Where to read what

- **Enforcement layer**, what is a hard guarantee and what is a request:
  `docs/enforcement-layer.md`.
- **The guardians**, verdict format, tiers, conflict resolution:
  `docs/guardians.md`.
- **Orchestration matrix**, which guardian is required at which gate:
  `docs/orchestration-matrix.md`.
- **Hardened tier**, HMAC anchors and spoof resistance for zero-tolerance
  projects: `docs/hardened-tier.md`. There is no switch, a project adopts it by
  following the document.
- **Agent operating manual**, craft as distinct from rules. Long-horizon state,
  not writing to the coverage metric, verifying before claiming done:
  `docs/agent-operating-manual.md`.
- **The copyable scaffolding**, and what a project fills in:
  `project-kit/README.md`.
- **The guardian regression suite**, what it measures and what it does not:
  `evals/README.md`.

## Prerequisites

Both are optional, both are public, and both degrade with a warning rather than
silently. Naming them is deliberate. A declared dependency is a receipt, not a
seam.

- **superpowers** for brainstorming, writing plans, executing plans and TDD. If
  absent, follow the same phases by hand.
- **Codex** for review passes two and three. Pass three is adversarial and runs
  on a different vendor's model, because a reviewer built by the same lab that
  wrote the code has a correlated blind spot. If absent, those passes become
  recommended and are skipped **with a warning**, never silently.

## Contributing

The `## Contributing` section of `README.md` is the front door for a change
from outside. Apache-2.0, so a contribution is under the same licence unless
stated otherwise.
