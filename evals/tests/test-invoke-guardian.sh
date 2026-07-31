#!/usr/bin/env bash
# Proves the invoker's isolation without spending a model call. Everything
# asserted here is what makes a verdict meaningful. The guardian must see a
# filled-in project contract, an env allowlist, and a real staged diff, and it
# must never see this repository's own CLAUDE.md.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1

fails=0
bad() { echo "  FAIL  $*"; fails=$((fails + 1)); }
ok()  { echo "  ok    $*"; }

FX=evals/fixtures/001-missed-ownership-filter

out="$(EVAL_DRY_RUN=1 \
      EVAL_FIXTURE_DIR="$PWD/$FX" \
      EVAL_GUARDIAN=security-guardian \
      bash evals/invoke-guardian.sh 2>&1)" || bad "dry run exited non-zero"

echo "$out" | grep -q "^workdir: /" || bad "dry run does not report a workdir"

# The staged diff must be real and must contain the changed file.
echo "$out" | grep -q "^staged: .*orders.controller.ts" \
  || bad "staged diff does not mention the changed controller"

# The contract in the workdir must be the fixture project contract, not ours.
echo "$out" | grep -q "^contract: Orders API" \
  || bad "workdir contract is not the fixture project contract"

echo "$out" | grep -q "^envfile: present" || bad "no .env.example placed in the workdir"

echo "$out" | grep -qE "^model: [a-z0-9.-]+$" || bad "dry run does not report the model"

# A dry run must not leave anything behind.
leaked="$(echo "$out" | sed -n 's/^workdir: //p')"
if [ -n "$leaked" ] && [ -d "$leaked" ]; then
  bad "workdir $leaked survived the run"
else
  ok "workdir cleaned up"
fi

# A missing guardian name must fail loudly rather than run something arbitrary.
if EVAL_DRY_RUN=1 EVAL_FIXTURE_DIR="$PWD/$FX" bash evals/invoke-guardian.sh >/dev/null 2>&1; then
  bad "invoker accepted a missing EVAL_GUARDIAN"
else
  ok "missing EVAL_GUARDIAN rejected"
fi

echo
if [ "$fails" -gt 0 ]; then echo "FAILED ($fails)"; exit 1; fi
echo "PASSED"
