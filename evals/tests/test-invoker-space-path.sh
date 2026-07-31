#!/usr/bin/env bash
# Proves run.mjs can spawn its default invoker from a checkout path that
# contains a space, which is ordinary on macOS and inside synced folders,
# and proves the other half of the dispatch still works too: a multi-word
# EVAL_GUARDIAN_CMD must keep going through a shell.
#
# run.mjs resolves the default invoker from its own location
# (HERE/invoke-guardian.sh). Run through `sh -c "$INVOKER"`, a shell command
# string is word-split on whitespace, so the moment that path contained a
# space the whole live path died with something like
# "sh: /Users/.../AI: No such file or directory", an error that names a
# fragment of a path and points nowhere near the real cause. The fix that
# spawns the default path directly must not, in turn, break
# EVAL_GUARDIAN_CMD, which is a real shell command string that may be
# multi-word or carry a pipe.
#
# This copies the real run.mjs and its lib/ dependencies, unmodified, into a
# throwaway directory whose own path contains a space, alongside a trivial
# stand-in invoker, and runs the real CLI end to end. It does not assert on
# how invokeLive spawns its child process, it proves the child process
# actually runs.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
REPO="$PWD"

fails=0
bad() { echo "  FAIL  $*"; fails=$((fails + 1)); }
ok()  { echo "  ok    $*"; }

BASE="$(mktemp -d)"
WORK="$BASE/eval space probe"
mkdir -p "$WORK/lib" "$WORK/fixtures/001-space-probe"
cleanup() { rm -rf "$BASE"; }
trap cleanup EXIT INT TERM

cp "$REPO/evals/run.mjs" "$WORK/run.mjs"
cp "$REPO/evals/lib/aggregate.mjs" "$WORK/lib/aggregate.mjs"
cp "$REPO/evals/lib/parse-verdict.mjs" "$WORK/lib/parse-verdict.mjs"

# A trivial stand-in for invoke-guardian.sh. It ignores EVAL_FIXTURE_DIR
# entirely and always returns a matching PASS verdict, because the only
# thing under test here is whether run.mjs can reach and execute the file
# beside itself, not what invoke-guardian.sh does with a fixture.
cat > "$WORK/invoke-guardian.sh" <<'SH'
#!/bin/sh
echo "Guardian: test-guardian"
echo "Status: PASS"
SH
chmod +x "$WORK/invoke-guardian.sh"

cat > "$WORK/fixtures/001-space-probe/case.json" <<'JSON'
{
  "id": "001-space-probe",
  "guardian": "test-guardian",
  "expect": { "status": "PASS", "codes": [] }
}
JSON

out="$(cd "$WORK" && EVAL_RUNS=1 node run.mjs --live 2>&1)"
status=$?

if echo "$out" | grep -qi "no such file or directory"; then
  bad "invoker path was word-split by sh -c (the old, broken form)"
else
  ok "default invoker path survived spawn, no word-splitting"
fi

if echo "$out" | grep -q '^\[PASS \] 001-space-probe'; then
  ok "invoker actually ran and the fixture scored PASS"
else
  bad "fixture did not score PASS, the invoker likely never ran"
fi

if [ "$status" -eq 0 ]; then
  ok "run.mjs exited 0"
else
  bad "run.mjs exited $status, wanted 0"
fi

# The other half of the dispatch. EVAL_GUARDIAN_CMD is a real shell command
# string and may be multi-word or carry a pipe, so it must not be spawned as
# a literal executable name the way the default path now is.
cmd_out="$(cd "$WORK" && EVAL_RUNS=1 \
  EVAL_GUARDIAN_CMD='printf "Guardian: test-guardian\nStatus: PASS\n" | cat' \
  node run.mjs --live 2>&1)"
cmd_status=$?

if echo "$cmd_out" | grep -q '^\[PASS \] 001-space-probe'; then
  ok "a multi-word EVAL_GUARDIAN_CMD with a pipe still scores"
else
  bad "a multi-word EVAL_GUARDIAN_CMD did not run through a shell"
fi

if [ "$cmd_status" -eq 0 ]; then
  ok "run.mjs exited 0 for the EVAL_GUARDIAN_CMD case"
else
  bad "run.mjs exited $cmd_status for the EVAL_GUARDIAN_CMD case, wanted 0"
fi

if [ "$fails" -gt 0 ]; then
  echo
  echo "--- run.mjs output (default invoker) ---"
  echo "$out"
  echo "--- run.mjs output (EVAL_GUARDIAN_CMD) ---"
  echo "$cmd_out"
fi

echo
if [ "$fails" -gt 0 ]; then echo "FAILED ($fails)"; exit 1; fi
echo "PASSED"
