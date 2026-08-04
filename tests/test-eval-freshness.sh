#!/usr/bin/env bash
# The freshness gate must fire when a measured guardian changes without a fresh
# live score, and must stay inert otherwise. Inertness is the property that
# matters most. A gate that fires on unrelated pushes gets bypassed with
# --no-verify within a week, and then it protects nothing.
set -uo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

fails=0
skips=0
bad()  { echo "  FAIL  $*"; fails=$((fails + 1)); }
ok()   { echo "  ok    $*"; }
# A scenario with no subject left is reported, never quietly dropped. A silent
# skip prints as a clean run and is the same lie as a check that cannot fail.
skip() { echo "  SKIP  $*"; skips=$((skips + 1)); }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# The unmeasured example is derived, never hardcoded. Scenario 6 needs a
# guardian the suite genuinely does not measure, and that set shrinks every
# time another guardian gets measured. A hardcoded name silently becomes wrong
# on the commit that measures it: that is exactly how this suite went red, when
# scope-creep-guardian was added to MEASURED while still standing here as the
# unmeasured example. So read the gate's own list and pick anything not on it.
MEASURED_LIST="$(sed -n 's/^MEASURED="\(.*\)"$/\1/p' "$REPO/evals/freshness-gate.sh")"
[ -n "$MEASURED_LIST" ] || bad "could not read the MEASURED list out of evals/freshness-gate.sh, so scenario 6 cannot know what is unmeasured"

