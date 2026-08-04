# Agilno AI Engineering

Governed AI engineering for web product delivery. Fail-closed review gates,
operational safety gates, an audit system with twelve dimensions, and the
stage-by-stage delivery skills behind them.

This is the set Agilno builds web products with. It is published so the claims
are checkable.

## Install

```
/plugin marketplace add agilno-tech/agilno-ai-engineering
/plugin install agilno@agilno-ai-engineering
```

## What is in here

| Directory | What it holds |
|---|---|
| `agents/` | 8 fail-closed review gates. Every one is read-only and returns a verdict |
| `hooks/` | 3 operational gates. Two are always on, build health waits for configuration |
| `skills/` | 34 skills. 12 audit dimension reviewers, the audit orchestrator, the delivery workflow, craft and stacks |
| `evals/` | The guardian regression suite. Sixteen fixtures across four guardians, eight must-fail and eight must-pass, a fail-closed verdict parser, a live invoker and a scoreboard |
| `project-kit/` | Copyable project scaffolding, the contract and the conventions |
| `docs/` | What is a hard guarantee and what is a request, how the gates order themselves, and the hardened tier |

## What is deliberately not here

- **A measured verdict on all eight guardians, and a trend.** `evals/` invokes
  real guardians now, against sixteen frozen fixtures with five replays each,
  so the layer is measured rather than asserted. Four of the eight are covered
  and the other four are not. One machine on one day is a reading rather than a
  trend, which is why `scores.jsonl` stays git-ignored. An early reading that
  the guardians flag clean code did not survive being investigated, and every
  cause turned out to be somewhere else, so read `evals/README.md` before
  quoting anything from a run.
- **A GitLab instance this has run against.** The GitLab paths in the pull
  request skills are written from GitLab's documented API and have not been
  run against a live GitLab instance here. Bitbucket is what this set runs on
  daily, and GitHub is exercised on this repository's own remote.
- **A design standard.** The `design` and `apply-design` skills cover the
  workflow. Nothing here defines what good looks like.
- **React Native end-to-end testing.** `e2e-testing` is Playwright, which does
  not drive native mobile at all. We have not run Maestro, Detox or Appium on a
  real project, and this set does not ship skills for work we have not done.
- **Operations and maintenance.** This set is about delivering a system, not
  running one.

## Dependencies

Both are optional and both degrade with a warning rather than silently. Neither
is vendored here, they are installed separately, so nothing of theirs ships in
this repository and no attribution of theirs travels with it.

- [superpowers](https://github.com/obra/superpowers) (MIT) for brainstorming, plans and TDD.
- [Codex](https://github.com/openai/codex-plugin-cc) (Apache-2.0) for review passes two and
  three. Pass three is adversarial and runs on a different vendor's model,
  because a reviewer from the same lab that wrote the code has a correlated
  blind spot.

## Contributing

Pull requests are welcome and they are reviewed by people, not merged on sight.

**First, on a fresh clone.** Run `bash scripts/bootstrap.sh`. Git reads its
hooks from `.git/hooks`, which is not tracked, so the pre-push gate in
`.githooks/` does nothing until you point `core.hooksPath` at it. The script
does that, checks the hooks are executable, and runs the gate once.

**Before you open a PR.** Run `./tests/verify-set.sh`. It blocks every push and
it will refuse yours for reasons that are faster to fix than to argue with. The
same hook then runs every deterministic suite in the repository, the ones CI
runs, so a suite you broke stops the push instead of turning the pull request
red. If you touched a gate, put its suite output in the PR.
`CLAUDE.md` at the root has the full list of rules a change here has to hold.

You will see a `WARN` about `tests/forbidden-terms.local`. That is expected and
correct. The real list of client identifiers is deliberately not published, so
outside Agilno the gate scans against `tests/forbidden-terms.example` instead
and tells you which list it used. Everything else runs the same way it does for
us. The same checks run in `.github/workflows/verify.yml` on every push and pull
request, so a green CI run is the answer to "did I break a gate".

**What gets reviewed.** Whether the change is real. A skill or a gate earns its
place by catching something that actually went wrong, so tell us what broke.
"This could theoretically happen" is the weakest possible case for adding
another thing an agent has to read.

**What will be refused.**

- A skill for work we have not done. This set does not claim capability it
  cannot demonstrate, which is why React Native end-to-end testing is named as
  a gap above rather than filled with something unverified.
- Vendored third-party code. Dependencies get declared and linked.
- A gate that no-ops by default. A check that silently does nothing is worse
  than no check, because the output still reads like approval.
- Project-specific or personal configuration.
- A change to a gate with no test run to show for it.

## Licence

Apache-2.0. See `LICENSE` and `NOTICE`. A contribution submitted for inclusion
is under the same licence unless you state otherwise, which is Apache-2.0
section 5 and is why there is no separate contributor agreement to sign.
