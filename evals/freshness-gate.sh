#!/usr/bin/env bash
# freshness-gate.sh. Refuse a push that edits a measured guardian unless this
# machine already holds a passing live score for those guardians as they
# currently stand.
#
# The question the gate asks is deliberately narrow: has THIS machine scored
# the guardian in the shape it is about to be pushed in. It answers that by
# reading the local working-tree scoreboard, taking the newest passing live
# record, and asking git whether any measured guardian has changed between the
# commit that record was taken at and the ref being pushed.
#
# It reads the working tree rather than the push diff because evals/scores.jsonl
# is git-ignored. A scoreboard is per machine: it says what this laptop has
# actually paid model calls to measure, and it carries real model output, so it
# is not repository content. An ignored file can never appear in a push diff, so
# a gate that looked there would refuse every guardian edit forever, including
# its own fix.
#
# The comparison is git-native rather than based on file modification times.
# Git does not record mtimes, so a timestamp comparison would pass or fail
# depending on the order a fresh clone happened to write files, which is a coin
# toss rather than a gate.
#
# This is a forgetting-guard, not a security control. It exists so a score on
# record cannot silently describe a guardian that no longer exists. It does not
# stop a determined person: anyone willing to hand-write a scoreboard line that
# satisfies the grep below could push with --no-verify instead, which is one
# flag and leaves no trace in the scoreboard at all.
#
# Usage: freshness-gate.sh <base-ref> <head-ref>
set -uo pipefail

BASE="${1:?base ref required}"
HEAD_REF="${2:?head ref required}"

MEASURED="agents/security-guardian.md agents/no-shortcuts-guardian.md agents/test-coverage-guardian.md agents/scope-creep-guardian.md"

# git diff is checked for failure, not just for output. A ref this repository
# does not have makes it exit non-zero with empty stdout, which reads exactly
# like "no measured guardian changed" and would wave the push through. That is
# reachable in ordinary use: git hands the hook the sha the REMOTE currently
# holds, and on a shared branch somebody else may have pushed commits this
# clone has never fetched.
if ! changed="$(git diff --name-only "$BASE" "$HEAD_REF" -- $MEASURED)"; then
  echo "push refused. git could not compare $BASE with $HEAD_REF." >&2
  echo "Fetch first, or check the refs. A comparison that did not run is not a pass." >&2
  exit 1
fi
[ -z "$changed" ] && exit 0

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
[ -n "$REPO_ROOT" ] || REPO_ROOT="."
SCORES="$REPO_ROOT/evals/scores.jsonl"

refuse() {
  echo "push refused. You changed a measured guardian:"
  printf '  %s\n' $changed
  echo
  echo "$1"
  echo
  echo "The eval suite measures these four guardians, so a change to one of"
  echo "them needs a passing live run on this machine that covers the guardian"
  echo "as it now stands."
  echo
  echo "  node evals/run.mjs --live"
  echo
  echo "That costs real model calls. If the change is genuinely cosmetic, say so"
  echo "in the commit message and use --no-verify, and own that call."
  exit 1
}

[ -f "$SCORES" ] || refuse "There is no scoreboard at evals/scores.jsonl on this machine."

# The newest record that is both live and passing. Both markers must sit on the
# SAME line, a single real recorded run, rather than being satisfied by two
# different lines between them, for example a live INCONCLUSIVE record plus an
# unrelated self-test PASS record.
record="$(grep '"mode":"live"' "$SCORES" | grep '"outcome":"PASS"' | tail -n 1)"
[ -n "$record" ] || refuse "The scoreboard holds no passing live run."

scored_commit="$(printf '%s' "$record" | sed -n 's/.*"commit":"\([^"]*\)".*/\1/p')"
[ -n "$scored_commit" ] || refuse "The newest passing live record carries no commit field, so there is nothing to compare against."

if ! git rev-parse --verify --quiet "${scored_commit}^{commit}" >/dev/null 2>&1; then
  refuse "The newest passing live run was recorded at commit $scored_commit, which is not in this repository's history. A rebase or an amend rewrites shas, so a score taken before one no longer points at anything."
fi

if ! drift="$(git diff --name-only "$scored_commit" "$HEAD_REF" -- $MEASURED)"; then
  refuse "git could not compare the scored commit $scored_commit with $HEAD_REF."
fi
[ -z "$drift" ] && exit 0

echo "push refused. Measured guardians have changed since the last passing live run."
echo
echo "Last passing live run: $scored_commit"
echo "Changed since then:"
printf '  %s\n' $drift
echo
echo "The score on record describes a guardian that is no longer the one you are"
echo "pushing, so it proves nothing about it."
echo
echo "  node evals/run.mjs --live"
echo
echo "That costs real model calls. If the change is genuinely cosmetic, say so"
echo "in the commit message and use --no-verify, and own that call."
exit 1
