#!/usr/bin/env bash
#
# guardian-gate.sh — PreToolUse gate on `git commit` and on opening a pull
# request on any of the three hosts this set supports.
#
# Three checks, in order. The first two are ALWAYS ON and need no setup. The
# third is OPT-IN and stays dormant until the project enables it.
#
#   1. SENSITIVE_PATH  — block a commit that stages a secret: .env* / *.env
#      (except .env.example/.sample/.template), *.pem/*.key/*.p12/*.pfx, and
#      anything under a secrets/ directory. Deletions are exempt. Always on.
#
#   2. COMMIT_ALL_FLAG — block `git commit -a/-am/--all` when unstaged tracked
#      changes exist. Auto-staging at commit time would commit content that no
#      review covered. Always on.
#
#   3. GUARDIAN_PASS   — block unless a fresh guardian-pass marker exists for
#      the current HEAD. **Only enforced when `.claude/guardian-pass/` exists.**
#      A fresh project has no such directory, so the check is inert until
#      `${CLAUDE_PLUGIN_ROOT}/scripts/guardian-verify.sh enable` creates it.
#      Without that opt-in this gate would block the very first commit of
#      every project that installs this plugin.
#
# WHY OPT-IN FOR CHECK 3: the guardian ceremony (orchestration-matrix.md) is a
# process this set describes but does not force. Enforcing the marker before a
# project has adopted the ceremony would make the set unusable.
# Checks 1 and 2 have no such dependency, so they are unconditional — a staged
# private key is wrong in every project, configured or not.
#
# Claude Code PreToolUse contract:
#   - stdin: { "tool_name", "tool_input": { "command" } }
#   - exit 0  -> ALLOW the tool call
#   - exit 2  -> BLOCK; stderr is fed back to Claude as the reason
#   - other   -> non-blocking error (the tool proceeds) — never relied on
#
# Fail-closed on an internal error, via the same EXIT-trap sentinel discipline
# as safety-gate.sh (bash 3.2 hands the trap $? == 0 on a `set -u` abort, so $?
# alone is unusable).
#
# NOT A SANDBOX. Same caveat as safety-gate.sh: constructed or quoted forms can
# evade the scan. It stops accidents, not a determined bypass.
#
# Tests: tests/test-guardian-gate.sh. Run after ANY edit.
# macOS bash 3.2 (no ${var^^}, no associative arrays, no mapfile).

set -euo pipefail

GATE_DECIDED=""
gate_exit_guard() {
  local rc=$?
  case "${GATE_DECIDED}" in
    allow|block) exit "${GATE_EXIT:-0}" ;;
    *)
      printf 'GUARDIAN GATE: internal error — crashed before reaching a decision. Failing closed.\n' >&2 || true
      printf 'Last status: %s. Fix the gate (tests/test-guardian-gate.sh reproduces it); do not bypass.\n' "${rc}" >&2 || true
      exit 2
      ;;
  esac
}
trap gate_exit_guard EXIT

GATE_EXIT=0
allow() { GATE_DECIDED=allow; GATE_EXIT=0; exit 0; }

# CLAUDE_PLUGIN_ROOT is set by Claude Code for a plugin's own hook
# invocations, the same variable hooks.json uses to locate this file. Guard
# it explicitly rather than let `set -u` turn a missing value into an
# internal-error crash: the gate's decision must never depend on it, only
# the remediation text below does.
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-}"
VERIFY_HINT="scripts/guardian-verify.sh"
MATRIX_HINT="docs/orchestration-matrix.md"
if [ -n "${PLUGIN_ROOT}" ]; then
  VERIFY_HINT="${PLUGIN_ROOT}/scripts/guardian-verify.sh"
  MATRIX_HINT="${PLUGIN_ROOT}/docs/orchestration-matrix.md"
fi
block() {
  printf 'GUARDIAN GATE — %s\n\n%s\n' "$1" "$2" >&2
  GATE_DECIDED=block; GATE_EXIT=2; exit 2
}

# --- read the tool call ------------------------------------------------------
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

command_match="${command_str//\\$'\n'/}"
command_match="$(printf '%s' "${command_match}" | tr '\t' ' ' | tr -s ' ')"

# --- is this a gated command? ------------------------------------------------
is_commit=0
is_pr=0
case " ${command_match} " in
  *" git commit "*|*" git commit"*) is_commit=1 ;;
esac
case "${command_match}" in
  "git commit"*) is_commit=1 ;;
  *"git commit "*) is_commit=1 ;;
  # Every shape this set actually opens a pull request with, one per host.
  # `pr-and-commits` supports GitHub, GitLab and Bitbucket, so a gate that knew
  # only `gh pr create` was silently inert for two of the three, and inert in
  # exactly the direction that matters: no verdict required before the PR.
  *"gh pr create"*)                    is_pr=1 ;;
  *"glab mr create"*)                  is_pr=1 ;;
  *"merge_request.create"*)            is_pr=1 ;;
  *"api.bitbucket.org"*"pullrequests"*) is_pr=1 ;;
esac
[ "${is_commit}" -eq 1 ] || [ "${is_pr}" -eq 1 ] || allow

# Everything below needs a git repo. Outside one, there is nothing to check.
git rev-parse --git-dir >/dev/null 2>&1 || allow

