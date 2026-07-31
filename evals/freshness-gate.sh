#!/usr/bin/env bash
# freshness-gate.sh. Refuse a push that edits a measured guardian without a
# fresh passing live eval in the same push.
#
# The check is git-native rather than based on file modification times. Git
# does not record mtimes, so a timestamp comparison would pass or fail
# depending on the order a fresh clone happened to write files, which is a coin
# toss rather than a gate.
#
# Usage: freshness-gate.sh <base-ref> <head-ref>
set -uo pipefail

BASE="${1:?base ref required}"
HEAD_REF="${2:?head ref required}"

MEASURED="agents/security-guardian.md agents/no-shortcuts-guardian.md agents/test-coverage-guardian.md"

changed="$(git diff --name-only "$BASE" "$HEAD_REF" -- $MEASURED)"
[ -z "$changed" ] && exit 0

# Lines added to the scoreboard in this same range.
added="$(git diff "$BASE" "$HEAD_REF" -- evals/scores.jsonl | grep '^+' | grep -v '^+++')"

if echo "$added" | grep -q '"mode":"live"' && echo "$added" | grep -q '"outcome":"PASS"'; then
  exit 0
fi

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
