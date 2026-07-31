#!/usr/bin/env bash
#
# test-build-health-gate.sh — behavior tests for .claude/hooks/build-health-gate.sh
#
# Same contract as the sibling gates: exit 0 allow, exit 2 block with the reason
# on stderr, exit 2 on internal crash (fail closed).
#
# The first section is the one that matters most: with no config file the gate
# must be completely inert, because a fresh project has no stack and a gate
# that blocks by default would brick every project that installs this plugin.
#
# Usage:  bash tests/test-build-health-gate.sh

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK_SRC="${REPO_ROOT}/hooks/build-health-gate.sh"

command -v jq >/dev/null 2>&1 || { echo "test-build-health-gate: jq is required" >&2; exit 1; }
[ -f "${HOOK_SRC}" ] || { echo "test-build-health-gate: hook not found" >&2; exit 1; }

PASS_COUNT=0
FAIL_COUNT=0
CURRENT=""
scenario() { CURRENT="$1"; }
ok()  { PASS_COUNT=$((PASS_COUNT + 1)); printf '  ok   %s\n' "${CURRENT}"; }
nok() { FAIL_COUNT=$((FAIL_COUNT + 1)); printf '  FAIL %s — %s\n' "${CURRENT}" "${1}"; }

SANDBOX_BASE="$(mktemp -d "${TMPDIR:-/tmp}/build-health-test.XXXXXX")"
cleanup() { rm -rf "${SANDBOX_BASE:?}"; }
trap cleanup EXIT

REPO=""
fresh_repo() {
  REPO="$(mktemp -d "${SANDBOX_BASE}/repo.XXXXXX")"
  mkdir -p "${REPO}/.claude/hooks"
  cp "${HOOK_SRC}" "${REPO}/.claude/hooks/build-health-gate.sh"
  chmod +x "${REPO}/.claude/hooks/build-health-gate.sh"
  git -C "${REPO}" init -q
  git -C "${REPO}" config user.email t@example.com
  git -C "${REPO}" config user.name  Tester
  echo x > "${REPO}/a.txt"
  git -C "${REPO}" add a.txt
  git -C "${REPO}" commit -qm init
}
write_conf() { printf '%s\n' "$1" > "${REPO}/.claude/hooks/build-health.conf"; }

GATE_STDERR=""
run_gate() {
  local payload rc=0
  payload="$(jq -n --arg cmd "$1" '{tool_name:"Bash", tool_input:{command:$cmd}}')"
  GATE_STDERR="$(cd "${REPO}" && printf '%s' "${payload}" | bash .claude/hooks/build-health-gate.sh 2>&1 >/dev/null)" || rc=$?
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

printf '\n== Inert until configured (must never regress) ==\n'

scenario "no config file — commit passes"
fresh_repo
expect_allow 'git commit -m "x"'

scenario "no config file — gh pr create passes"
expect_allow 'gh pr create --fill'

scenario "no config file — a non-gated command passes"
expect_allow 'npm run build'

printf '\n== Configured ==\n'

scenario "a passing command allows the commit"
fresh_repo; write_conf 'true'
expect_allow 'git commit -m "x"'

scenario "a failing command blocks the commit"
fresh_repo; write_conf 'false'
expect_block 'git commit -m "x"' "BUILD_UNHEALTHY"

scenario "the failing command itself is named in the reason"
fresh_repo; write_conf 'sh -c "echo TYPE_ERROR_HERE >&2; exit 1"'
run_gate 'git commit -m "x"' || true
case "${GATE_STDERR}" in
  *"TYPE_ERROR_HERE"*) ok ;;
  *) nok "command output not surfaced: ${GATE_STDERR}" ;;
esac

scenario "multiple commands — all must pass"
fresh_repo
printf 'true\nfalse\n' > "${REPO}/.claude/hooks/build-health.conf"
expect_block 'git commit -m "x"' "BUILD_UNHEALTHY"

scenario "comments and blank lines are ignored"
fresh_repo
printf '# a comment\n\ntrue\n' > "${REPO}/.claude/hooks/build-health.conf"
expect_allow 'git commit -m "x"'

scenario "a failing build does not block a non-gated command"
fresh_repo; write_conf 'false'
expect_allow 'npm run dev'

scenario "gh pr create is gated too"
fresh_repo; write_conf 'false'
expect_block 'gh pr create --fill' "BUILD_UNHEALTHY"

scenario "a config with only comments is a no-op"
fresh_repo
printf '# nothing to run\n' > "${REPO}/.claude/hooks/build-health.conf"
expect_allow 'git commit -m "x"'

# Host coverage at PR time. These assert BLOCKING, because with a failing
# config a recognised PR command blocks and an unrecognised one sails through.
scenario "PR gate fires on gh pr create"
fresh_repo
printf 'false\n' > "${REPO}/.claude/hooks/build-health.conf"
expect_block 'gh pr create --fill' "BUILD_UNHEALTHY"

scenario "PR gate fires on glab mr create"
expect_block 'glab mr create --fill' "BUILD_UNHEALTHY"

scenario "PR gate fires on a GitLab push-option merge request"
expect_block 'git push -o merge_request.create -o merge_request.target=main' "BUILD_UNHEALTHY"

scenario "PR gate fires on a Bitbucket pullrequests API call"
expect_block 'curl -s -X POST https://api.bitbucket.org/2.0/repositories/w/r/pullrequests -d @b.json' "BUILD_UNHEALTHY"

scenario "PR gate does not fire on reading a PR"
expect_allow 'gh pr view 12'

scenario "uncommenting a command that cannot run does block"
fresh_repo
printf 'npm run typecheck\n' > "${REPO}/.claude/hooks/build-health.conf"
expect_block 'git commit -m "x"' "BUILD_UNHEALTHY"

printf '\n== Packaging ==\n'

scenario "hook carries the executable bit in git"
mode="$(git -C "${REPO_ROOT}" ls-files -s hooks/build-health-gate.sh 2>/dev/null | awk '{print $1}')"
case "${mode}" in 100755) ok ;; "") nok "not tracked" ;; *) nok "git mode ${mode}, expected 100755" ;; esac

printf '\n== Result ==\n'
printf '  %s passed, %s failed\n' "${PASS_COUNT}" "${FAIL_COUNT}"
[ "${FAIL_COUNT}" -eq 0 ] || exit 1
printf '  test-build-health-gate: PASS\n'
