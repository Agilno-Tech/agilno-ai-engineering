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

# 7. two different added lines must not together satisfy the gate. One line
# carries "mode":"live" but an inconclusive outcome, a different line carries
# "outcome":"PASS" but from a self-test. Neither is a real passing live run,
# and reading the two markers independently over the whole diff would treat
# them as if they added up to one.
setup
echo "edited" >> agents/security-guardian.md
echo '{"mode":"live","outcome":"INCONCLUSIVE","total":12}' >> evals/scores.jsonl
echo '{"mode":"self-test","outcome":"PASS","total":12}' >> evals/scores.jsonl
commit_all "edit plus two look-alike lines"
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "accepted two lines that only satisfy the markers when read independently"
else
  ok "requires both markers on the same added line"
fi

# ---------------------------------------------------------------------------
# Hook-level scenarios.
#
# Everything above calls evals/freshness-gate.sh directly with explicit
# base/head arguments. That proves the gate itself is correct but says
# nothing about the wiring around it, and the wiring is exactly where a
# Critical defect shipped: .githooks/pre-push read four fields per line from
# stdin and then always called the gate with the literal ref HEAD, discarding
# the local sha it had just read. A single-branch push where HEAD happens to
# be that branch worked by coincidence. Anything else was wrong in both
# directions, including a dirty branch sailing through because HEAD happened
# to be clean. These scenarios drive .githooks/pre-push itself, feeding it
# stdin in the real local-ref/local-sha/remote-ref/remote-sha format, so the
# wiring is what is under test this time, not the gate script again.
#
# The hook's first act is ./tests/verify-set.sh, which expects this
# repository's full structure, skills, guardians, manifests, and has its own
# dedicated coverage elsewhere. A throwaway two-file repo cannot satisfy it
# and these scenarios are not the place to retest it. So hook_setup() below
# gives the throwaway repo a stub tests/verify-set.sh that trivially exits 0,
# and then runs the real, unmodified .githooks/pre-push against it. Nothing
# about the hook is changed or worked around for testability, only its
# throwaway fixture supplies a verify-set.sh that gets out of the way.
ZERO="0000000000000000000000000000000000000000"
HOOK="$REPO/.githooks/pre-push"

hook_setup() {
  rm -rf "$TMP/h"; mkdir -p "$TMP/h/agents" "$TMP/h/evals" "$TMP/h/tests"
  cd "$TMP/h"
  git init -q
  cp "$REPO/evals/freshness-gate.sh" evals/
  chmod +x evals/freshness-gate.sh
  printf '#!/usr/bin/env bash\nexit 0\n' > tests/verify-set.sh
  chmod +x tests/verify-set.sh
  echo "guardian v1" > agents/security-guardian.md
  : > evals/scores.jsonl
  echo "readme" > README.md
  git add -A
  git -c user.email=t@t -c user.name=t commit -qm base
}

hcommit() {
  git add -A
  git -c user.email=t@t -c user.name=t commit -qm "$1"
}

run_hook() {
  ( cd "$TMP/h" && bash "$HOOK" )
}

# 8. hook: two refs pushed together, one dirty, one clean. The dirty ref must
# be the one that gets caught, and the clean ref must not itself be the
# reason the push is refused. HEAD is deliberately left on the clean branch
# when the hook runs: a wiring bug that always diffs against literal HEAD
# instead of each ref's own local sha would see only the clean branch here
# and wrongly allow the whole push.
hook_setup
base="$(git rev-parse HEAD)"
git checkout -q -B hardening "$base"
echo "edited" >> agents/security-guardian.md
hcommit "hardening, no score"
hardening_sha="$(git rev-parse HEAD)"
git checkout -q -B docs "$base"
echo "more" >> README.md
hcommit "docs only"
docs_sha="$(git rev-parse HEAD)"

out="$(printf 'refs/heads/docs %s refs/heads/docs %s\nrefs/heads/hardening %s refs/heads/hardening %s\n' \
  "$docs_sha" "$base" "$hardening_sha" "$base" | run_hook 2>&1)"
