#!/usr/bin/env bash
# Proves mapWithLimit's parallelism is real, not just present in the source.
# scoreFixture must actually yield the event loop while an invocation is in
# flight, so several fixtures whose stub invoker sleeps should all finish
# close to one sleep, not N sleeps, once CONCURRENCY covers every fixture.
#
# This copies the real run.mjs and its lib/ dependencies, unmodified, into a
# throwaway directory, alongside a stub invoker that only sleeps and prints a
# verdict, and measures the wall clock of a real `node run.mjs --live` run.
# It does not assert on how invokeLive is implemented, it measures whether
# the CLI actually overlaps work.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
REPO="$PWD"

fails=0
bad() { echo "  FAIL  $*"; fails=$((fails + 1)); }
ok()  { echo "  ok    $*"; }

BASE="$(mktemp -d)"
WORK="$BASE/concurrency-probe"
mkdir -p "$WORK/lib"
cleanup() { rm -rf "$BASE"; }
trap cleanup EXIT INT TERM

cp "$REPO/evals/run.mjs" "$WORK/run.mjs"
cp "$REPO/evals/lib/aggregate.mjs" "$WORK/lib/aggregate.mjs"
cp "$REPO/evals/lib/parse-verdict.mjs" "$WORK/lib/parse-verdict.mjs"

SLEEP_S=0.6
cat > "$WORK/invoke-guardian.sh" <<SH
#!/bin/sh
sleep $SLEEP_S
echo "Guardian: test-guardian"
echo "Status: PASS"
SH
chmod +x "$WORK/invoke-guardian.sh"

N=4
for i in 1 2 3 4; do
  id="$(printf '%03d-concurrency-probe' "$i")"
  mkdir -p "$WORK/fixtures/$id"
  cat > "$WORK/fixtures/$id/case.json" <<JSON
{
  "id": "$id",
  "guardian": "test-guardian",
  "expect": { "status": "PASS", "codes": [] }
}
JSON
done

# --live's default CONCURRENCY is 4, so all 4 fixtures here are eligible to
# run at once. Fully serial would be roughly N * SLEEP_S. Genuinely
# concurrent should land close to one SLEEP_S plus process overhead. The
# ceiling below sits well below the serial figure and well above the
# parallel one, so it only trips on something that looks essentially serial.
start_ms="$(node -e 'console.log(Date.now())')"
out="$(cd "$WORK" && EVAL_RUNS=1 node run.mjs --live 2>&1)"
status=$?
end_ms="$(node -e 'console.log(Date.now())')"
elapsed=$((end_ms - start_ms))
serial_estimate=$(( N * 600 ))
ceiling_ms=1600

if [ "$elapsed" -lt "$ceiling_ms" ]; then
  ok "elapsed ${elapsed}ms is close to one sleep (fully serial would be roughly ${serial_estimate}ms)"
else
  bad "elapsed ${elapsed}ms looks serial, wanted well under ${ceiling_ms}ms"
fi

pass_count="$(echo "$out" | grep -c '^\[PASS \]')"
if [ "$pass_count" -eq "$N" ]; then
  ok "all $N fixtures scored PASS"
else
  bad "expected $N passing fixtures, got $pass_count"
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
  echo "elapsed: ${elapsed}ms"
fi

echo
if [ "$fails" -gt 0 ]; then echo "FAILED ($fails)"; exit 1; fi
echo "PASSED"
