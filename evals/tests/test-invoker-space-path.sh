#!/usr/bin/env bash
# Proves run.mjs can spawn its default invoker when the repository itself is
# checked out under a path that contains a space, which is exactly the path
# this repository lives at right now.
#
# run.mjs resolves the default invoker from its own location
# (HERE/invoke-guardian.sh) and previously ran it via `sh -c "$INVOKER"`. A
# shell command string is word-split on whitespace, so the moment that path
# contained a space the whole live path died with something like
# "sh: /Users/.../AI: No such file or directory", an error that names a
# fragment of a path and points nowhere near the real cause.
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

if [ "$fails" -gt 0 ]; then
  echo
  echo "--- run.mjs output ---"
  echo "$out"
fi

echo
if [ "$fails" -gt 0 ]; then echo "FAILED ($fails)"; exit 1; fi
echo "PASSED"
