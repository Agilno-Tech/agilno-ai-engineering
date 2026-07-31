---
name: debugging
description: "Use when investigating a production error, unexpected behavior, or failing test by narrowing from symptom to root cause."
---

# Skill: Debugging & Root Cause Analysis

## When to use

A production error, unexpected behavior, or failing test needs its root
cause narrowed down from the symptom.

## Method

Take whatever's in the conversation, error logs, stack traces, a user
report, failing test output, and perform structured root cause analysis.
Establish from context, or ask only for what's missing: the
service/component affected, the environment (dev/staging/production), when
it started (timestamp, deployment, or change that may have triggered it),
and what's already been tried.

## Output

- **Symptom summary**: what is observed
- **Hypotheses**: ranked list of likely causes (most probable first)
- **Investigation steps**: specific commands, queries, or checks to confirm each hypothesis
- **Root cause**: confirmed or best-guess cause with evidence
- **Fix recommendation**: proposed solution with code or config changes
- **Prevention**: how to avoid recurrence (tests, alerts, guards)