UNMEASURED=""
for g in "$REPO"/agents/*-guardian.md; do
  rel="agents/$(basename "$g")"
  case " $MEASURED_LIST " in *" $rel "*) continue ;; esac
  UNMEASURED="$rel"
  break
done

# evals/scores.jsonl is git-ignored in the real repository, so every fixture
# here ignores it too. That is the whole point of the redesign: the gate reads
# the local working tree, because a file git never sees can never turn up in a
# push diff.
BASE=""
setup() {
  rm -rf "$TMP/r"; mkdir -p "$TMP/r/agents" "$TMP/r/evals"
  cd "$TMP/r"
  git init -q
  cp "$REPO/evals/freshness-gate.sh" evals/
  printf 'evals/scores.jsonl\n' > .gitignore
  echo "guardian" > agents/security-guardian.md
  echo "guardian" > agents/no-shortcuts-guardian.md
  [ -n "$UNMEASURED" ] && echo "other" > "$UNMEASURED"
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

# score <commit-ish> <mode> <outcome>. Writes one scoreboard record, in the
# shape run.mjs writes, into the working tree only.
score() {
  printf '{"ts":"2026-07-31T00:00:00Z","commit":"%s","mode":"%s","outcome":"%s","total":12}\n' \
    "$(git rev-parse --short "$1")" "$2" "$3" >> evals/scores.jsonl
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

# 3. a passing live score taken at the commit being pushed must pass
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
score HEAD live PASS
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  ok "accepts a guardian change covered by a passing live score"
else
  bad "rejected a guardian change that the scoreboard already covers"
fi

# 4. a self-test score must not satisfy the gate
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
score HEAD self-test PASS
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "accepted a self-test score, which calls no guardian at all"
else
  ok "rejects a self-test score"
fi

# 5. a failing live score must not satisfy the gate
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
score HEAD live FAILED
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "accepted a failing live score"
else
  ok "rejects a failing live score"
fi

# 6. an unmeasured guardian is not gated, and says so honestly. The subject is
# whichever guardian is not on the gate's own MEASURED list, so measuring one
# more of them moves this scenario rather than breaking it.
if [ -z "$UNMEASURED" ]; then
  skip "inert on an unmeasured guardian, every guardian in agents/ is now measured so the scenario has no subject"
else
  setup
  echo "edited" >> "$UNMEASURED"
  commit_all edit
  if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
    ok "inert on an unmeasured guardian ($UNMEASURED)"
  else
    bad "fired on $UNMEASURED, which is not on the gate's MEASURED list"
  fi
fi

# 7. two different records must not together satisfy the gate. One line carries
# "mode":"live" but an inconclusive outcome, a different line carries
# "outcome":"PASS" but from a self-test. Neither is a real passing live run,
# and reading the two markers independently over the whole file would treat
# them as if they added up to one.
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
score HEAD live INCONCLUSIVE
score HEAD self-test PASS
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "accepted two records that only satisfy the markers when read independently"
else
  ok "requires both markers on the same record"
fi

# 8. THE REDESIGN. A passing live score that predates the guardian edit must
# not satisfy the gate. This is the case the old push-diff design could not
# see: it only asked whether a passing live line was added somewhere in the
# push, never whether that line described the guardian being pushed.
setup
score HEAD live PASS
echo "edited" >> agents/security-guardian.md
commit_all "edit after the score was taken"
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "accepted a passing live score taken before the guardian was edited"
else
  ok "rejects a score that predates the guardian change"
fi

# 9. a score taken at an earlier commit still counts when no measured guardian
# has changed since. The gate asks whether the guardians moved, not whether the
# score happens to name the tip.
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
score HEAD live PASS
echo "more" >> README.md
commit_all "docs after the score"
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  ok "an earlier score still counts while the guardians have not moved"
else
  bad "rejected a score that still describes the guardians exactly"
fi

# 10. the newest passing live record wins. An older one that covers the tip
# must not rescue a newer one that does not.
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
score HEAD live PASS
echo "edited again" >> agents/security-guardian.md
commit_all "second edit"
score "$BASE" live PASS
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "an older record rescued a newest record that predates the guardian"
else
  ok "reads the newest passing live record, not any matching one"
fi

# 11. a score whose commit is no longer in history must not satisfy the gate.
# Rebasing and amending both rewrite shas, and a record pointing at a sha that
# no longer resolves proves nothing about anything.
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
printf '{"ts":"2026-07-31T00:00:00Z","commit":"deadbee","mode":"live","outcome":"PASS","total":12}\n' \
  >> evals/scores.jsonl
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "accepted a score whose commit is not in this repository"
else
  ok "rejects a score whose commit no longer resolves"
fi

# 12. no scoreboard at all must refuse rather than pass quietly. A missing file
# is the state of a fresh clone, which is exactly the machine that has measured
# nothing.
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
rm -f evals/scores.jsonl
if bash evals/freshness-gate.sh "$BASE" HEAD >/dev/null 2>&1; then
  bad "passed with no scoreboard on the machine at all"
else
  ok "refuses when the machine holds no scoreboard"
fi

# 13. a base ref this repository does not have must refuse, not pass. git diff
# exits non-zero with empty stdout there, which reads exactly like "no measured
# guardian changed". Reachable in ordinary use: git hands the hook the sha the
# REMOTE currently holds, and on a shared branch somebody else may have pushed
# commits this clone has never fetched.
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
score HEAD live PASS
if bash evals/freshness-gate.sh deadbeefdeadbeefdeadbeefdeadbeefdeadbeef HEAD >/dev/null 2>&1; then
  bad "passed on a base ref that does not resolve, so the comparison never ran"
else
  ok "refuses a base ref this repository does not have"
fi

# 14. the same for the head ref, on the second comparison. Here the first
# comparison succeeds, so this exercises the drift check rather than the
# change check.
setup
echo "edited" >> agents/security-guardian.md
commit_all edit
score HEAD live PASS
if bash evals/freshness-gate.sh "$BASE" cafebabecafebabecafebabecafebabecafebabe >/dev/null 2>&1; then
  bad "passed on a head ref that does not resolve"
else
  ok "refuses a head ref this repository does not have"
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
  printf 'evals/scores.jsonl\n' > .gitignore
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

# 19. hook: two refs pushed together, one dirty, one clean. The dirty ref must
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

# 18. hook: the pushed ref is not HEAD. HEAD stays on the original, clean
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

# 15. hook: a branch deletion must not be refused, even when the branch being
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

# 16. hook: a brand new branch must be judged only on the commits it actually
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

# 17. hook: empty stdin, no refs at all, must exit zero.
hook_setup
out="$(printf '' | run_hook 2>&1)"
if [ $? -eq 0 ]; then
  ok "hook: empty stdin exits zero"
else
  bad "hook: empty stdin did not exit zero, $out"
fi

echo
if [ "$fails" -gt 0 ]; then echo "FAILED ($fails)"; exit 1; fi
if [ "$skips" -gt 0 ]; then echo "PASSED ($skips skipped)"; exit 0; fi
echo "PASSED"
