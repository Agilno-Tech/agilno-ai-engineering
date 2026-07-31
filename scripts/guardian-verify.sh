#!/usr/bin/env bash
#
# guardian-verify.sh — records and inspects guardian-pass markers for
# hooks/guardian-gate.sh.
#
# A marker asserts: "the guardians required by the orchestration matrix ran for
# HEAD, against this exact staged diff, and none returned FAIL." The gate reads
# it; this script writes it.
#
# The marker is deliberately dumb. It cannot verify that guardians actually ran
# — only the orchestrator knows that. What it CAN do is make a verdict expire
# (TTL) and stop it silently covering a diff it was never issued for (digest).
# Those two together are what make the marker worth having.
#
# Usage:
#   guardian-verify.sh enable    Turn the requirement on for this project.
#   guardian-verify.sh disable   Turn it off (removes the marker directory).
#   guardian-verify.sh status    Show whether it is enabled and the HEAD marker.
#   guardian-verify.sh digest    Print the current staged-diff digest.
#   guardian-verify.sh pass      Record a pass for HEAD + the current staged diff.
#
# macOS bash 3.2 compatible.

set -euo pipefail

PASS_DIR=".claude/guardian-pass"

die() { printf 'guardian-verify: %s\n' "$1" >&2; exit 1; }

git rev-parse --git-dir >/dev/null 2>&1 || die "not inside a git repository"

staged_digest() {
  git diff --cached 2>/dev/null | shasum -a 256 2>/dev/null | awk '{print $1}'
}

cmd="${1:-status}"

case "${cmd}" in
  enable)
    mkdir -p "${PASS_DIR}"
    cat > "${PASS_DIR}/.gitignore" <<'EOF'
# Guardian pass markers are local verdicts about a local working tree.
# They must never travel to another machine — a marker from someone else's
# checkout would assert a review that did not happen here.
*
!.gitignore
EOF
    printf 'Guardian pass requirement ENABLED.\n'
    printf '  %s created (markers are gitignored — they are local verdicts).\n' "${PASS_DIR}"
    printf '  git commit / gh pr create now require: guardian-verify.sh pass\n'
    ;;

  disable)
    if [ -d "${PASS_DIR}" ]; then
      rm -rf "${PASS_DIR}"
      printf 'Guardian pass requirement DISABLED (%s removed).\n' "${PASS_DIR}"
    else
      printf 'Already disabled (%s does not exist).\n' "${PASS_DIR}"
    fi
    ;;

  digest)
    d="$(staged_digest)"
    [ -n "${d}" ] || die "could not compute a staged digest (is anything staged?)"
    printf '%s\n' "${d}"
    ;;

  pass)
    [ -d "${PASS_DIR}" ] || die "not enabled — run: guardian-verify.sh enable"
    head_sha="$(git rev-parse HEAD 2>/dev/null || true)"
    [ -n "${head_sha}" ] || die "no commits yet; nothing to record a pass against"
    d="$(staged_digest)"
    marker="${PASS_DIR}/${head_sha}.ok"
    {
      printf 'head=%s\n' "${head_sha}"
      printf 'staged_digest=%s\n' "${d}"
      printf 'recorded_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
      printf 'recorded_by=%s\n' "${USER:-unknown}"
    } > "${marker}"
    printf 'Guardian pass recorded.\n'
    printf '  head:   %s\n' "${head_sha}"
    printf '  digest: %s\n' "${d:-<empty staged diff>}"
    printf '  ttl:    %ss (override with GUARDIAN_PASS_TTL)\n' "${GUARDIAN_PASS_TTL:-1800}"
    ;;

  status)
    if [ ! -d "${PASS_DIR}" ]; then
      printf 'Guardian pass requirement: DISABLED\n'
      printf '  The gate still enforces the staged-secret and commit -a checks.\n'
      printf '  Enable the full ceremony with: guardian-verify.sh enable\n'
      exit 0
    fi
    printf 'Guardian pass requirement: ENABLED\n'
    head_sha="$(git rev-parse HEAD 2>/dev/null || true)"
    if [ -z "${head_sha}" ]; then
      printf '  No commits yet.\n'; exit 0
    fi
    marker="${PASS_DIR}/${head_sha}.ok"
    if [ ! -f "${marker}" ]; then
      printf '  HEAD %s: NO PASS RECORDED\n' "${head_sha}"; exit 0
    fi
    if mtime="$(stat -c %Y "${marker}" 2>/dev/null)"; then :
    elif mtime="$(stat -f %m "${marker}" 2>/dev/null)"; then :
    else mtime=""; fi
    age="?"
    [ -n "${mtime}" ] && age=$(( $(date +%s) - mtime ))
    printf '  HEAD %s: pass recorded (%ss ago, TTL %ss)\n' "${head_sha}" "${age}" "${GUARDIAN_PASS_TTL:-1800}"
    recorded="$(sed -n 's/^staged_digest=//p' "${marker}" | head -n1 || true)"
    current="$(staged_digest)"
    if [ "${recorded}" = "${current}" ]; then
      printf '  digest: matches the current staged diff\n'
    else
      printf '  digest: MISMATCH — staged content changed since the verdict\n'
    fi
    ;;

  *)
    die "unknown command '${cmd}' (enable | disable | status | digest | pass)"
    ;;
esac
