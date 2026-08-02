#!/usr/bin/env bash
#
# build-health-gate.sh — PreToolUse gate that blocks `git commit` / `gh pr create`
# when the project does not typecheck or lint.
#
# WHY THIS EXISTS: the guardian gate verifies REVIEW happened and the safety gate
# verifies APPROVAL, but nothing verified that the code still BUILDS. Guardians
# are read-only diff analysts; none of them runs a compiler, by charter. On the
# origin project a non-compiling line survived roughly ten commits and five
# review gates, surfacing only when a full typecheck ran at merge time. The
# author had been running typecheck after every change — but filtered to the
# package being edited, not the package containing the file. A "remember to
# widen the filter" rule does not fix that. A gate does.
#
# INACTIVE UNTIL CONFIGURED. This hook reads .claude/hooks/build-health.conf.
# Without that file it allows everything, because a fresh project has no stack
# and therefore no meaningful command to run. The project writes the config
# itself once it can build, and can edit it at any time.
#
# Config format — one shell command per line, blank lines and #-comments
# ignored. Each runs from the repo root; a non-zero exit blocks the commit.
#
#   # .claude/hooks/build-health.conf
#   pnpm typecheck
#   pnpm lint
#
# THE CONFIG IS TRUSTED INPUT, AND IT IS A REPOSITORY FILE. Each line is run as
# a shell command, which is the point, because the project's build commands are
# shell and no useful subset of shell survives being locked down. Say the
# consequence out loud rather than leaving it implied: clone a repository that
# already carries this file, make one commit with this plugin installed, and
# whatever the file contains executes. Read a config before you inherit it, the
# same way you would read a Makefile or a package.json script. Recorded in
# SECURITY.md under known limits and in docs/enforcement-layer.md.
#
# SCOPE: run whole-project commands, never a --filter subset. Filtering is the
# exact failure this gate exists to catch. Tests are deliberately NOT here —
# a full suite is too slow for a per-commit hook and belongs to the review
# ceremony and CI.
#
# KNOWN LIMIT (documented, not fixed): the trap is EXIT-only, so a harness
# TIMEOUT (SIGTERM) is re-raised after the trap body and the exit 2 is
# discarded — PreToolUse then treats the non-0/2 status as a non-blocking error,
# i.e. fail OPEN. Keep the configured commands fast and the hook timeout
# generous; a warm build cache is the practical mitigation.
#
# Claude Code PreToolUse contract: exit 0 allow, exit 2 block (stderr is the
# reason). Fail-closed on internal error via the same sentinel discipline as the
# sibling gates.
#
# Tests: tests/test-build-health-gate.sh
# macOS bash 3.2.

set -euo pipefail

GATE_DECIDED=""
GATE_EXIT=0
gate_exit_guard() {
  local rc=$?
  case "${GATE_DECIDED}" in
    allow|block) exit "${GATE_EXIT}" ;;
    *)
      printf 'BUILD HEALTH GATE: internal error — crashed before reaching a decision. Failing closed.\n' >&2 || true
      printf 'Last status: %s. Fix the gate (tests/test-build-health-gate.sh reproduces it); do not bypass.\n' "${rc}" >&2 || true
      exit 2
      ;;
  esac
}
trap gate_exit_guard EXIT

allow() { GATE_DECIDED=allow; GATE_EXIT=0; exit 0; }
block() {
  printf 'BUILD HEALTH GATE — %s\n\n%s\n' "$1" "$2" >&2
  GATE_DECIDED=block; GATE_EXIT=2; exit 2
}

payload="$(cat || true)"

extract_command() {
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "${payload}" | jq -r '.tool_input.command // empty' 2>/dev/null || true
  elif command -v python3 >/dev/null 2>&1; then
    printf '%s' "${payload}" | python3 -c 'import json,sys
try:
    d = json.load(sys.stdin)
    print((d.get("tool_input") or {}).get("command", ""))
except Exception:
    pass' 2>/dev/null || true
  else
    printf '%s' "${payload}" | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\(.*\)".*/\1/p' | head -n1 || true
  fi
}

command_str="$(extract_command)"
[ -n "${command_str}" ] || allow

command_match="$(printf '%s' "${command_str}" | tr '\t' ' ' | tr -s ' ')"

gated=0
case "${command_match}" in
  "git commit"*|*"git commit "*) gated=1 ;;
  # Every shape this set opens a pull request with, one per host. The sibling
  # guardian-gate recognises the same four; a gate that knew only GitHub was
  # inert at PR time for the other two hosts this set supports.
  *"gh pr create"*)                     gated=1 ;;
  *"glab mr create"*)                   gated=1 ;;
  *"merge_request.create"*)             gated=1 ;;
  *"api.bitbucket.org"*"pullrequests"*) gated=1 ;;
esac
[ "${gated}" -eq 1 ] || allow

CONF=".claude/hooks/build-health.conf"
[ -f "${CONF}" ] || allow   # not configured for this project — done.

git rev-parse --git-dir >/dev/null 2>&1 || allow

failed=""
while IFS= read -r line || [ -n "${line}" ]; do
  case "${line}" in
    ''|'#'*) continue ;;
  esac
  out="$(eval "${line}" 2>&1)" && continue
  # Keep the tail: compiler errors are at the end, and a wall of output in a
  # permission dialog is output nobody reads.
  tail_out="$(printf '%s' "${out}" | tail -n 20)"
  failed="${failed}--- ${line}
${tail_out}

"
done < "${CONF}"

if [ -n "${failed}" ]; then
  block "BUILD_UNHEALTHY" "The project does not build cleanly, so this commit would ship broken code.

${failed}Fix the failures above, then commit. Do not narrow the command to the package
you edited — running a filtered subset is the exact failure this gate exists to
catch.

Commands come from ${CONF}."
fi

allow
