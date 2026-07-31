#!/usr/bin/env bash
#
# test-guardian-gate.sh — behavior tests for .claude/hooks/guardian-gate.sh
# and scripts/guardian-verify.sh.
#
# Every scenario runs against a real throwaway git repo, because the gate reads
# the index, HEAD, and file mtimes. Assertions:
#   - ALLOW: exit 0
#   - BLOCK: exit 2, with the expected reason code on stderr
#   - CRASH: exit 2 (fail closed)
#
# The most important property under test is that the gate is INERT by default.
# A fresh project must be able to make its first commit; if that ever breaks,
# every project that installs this plugin is bricked.
#
# Usage:  bash tests/test-guardian-gate.sh
# Exit:   0 = all scenarios pass, 1 = at least one failed.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK_SRC="${REPO_ROOT}/hooks/guardian-gate.sh"
VERIFY_SRC="${REPO_ROOT}/scripts/guardian-verify.sh"

command -v jq >/dev/null 2>&1 || { echo "test-guardian-gate: jq is required" >&2; exit 1; }
[ -f "${HOOK_SRC}" ]   || { echo "test-guardian-gate: hook not found" >&2; exit 1; }
[ -f "${VERIFY_SRC}" ] || { echo "test-guardian-gate: guardian-verify.sh not found" >&2; exit 1; }

PASS_COUNT=0
FAIL_COUNT=0
CURRENT=""
scenario() { CURRENT="$1"; }
ok()  { PASS_COUNT=$((PASS_COUNT + 1)); printf '  ok   %s\n' "${CURRENT}"; }
nok() { FAIL_COUNT=$((FAIL_COUNT + 1)); printf '  FAIL %s — %s\n' "${CURRENT}" "${1}"; }

SANDBOX_BASE="$(mktemp -d "${TMPDIR:-/tmp}/guardian-gate-test.XXXXXX")"
cleanup() { rm -rf "${SANDBOX_BASE:?}"; }
trap cleanup EXIT

# fresh_repo — a throwaway repo with the gate and verify script installed.
REPO=""
fresh_repo() {
  REPO="$(mktemp -d "${SANDBOX_BASE}/repo.XXXXXX")"
  mkdir -p "${REPO}/.claude/hooks" "${REPO}/scripts"
  cp "${HOOK_SRC}"   "${REPO}/.claude/hooks/guardian-gate.sh"
  cp "${VERIFY_SRC}" "${REPO}/scripts/guardian-verify.sh"
  chmod +x "${REPO}/.claude/hooks/guardian-gate.sh" "${REPO}/scripts/guardian-verify.sh"
  git -C "${REPO}" init -q
  git -C "${REPO}" config user.email t@example.com
  git -C "${REPO}" config user.name  Tester
}

GATE_STDERR=""
run_gate() {
  local payload rc=0
  payload="$(jq -n --arg cmd "$1" '{tool_name:"Bash", tool_input:{command:$cmd}}')"
  GATE_STDERR="$(cd "${REPO}" && printf '%s' "${payload}" | bash .claude/hooks/guardian-gate.sh 2>&1 >/dev/null)" || rc=$?
  return "${rc}"
}

expect_allow() {
  local rc=0; run_gate "$1" || rc=$?
  if [ "${rc}" -eq 0 ]; then ok; else nok "expected ALLOW (0), got ${rc}: ${GATE_STDERR}"; fi
}
expect_block() {
  local rc=0; run_gate "$1" || rc=$?
  if [ "${rc}" -ne 2 ]; then nok "expected BLOCK (2), got ${rc}"; return; fi
  case "${GATE_STDERR}" in
    *"$2"*) ok ;;
    *) nok "blocked but reason was not '$2': ${GATE_STDERR}" ;;
  esac
}

printf '\n== Inert by default (the property that must never regress) ==\n'

scenario "a fresh repo can make its first commit"
fresh_repo; echo hi > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
expect_allow 'git commit -m "initial"'

