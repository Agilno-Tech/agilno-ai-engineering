# Security Policy

This file is about **this repository**, the Agilno AI Engineering plugin. It is
not the policy a project gets. `project-kit/SECURITY.md` is that one, and it is
a template a project fills in for its own product.

## What this set is, for threat-modelling purposes

Prompts, agent definitions, and three shell hooks. There is no service here, no
database, and nothing that receives network input. The realistic attack surface
is small and specific:

- **The three hooks in `hooks/`** run on the developer's machine, on every
  matching `Bash` tool call, and they read the proposed command from stdin.
- **The agent and skill files** are instructions a model reads. Their failure
  mode is a gate that lets something through, not code execution.

## What we consider a vulnerability

- A hook that can be made to **fail open**: crash, time out, or return "allow"
  on a command it should have stopped. The gates are written fail-closed on
  purpose, so a path around that is a real finding.
- A hook that executes attacker-influenced content instead of matching it.
- A guardian whose verdict contract can be **forged**, so a working agent
  produces a passing verdict for a diff no one reviewed.
- Anything in the set that causes a secret to be written, logged, or committed.
- Anything that makes `tests/verify-set.sh` report clean while a client
  identifier is actually present.

## What is already known and is not a vulnerability

Reporting these is welcome as a conversation, but they are documented limits
rather than findings:

- **The safety gate is not a sandbox.** Quoted or constructed forms
  (`$(echo rm) -rf`, aliases, base64) evade the match by design. It is an
  honest-actor guardrail against accidental destructive shapes. This is stated
  in the gate's own header and in `docs/enforcement-layer.md`.
- **A harness SIGTERM makes `build-health-gate.sh` fail open.** The trap is
  EXIT-only, so a timeout discards the exit 2. Documented in the gate's header.
- **`build-health-gate.sh` runs its config as shell, and that config is a repo
  file.** `.claude/hooks/build-health.conf` holds one shell command per line and
  the gate evaluates each one. It is trusted input, on purpose, because its whole
  job is to run the project's own build commands and no useful subset of shell
  survives being locked down. The consequence is worth stating plainly: clone a
  repository that carries a config, make one commit with this plugin installed,
  and whatever that file contains executes. Read a config before you inherit it,
  the same way you would read a `Makefile` or a `package.json` script. This is
  stated in the gate's own header and in `docs/enforcement-layer.md`.
- **Half of the operational-safety categories are out of a Bash hook's reach.**
  Six of the thirty A/B/F items are patterns inside a file, which a `PreToolUse`
  hook on `Bash` cannot see. Guardians cover them instead. The full split is in
  `docs/enforcement-layer.md`.
- **Only some checks are always on.** `docs/enforcement-layer.md` states which,
  and which wait for a project to configure them.

## Reporting

Use **GitHub's private vulnerability reporting** on this repository, under the
Security tab. It needs no email address and it keeps the report private until a
fix exists.

Please do not open a public issue for a security report, and please give us a
chance to fix it before disclosing.

There is no bug bounty. We will credit you in the release notes unless you would
rather we did not.

## Response

Best effort, by people who also deliver client work. Expect acknowledgement in a
few working days rather than hours. If a report shows a gate failing open, that
is the class we treat as urgent, because a gate reporting approval it did not
earn is worse than having no gate.

## Licence

Apache-2.0. See `LICENSE` and `NOTICE`.
