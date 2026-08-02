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

# A marker is only a verdict about a diff if it names the diff. guardian-verify.sh
# always writes staged_digest=, so a marker without one was not written by it, and
# the gate cannot tell what the pass covered. Same principle the mtime checks
# above already apply: an unverifiable marker is not a pass.
scenario "a marker with no staged_digest line blocks"
fresh_repo; echo a > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
(cd "${REPO}" && bash scripts/guardian-verify.sh enable >/dev/null)
echo b >> "${REPO}/a.txt"; git -C "${REPO}" add a.txt
head_sha="$(git -C "${REPO}" rev-parse HEAD)"
printf 'head=%s\nrecorded_by=someone\n' "${head_sha}" > "${REPO}/.claude/guardian-pass/${head_sha}.ok"
expect_block 'git commit -m "hand-written marker"' "GUARDIAN_PASS_NO_DIGEST"

scenario "a marker with an empty staged_digest blocks"
printf 'head=%s\nstaged_digest=\n' "${head_sha}" > "${REPO}/.claude/guardian-pass/${head_sha}.ok"
expect_block 'git commit -m "empty digest"' "GUARDIAN_PASS_NO_DIGEST"

# The other half of the same hole. If the gate cannot compute the current digest
# it cannot compare, and comparing nothing must not read as a match.
scenario "an uncomputable current digest blocks"
fresh_repo; echo a > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
(cd "${REPO}" && bash scripts/guardian-verify.sh enable >/dev/null)
echo b >> "${REPO}/a.txt"; git -C "${REPO}" add a.txt
(cd "${REPO}" && bash scripts/guardian-verify.sh pass >/dev/null)
mkdir -p "${REPO}/shim"
printf '#!/bin/sh\nexit 1\n' > "${REPO}/shim/shasum"
chmod +x "${REPO}/shim/shasum"
rc=0
GATE_STDERR="$(cd "${REPO}" && PATH="${REPO}/shim:${PATH}" \
  jq -n '{tool_name:"Bash", tool_input:{command:"git commit -m x"}}' \
  | PATH="${REPO}/shim:${PATH}" bash .claude/hooks/guardian-gate.sh 2>&1 >/dev/null)" || rc=$?
if [ "${rc}" -ne 2 ]; then
  nok "expected BLOCK (2), got ${rc}"
else
  case "${GATE_STDERR}" in
    *GUARDIAN_PASS_DIGEST_UNREADABLE*) ok ;;
    *) nok "blocked but reason was not GUARDIAN_PASS_DIGEST_UNREADABLE: ${GATE_STDERR}" ;;
  esac
fi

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

printf '\n== Sensitive content, not just sensitive filenames ==\n'

# The path check above only reads filenames, so a private key pasted into an
# ordinary source file walked straight through it. These scan what is actually
# being added.
#
# Every specimen below is ASSEMBLED at runtime rather than written out whole.
# This file is scanned by the very check it tests, and by verify-set.sh, and the
# repository's own rule is that a gate which reads itself may not contain a
# specimen of what it looks for. Written literally, these lines would block any
# commit that touches this file, on any machine where the plugin is installed.
#
# Our own patterns are not the only reader. GitHub push protection rejected an
# earlier version of this file over a specimen that carried a real provider's
# key prefix, which our check did not care about and their scanner did. So the
# values that stay whole below carry NO provider prefix at all. They are long
# and opaque, which is all the rule under test actually requires.
KEY_HEAD="-----BEGIN"; KEY_TAIL="PRIVATE KEY-----"
AWS_PREFIX="AKIA"; AWS_BODY="IOSFODNN7EXAMPLE"
GH_PREFIX="ghp"; GH_BODY="016C7Ab4Ef8gH9iJ0kL1mN2oP3qR4sT5uV6w"
DSN_PW="Rk8vQz2mNp4wLx7T"
LONG_LITERAL="Zx7Qv2Ln9Kt4Rb8Ms3Wp6Hd1Jc5Yf0"
# The Stripe and OpenAI family, kept in pieces for the same reason as the rest of
# this block. Assembled whole, these carry a real provider's key shape and a
# push-side scanner rejects the file before our own gate ever sees it.
SK="sk"; PK="pk"; LIVE="live"; PROJ="proj"
KEY_BODY="51H8xQzAbCdEfGhIjKlMnOpQr"

scenario "a staged private key block blocks"
fresh_repo; echo init > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
printf 'export const k = `%s RSA %s\nMIIEow==\n`;\n' "${KEY_HEAD}" "${KEY_TAIL}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add key"' "SENSITIVE_CONTENT"

scenario "an OPENSSH private key header blocks"
printf '%s OPENSSH %s\n' "${KEY_HEAD}" "${KEY_TAIL}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add key"' "SENSITIVE_CONTENT"

scenario "a staged AWS access key id blocks"
printf 'const id = "%s%s";\n' "${AWS_PREFIX}" "${AWS_BODY}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add id"' "SENSITIVE_CONTENT"