scenario "an ordinary commit passes with no guardian-pass dir"
fresh_repo; echo hi > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
echo more >> "${REPO}/a.txt"; git -C "${REPO}" add a.txt
expect_allow 'git commit -m "second"'

scenario "gh pr create passes with no guardian-pass dir"
expect_allow 'gh pr create --fill'

scenario "an unrelated command is not mistaken for a PR command"
expect_allow 'gh pr view 12'

scenario "a non-gated command is ignored entirely"
expect_allow 'npm run build'

printf '\n== 1. Staged secrets (always on, no setup) ==\n'

scenario "staged .env blocks"
fresh_repo; echo "SECRET=x" > "${REPO}/.env"; git -C "${REPO}" add -f .env
expect_block 'git commit -m "oops"' "SENSITIVE_PATH"

scenario "staged .env.production blocks"
fresh_repo; echo "SECRET=x" > "${REPO}/.env.production"; git -C "${REPO}" add -f .env.production
expect_block 'git commit -m "oops"' "SENSITIVE_PATH"

scenario ".env.example is allowed"
fresh_repo; echo "SECRET=" > "${REPO}/.env.example"; git -C "${REPO}" add .env.example
expect_allow 'git commit -m "add example"'

scenario "staged private key blocks"
fresh_repo; echo "-----BEGIN PRIVATE KEY-----" > "${REPO}/id.key"; git -C "${REPO}" add id.key
expect_block 'git commit -m "key"' "SENSITIVE_PATH"

scenario "staged .pem blocks"
fresh_repo; echo x > "${REPO}/cert.pem"; git -C "${REPO}" add cert.pem
expect_block 'git commit -m "cert"' "SENSITIVE_PATH"

scenario "a file under secrets/ blocks"
fresh_repo; mkdir -p "${REPO}/secrets"; echo x > "${REPO}/secrets/token.txt"
git -C "${REPO}" add secrets/token.txt
expect_block 'git commit -m "token"' "SENSITIVE_PATH"

scenario "deleting a tracked .env is allowed"
fresh_repo; echo "S=x" > "${REPO}/.env"; git -C "${REPO}" add -f .env
git -C "${REPO}" commit -qm "had env"
git -C "${REPO}" rm -q .env
expect_allow 'git commit -m "remove env"'

scenario "an ordinary source file is allowed"
fresh_repo; echo "export const a = 1" > "${REPO}/a.ts"; git -C "${REPO}" add a.ts
expect_allow 'git commit -m "feat: add a"'

printf '\n== 2. commit -a guard (always on) ==\n'

scenario "commit -a with unstaged tracked changes blocks"
fresh_repo; echo one > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
echo two >> "${REPO}/a.txt"
expect_block 'git commit -am "sweep"' "COMMIT_ALL_FLAG"

scenario "commit --all with unstaged tracked changes blocks"
expect_block 'git commit --all -m "sweep"' "COMMIT_ALL_FLAG"

scenario "commit -a with a clean tree is allowed"
fresh_repo; echo one > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
echo two > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
expect_allow 'git commit -am "staged already"'

scenario "over-match is accepted: a chained -la trips the guard"
fresh_repo; echo one > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
echo two >> "${REPO}/a.txt"
expect_block 'ls -la && git commit -m "x"' "COMMIT_ALL_FLAG"

printf '\n== 3. Guardian pass (opt-in) ==\n'

scenario "enabling creates the marker dir and gitignores it"
fresh_repo; echo a > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
(cd "${REPO}" && bash scripts/guardian-verify.sh enable >/dev/null)
if [ -d "${REPO}/.claude/guardian-pass" ] && [ -f "${REPO}/.claude/guardian-pass/.gitignore" ]; then ok; else nok "enable did not set up the dir"; fi

scenario "once enabled, a commit without a pass blocks"
echo b >> "${REPO}/a.txt"; git -C "${REPO}" add a.txt
expect_block 'git commit -m "no pass"' "GUARDIAN_PASS_MISSING"