rc=$?
if [ "$rc" -eq 0 ]; then
  bad "hook: let a two-ref push through even though one ref was dirty"
elif echo "$out" | grep -q 'security-guardian.md'; then
  ok "hook: caught the dirty ref in a two-ref push"
else
  bad "hook: refused the two-ref push but did not name the dirty guardian, $out"
fi

out2="$(printf 'refs/heads/docs %s refs/heads/docs %s\n' "$docs_sha" "$base" | run_hook 2>&1)"
if [ $? -eq 0 ]; then
  ok "hook: the clean ref alone is not refused"
else
  bad "hook: the clean ref alone was refused, so it was wrongly implicated above, $out2"
fi

# 9. hook: the pushed ref is not HEAD. HEAD stays on the original, clean
# branch, but the ref actually being pushed carries a guardian edit with no
# fresh score. The hook must judge the pushed ref's own local sha, not
# whatever happens to be checked out.
hook_setup
base="$(git rev-parse HEAD)"
orig_branch="$(git branch --show-current)"
git checkout -qb other
echo "edited" >> agents/security-guardian.md
hcommit "other, no score"
other_sha="$(git rev-parse HEAD)"
git checkout -q "$orig_branch"
head_now="$(git rev-parse HEAD)"

out="$(printf 'refs/heads/other %s refs/heads/other %s\n' "$other_sha" "$base" | run_hook 2>&1)"
rc=$?
if [ "$head_now" != "$base" ]; then
  bad "hook: test setup broken, HEAD did not return to the clean commit"
elif [ "$rc" -ne 0 ]; then
  ok "hook: judged the pushed ref, not HEAD, which stayed clean"
else
  bad "hook: HEAD was clean but the dirty pushed ref was let through, judged HEAD instead"
fi

# 10. hook: a branch deletion must not be refused, even when the branch being
# deleted was itself dirty and HEAD sits elsewhere on a clean commit. Nothing
# is being pushed, so there is nothing to judge. A wiring bug that diffs the
# old remote sha against literal HEAD instead of skipping the deletion
# outright would compare the dirty deleted tip to the unrelated clean branch
# checked out right now, and refuse a deletion that never touched anything.
hook_setup
base="$(git rev-parse HEAD)"
git checkout -qb gone
echo "edited" >> agents/security-guardian.md
hcommit "gone, dirty tip"
dirty_sha="$(git rev-parse HEAD)"
git checkout -q -B main "$base"

out="$(printf 'refs/heads/gone %s refs/heads/gone %s\n' "$ZERO" "$dirty_sha" | run_hook 2>&1)"
if [ $? -eq 0 ]; then
  ok "hook: a branch deletion is not refused"
else
  bad "hook: refused a branch deletion, $out"
fi

# 11. hook: a brand new branch must be judged only on the commits it actually
# adds, not on the whole history back to the repository root. An earlier,
# already-known commit that touched a guardian must not resurface here.
hook_setup
echo "edited" >> agents/security-guardian.md
hcommit "guardian edited, already known on the remote"
known_sha="$(git rev-parse HEAD)"
git update-ref refs/remotes/origin/main "$known_sha"

git checkout -qb feature
echo "more" >> README.md
hcommit "feature work, touches no guardian"
feature_sha="$(git rev-parse HEAD)"

out="$(printf 'refs/heads/feature %s refs/heads/feature %s\n' "$feature_sha" "$ZERO" | run_hook 2>&1)"
if [ $? -eq 0 ]; then
  ok "hook: a new branch is judged only on the commits it adds"
else
  bad "hook: a new branch was refused for history it did not add, $out"
fi

# 12. hook: empty stdin, no refs at all, must exit zero.
hook_setup
out="$(printf '' | run_hook 2>&1)"
if [ $? -eq 0 ]; then
  ok "hook: empty stdin exits zero"
else
  bad "hook: empty stdin did not exit zero, $out"
fi

echo
if [ "$fails" -gt 0 ]; then echo "FAILED ($fails)"; exit 1; fi
echo "PASSED"