scenario "a staged GitHub token blocks"
printf 'const t = "%s_%s";\n' "${GH_PREFIX}" "${GH_BODY}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add token"' "SENSITIVE_CONTENT"

scenario "a connection string with an inline password blocks"
printf 'export const c = { url: "postgres://svc:%s@db.internal:5432/app" };\n' "${DSN_PW}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add dsn"' "SENSITIVE_CONTENT"

scenario "a secret name assigned a long literal blocks"
printf 'const cfg = { apiKey: "%s" };\n' "${LONG_LITERAL}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add key"' "SENSITIVE_CONTENT"

scenario "a staged Stripe live key blocks"
printf 'export const STRIPE = "%s_%s_%s";\n' "${SK}" "${LIVE}" "${KEY_BODY}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add stripe"' "SENSITIVE_CONTENT"

scenario "a staged Stripe publishable live key blocks"
printf 'export const PUB = "%s_%s_%s";\n' "${PK}" "${LIVE}" "${KEY_BODY}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add pub"' "SENSITIVE_CONTENT"

scenario "a staged project-scoped key blocks"
printf 'export const OPENAI = "%s-%s-%s";\n' "${SK}" "${PROJ}" "${KEY_BODY}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add openai"' "SENSITIVE_CONTENT"

scenario "the bare two-letter form with a long body blocks"
printf 'export const K = "%s_%s";\n' "${SK}" "${KEY_BODY}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "add bare"' "SENSITIVE_CONTENT"

# The other side of that boundary. The bare form is two letters and a separator,
# which is short enough to sit inside ordinary identifiers. This is the reason
# the pattern carries a leading boundary, and the reason that boundary is worth
# a scenario of its own rather than being trusted to stay correct.
scenario "an identifier that merely contains the two-letter form passes"
printf 'const task_%s = 1;\nexport function readTask_%s() { return task_%s; }\n' \
  "${KEY_BODY}" "${KEY_BODY}" "${KEY_BODY}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_allow 'git commit -m "add task helper"'

scenario "ordinary source passes"
printf 'export function add(a: number, b: number) { return a + b; }\n' > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_allow 'git commit -m "add helper"'

scenario "reading the secret from the environment passes"
printf 'const password = process.env.DB_PASSWORD;\nconst url = process.env.DATABASE_URL;\n' > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_allow 'git commit -m "read env"'

scenario "a placeholder connection string passes"
printf "const url = 'postgres://user:password@localhost:5432/app';\n" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_allow 'git commit -m "docs example"'

scenario "deleting a line that held a key passes"
printf 'const id = "%s%s";\n' "${AWS_PREFIX}" "${AWS_BODY}" > "${REPO}/leftover.ts"
git -C "${REPO}" add leftover.ts
git -C "${REPO}" -c core.hooksPath=/dev/null commit -qm "pre-existing"
rm "${REPO}/leftover.ts"
git -C "${REPO}" add -A leftover.ts
expect_allow 'git commit -m "remove the key"'

scenario "a path listed in .claude/secret-scan-allow is exempt"
fresh_repo; echo init > "${REPO}/a.txt"; git -C "${REPO}" add a.txt
git -C "${REPO}" commit -qm init
mkdir -p "${REPO}/.claude" "${REPO}/evals/fixtures"
printf '# deliberate fake credentials, they are the test data\nevals/fixtures/*\n' > "${REPO}/.claude/secret-scan-allow"
printf 'const id = "%s%s";\n' "${AWS_PREFIX}" "${AWS_BODY}" > "${REPO}/evals/fixtures/case.ts"
git -C "${REPO}" add evals/fixtures/case.ts
expect_allow 'git commit -m "fixture"'

# The allowlist has to cover every pattern, not the ones that happened to exist
# when it was written. A documentation sample carrying the Stripe shape is the
# ordinary reason a project adds a path to it.
scenario "the allowlist exempts a documented key shape too"
printf 'Example configuration:\n\n```\nSTRIPE_SECRET_KEY=%s_%s_%s\n```\n' \
  "${SK}" "${LIVE}" "${KEY_BODY}" > "${REPO}/evals/fixtures/README.md"
git -C "${REPO}" add evals/fixtures/README.md
expect_allow 'git commit -m "fixture docs"'

scenario "the allowlist exempts only what it names"
printf 'const id = "%s%s";\n' "${AWS_PREFIX}" "${AWS_BODY}" > "${REPO}/src.ts"
git -C "${REPO}" add src.ts
expect_block 'git commit -m "elsewhere"' "SENSITIVE_CONTENT"

# The same key shape, same repository, outside the allowlisted path. Without
# this the scenario above proves only that the file was skipped, not that it
# was skipped because the allowlist named it.
scenario "the same key shape outside the allowlisted path blocks"
printf 'const s = "%s_%s_%s";\n' "${SK}" "${LIVE}" "${KEY_BODY}" > "${REPO}/pay.ts"
git -C "${REPO}" add pay.ts
expect_block 'git commit -m "pay"' "SENSITIVE_CONTENT"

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