# Host coverage for the pre-PR gate. These have to assert BLOCKING, not passing:
# with the requirement enabled, a recognised PR command blocks and an
# unrecognised one sails through. Asserting expect_allow here would pass for
# both, which is a test that proves nothing.
scenario "G3 fires on gh pr create"
expect_block 'gh pr create --fill' "GUARDIAN_PASS_MISSING"

scenario "G3 fires on glab mr create"
expect_block 'glab mr create --fill' "GUARDIAN_PASS_MISSING"

scenario "G3 fires on a GitLab push-option merge request"
expect_block 'git push -o merge_request.create -o merge_request.target=main' "GUARDIAN_PASS_MISSING"

scenario "G3 fires on a Bitbucket pullrequests API call"
expect_block 'curl -s -X POST https://api.bitbucket.org/2.0/repositories/w/r/pullrequests -d @body.json' "GUARDIAN_PASS_MISSING"

scenario "G3 does not fire on reading a PR"
expect_allow 'gh pr view 12'

scenario "G3 does not fire on an ordinary push"
expect_allow 'git push -u origin feature/x'

scenario "recording a pass unblocks the commit"
(cd "${REPO}" && bash scripts/guardian-verify.sh pass >/dev/null)
expect_allow 'git commit -m "with pass"'

scenario "changing the staged diff after the pass blocks on digest"
fresh_repo; echo a > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
(cd "${REPO}" && bash scripts/guardian-verify.sh enable >/dev/null)
echo b >> "${REPO}/a.txt"; git -C "${REPO}" add a.txt
(cd "${REPO}" && bash scripts/guardian-verify.sh pass >/dev/null)
echo c >> "${REPO}/a.txt"; git -C "${REPO}" add a.txt
expect_block 'git commit -m "changed after pass"' "GUARDIAN_PASS_DIGEST_MISMATCH"

scenario "an expired pass blocks"
fresh_repo; echo a > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
(cd "${REPO}" && bash scripts/guardian-verify.sh enable >/dev/null)
echo b >> "${REPO}/a.txt"; git -C "${REPO}" add a.txt
(cd "${REPO}" && bash scripts/guardian-verify.sh pass >/dev/null)
head_sha="$(git -C "${REPO}" rev-parse HEAD)"
touch -t 200001010000 "${REPO}/.claude/guardian-pass/${head_sha}.ok"
expect_block 'git commit -m "stale"' "GUARDIAN_PASS_STALE"

scenario "a future-dated pass blocks (would never go stale)"
touch -t 209901010000 "${REPO}/.claude/guardian-pass/${head_sha}.ok"
expect_block 'git commit -m "future"' "GUARDIAN_PASS_FUTURE"

scenario "disabling makes the gate inert again"
(cd "${REPO}" && bash scripts/guardian-verify.sh disable >/dev/null)
expect_allow 'git commit -m "after disable"'

printf '\n== Packaging ==\n'

scenario "hook carries the executable bit in git"
mode="$(git -C "${REPO_ROOT}" ls-files -s hooks/guardian-gate.sh 2>/dev/null | awk '{print $1}')"
case "${mode}" in 100755) ok ;; "") nok "not tracked" ;; *) nok "git mode ${mode}, expected 100755" ;; esac

scenario "guardian-verify.sh carries the executable bit in git"
mode="$(git -C "${REPO_ROOT}" ls-files -s scripts/guardian-verify.sh 2>/dev/null | awk '{print $1}')"
case "${mode}" in 100755) ok ;; "") nok "not tracked" ;; *) nok "git mode ${mode}, expected 100755" ;; esac

printf '\n== Result ==\n'
printf '  %s passed, %s failed\n' "${PASS_COUNT}" "${FAIL_COUNT}"
[ "${FAIL_COUNT}" -eq 0 ] || exit 1
printf '  test-guardian-gate: PASS\n'
