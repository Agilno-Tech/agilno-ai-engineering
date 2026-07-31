#!/usr/bin/env bash
# The freshness gate must fire when a measured guardian changes without a fresh
# live score, and must stay inert otherwise. Inertness is the property that
# matters most. A gate that fires on unrelated pushes gets bypassed with
# --no-verify within a week, and then it protects nothing.
set -uo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

fails=0
bad() { echo "  FAIL  $*"; fails=$((fails + 1)); }
ok()  { echo "  ok    $*"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

BASE=""
setup() {
  rm -rf "$TMP/r"; mkdir -p "$TMP/r/agents" "$TMP/r/evals"
  cd "$TMP/r"
  git init -q
  cp "$REPO/evals/freshness-gate.sh" evals/
  echo "guardian" > agents/security-guardian.md
  echo "guardian" > agents/no-shortcuts-guardian.md
  echo "other"    > agents/scope-creep-guardian.md
  : > evals/scores.jsonl
  echo "readme" > README.md
  git add -A
  git -c user.email=t@t -c user.name=t commit -qm base
  BASE="$(git rev-parse HEAD)"
}

commit_all() {
  git add -A
  git -c user.email=t@t -c user.name=t commit -qm "$1"
}

# 1. an unrelated change must pass
setup
echo "more" >> README.md
commit_all docs
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  ok "inert on an unrelated change"
else
  bad "fired on a change that touches no measured guardian"
fi

# 2. a measured guardian changed with no new score must fail
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "let a guardian change through with no live score"
else
  ok "blocks a guardian change with no live score"
fi

# 3. a measured guardian changed together with a passing live score must pass
setup
echo "edited" >> agents/security-guardian.md
echo '{"mode":"live","outcome":"PASS","total":12}' >> evals/scores.jsonl
commit_all "edit plus score"
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  ok "accepts a guardian change with a passing live score"
else
  bad "rejected a guardian change that carried a passing live score"
fi

# 4. a self-test score must not satisfy the gate
setup
echo "edited" >> agents/security-guardian.md
echo '{"mode":"self-test","outcome":"PASS","total":12}' >> evals/scores.jsonl
commit_all "edit plus self-test"
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "accepted a self-test score, which calls no guardian at all"
else
  ok "rejects a self-test score"
fi

# 5. a failing live score must not satisfy the gate
setup
echo "edited" >> agents/security-guardian.md
echo '{"mode":"live","outcome":"FAILED","total":12}' >> evals/scores.jsonl
commit_all "edit plus failing score"
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "accepted a failing live score"
else
  ok "rejects a failing live score"
fi

# 6. an unmeasured guardian is not gated, and says so honestly
setup
echo "edited" >> agents/scope-creep-guardian.md
commit_all edit
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  ok "inert on an unmeasured guardian"
else
  bad "fired on a guardian the suite does not measure"
fi

echo
if [ "$fails" -gt 0 ]; then echo "FAILED ($fails)"; exit 1; fi
echo "PASSED"
