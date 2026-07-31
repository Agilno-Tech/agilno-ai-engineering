## What broke

What went wrong that this change fixes. A real case, not a hypothetical one.

If nothing broke and this is a genuine improvement, say that instead and explain
what it buys. "This could theoretically happen" is the weakest case for adding
another thing an agent has to read, and it is the most common reason a change
here is refused.

## What this changes

The files, and in one line each, why.

## Verification

Paste the output. A claim that the gates pass is not the same as the gates
passing.

```
$ ./tests/verify-set.sh

```

If this touches a gate, its suite too:

```
$ bash tests/test-<name>-gate.sh

```

If this touches a guardian, say which of its findings you reproduced, and how.

## Checklist

- [ ] `./tests/verify-set.sh` passes, output pasted above
- [ ] If a gate changed, its suite ran and the output is pasted above
- [ ] Read `CLAUDE.md` at the root, and this change holds its rules
- [ ] No template placeholders, no long dash in `README.md`, `CLAUDE.md` or `docs/*.md`
- [ ] No client name, internal identifier or private path, in content, in a file name, or in a commit message
- [ ] Naming holds: everything in `agents/` ends in `-guardian`, nothing in `skills/` carries a type suffix
- [ ] Nothing added that no-ops by default. A check that silently does nothing reads like approval

## Authoring

Say how this was produced. Both answers are fine, an unanswered one is not,
because work reasoned from documentation is weighed differently from work
grounded in a real session.

- Written by hand, no agent: **yes / no**
- If an agent was involved: model, harness and version, and which plugins were installed
- A human read the complete diff before this was opened: **yes / no**

## Existing work

Searched open and closed pull requests for this problem. What turned up, and if
something related was closed before, what is different this time.
