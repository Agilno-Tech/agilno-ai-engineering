#!/usr/bin/env bash
# freshness-gate.sh. Refuse a push that edits a measured guardian without a
# fresh passing live eval in the same push.
#
# The check is git-native rather than based on file modification times. Git
# does not record mtimes, so a timestamp comparison would pass or fail
# depending on the order a fresh clone happened to write files, which is a coin
# toss rather than a gate.
#
# This is a forgetting-guard, not a security control. It exists so a score on
# record cannot silently describe a guardian that no longer exists. It does
# not stop a determined person: anyone willing to hand-write a scoreboard line
# that satisfies the grep below could push with --no-verify instead, which is
# one flag and leaves no trace in the scoreboard at all.
#
# Usage: freshness-gate.sh <base-ref> <head-ref>
set -uo pipefail

BASE="${1:?base ref required}"
HEAD_REF="${2:?head ref required}"

MEASURED="agents/security-guardian.md agents/no-shortcuts-guardian.md agents/test-coverage-guardian.md"

changed="$(git diff --name-only "$BASE" "$HEAD_REF" -- $MEASURED)"
[ -z "$changed" ] && exit 0

# Lines added to the scoreboard in this same range. Both markers must sit on
# the SAME added line, a single real recorded run, rather than being satisfied
# by two different added lines between them, for example a live INCONCLUSIVE
# record plus an unrelated self-test PASS record.
added="$(git diff "$BASE" "$HEAD_REF" -- evals/scores.jsonl | grep '^+' | grep -v '^+++')"

satisfied=""
while IFS= read -r line; do
  [ -z "$line" ] && continue
  if echo "$line" | grep -q '"mode":"live"' && echo "$line" | grep -q '"outcome":"PASS"'; then
    satisfied=1
    break
  fi
done <<< "$added"

[ -n "$satisfied" ] && exit 0

echo "push refused. You changed a measured guardian:"
printf '  %s\n' $changed
echo
echo "The eval suite measures these three guardians, so a change to one of them"
echo "needs a fresh passing live run in the same push."
echo
echo "  node evals/run.mjs --live"
echo
echo "That costs real model calls. If the change is genuinely cosmetic, say so"
echo "in the commit message and use --no-verify, and own that call."
exit 1