# --- 1. sensitive-path check (commit only) -----------------------------------
if [ "${is_commit}" -eq 1 ]; then
  # NUL-delimited so names with spaces or control characters cannot slip past
  # core.quotePath C-quoting. Deletions are exempt (--diff-filter=ACMR).
  sensitive=""
  while IFS= read -r -d '' p; do
    case "${p}" in
      .env.example|.env.sample|.env.template|*/.env.example|*/.env.sample|*/.env.template) continue ;;
    esac
    case "${p}" in
      .env|.env.*|*/.env|*/.env.*|*.env) sensitive="${sensitive}  ${p}"$'\n' ;;
      *.pem|*.key|*.p12|*.pfx)           sensitive="${sensitive}  ${p}"$'\n' ;;
      secrets/*|*/secrets/*)             sensitive="${sensitive}  ${p}"$'\n' ;;
    esac
  done < <(git diff --cached --name-only --diff-filter=ACMR -z 2>/dev/null || true)

  if [ -n "${sensitive}" ]; then
    block "SENSITIVE_PATH" "These staged paths look like secrets:

${sensitive}
OPERATIONAL_SAFETY.md Category E: a committed secret is public the moment it is
pushed, and rewriting history does not un-leak it. Unstage them, add them to
.gitignore, and put the real values in your local .env (never tracked).

If a path is genuinely safe (an example file under a name this check does not
recognise), rename it to .env.example / .env.sample / .env.template."
  fi
fi

# --- 2. commit -a / --all guard (commit only) --------------------------------
if [ "${is_commit}" -eq 1 ]; then
  has_all=0
  case "${command_match}" in *"--all"*) has_all=1 ;; esac
  if [ "${has_all}" -eq 0 ]; then
    # Any single-dash token containing 'a'. Deliberately over-matches: reading
    # every token cannot miss the flag, it can only over-block, and every
    # attempt to be cleverer here let a real `-a` through. Cost is a retype.
    set -f
    for w in ${command_match}; do
      case "${w}" in
        --*) : ;;
        -*a*) has_all=1 ;;
      esac
    done
    set +f
  fi
  if [ "${has_all}" -eq 1 ]; then
    if ! git diff --quiet 2>/dev/null; then
      block "COMMIT_ALL_FLAG" "This command auto-stages tracked changes (-a / --all) and the working tree
has unstaged tracked modifications.

Anything auto-staged at commit time was never shown to a review gate. Stage
deliberately instead:

  git add <paths>
  git commit -m \"...\"

This check over-matches on purpose — any single-dash flag containing 'a' trips
it, including one inside a quoted message or belonging to a chained command.
Split the chain or rephrase; the cost is a retype, and the alternative is
committing unreviewed content."
    fi
  fi
fi

# --- 3. guardian-pass marker (OPT-IN) ----------------------------------------
PASS_DIR=".claude/guardian-pass"
[ -d "${PASS_DIR}" ] || allow   # not enabled for this project — done.

head_sha="$(git rev-parse HEAD 2>/dev/null || true)"
if [ -z "${head_sha}" ]; then
  # No commits yet: there is nothing for a marker to describe.
  allow
fi

marker="${PASS_DIR}/${head_sha}.ok"
if [ ! -f "${marker}" ]; then
  block "GUARDIAN_PASS_MISSING" "No guardian pass recorded for HEAD (${head_sha}).

The guardian ceremony is enabled for this project (${PASS_DIR} exists), so a
commit or PR needs a verdict first. Run the guardians required by
${MATRIX_HINT} for this diff, then
record the result:

  ${VERIFY_HINT} pass

To turn the requirement off for this project, remove ${PASS_DIR}."
fi

# Freshness. A marker older than the TTL no longer describes the current work.
TTL="${GUARDIAN_PASS_TTL:-1800}"
mtime=""
if mtime="$(stat -c %Y "${marker}" 2>/dev/null)"; then :
elif mtime="$(stat -f %m "${marker}" 2>/dev/null)"; then :
else mtime=""; fi

now="$(date +%s)"
case "${mtime}" in
  ''|*[!0-9]*)
    block "GUARDIAN_PASS_UNREADABLE" "Could not read the modification time of ${marker}.

Failing closed: an unverifiable marker is not a pass. Re-run
${VERIFY_HINT} pass." ;;
esac
if [ "${mtime}" -gt "${now}" ]; then
  block "GUARDIAN_PASS_FUTURE" "${marker} is dated in the future.

Failing closed. A future marker would never go stale. Delete it and re-run
${VERIFY_HINT} pass."
fi
age=$(( now - mtime ))
if [ "${age}" -gt "${TTL}" ]; then
  block "GUARDIAN_PASS_STALE" "The guardian pass for HEAD is ${age}s old (TTL ${TTL}s).

Work has continued since the verdict, so it no longer describes what you are
about to commit. Re-run the guardians and then:

  ${VERIFY_HINT} pass"
fi

# Digest. The marker records the staged diff it was issued for; if the staged
# content changed since, the verdict does not cover it.
if [ "${is_commit}" -eq 1 ]; then
  recorded="$(sed -n 's/^staged_digest=//p' "${marker}" 2>/dev/null | head -n1 || true)"
  if [ -n "${recorded}" ]; then
    current="$(git diff --cached 2>/dev/null | shasum -a 256 2>/dev/null | awk '{print $1}' || true)"
    if [ -n "${current}" ] && [ "${recorded}" != "${current}" ]; then
      block "GUARDIAN_PASS_DIGEST_MISMATCH" "The staged diff changed after the guardian verdict was recorded.

  recorded: ${recorded}
  current:  ${current}

The pass covers the diff it was issued for, not this one. Re-run the guardians
and then: ${VERIFY_HINT} pass"
    fi
  fi
fi

allow
