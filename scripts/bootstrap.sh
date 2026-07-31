#!/usr/bin/env bash
#
# bootstrap.sh, wire this repository's own git hooks and prove they fire.
#
# .githooks/pre-push runs tests/verify-set.sh and refuses a push that fails it.
# Git does not look in .githooks. It looks in .git/hooks, and .git/ is not
# tracked, so a fresh clone carries the hook as a file that nothing ever runs.
# One line of config fixes that, and until somebody runs it this repository's
# push gate is exactly the kind of unenforced rule the set argues against.
#
# Safe to run more than once. It sets config and checks things, it changes no
# tracked file.
#
# Usage:  bash scripts/bootstrap.sh
# Exit:   0 = hooks wired and verified, 1 = something is wrong and it says what.

set -uo pipefail
cd "$(cd "$(dirname "$0")/.." && pwd)" || exit 1

fail=0
ok()  { printf 'ok    %s\n' "$*"; }
bad() { printf 'FAIL  %s\n' "$*"; fail=1; }

git rev-parse --git-dir >/dev/null 2>&1 || {
  printf 'FAIL  not a git repository, nothing to wire\n'
  exit 1
}

# 1. The hook directory has to exist before pointing git at it, otherwise this
#    script "succeeds" and silently disables the hooks git was already running.
if [ ! -d .githooks ]; then
  bad ".githooks/ does not exist, refusing to point git at a missing directory"
  exit 1
fi

# 2. Wire it.
git config core.hooksPath .githooks
configured="$(git config --get core.hooksPath 2>/dev/null || true)"
if [ "${configured}" = ".githooks" ]; then
  ok "core.hooksPath = .githooks"
else
  bad "core.hooksPath is '${configured}', expected .githooks"
fi

# 3. A hook without the executable bit is a hook git skips without a word, which
#    looks identical to a hook that passed.
for h in .githooks/*; do
  [ -f "${h}" ] || continue
  if [ -x "${h}" ]; then
    ok "${h} is executable"
  else
    chmod +x "${h}" 2>/dev/null || true
    if [ -x "${h}" ]; then
      ok "${h} was not executable, fixed"
    else
      bad "${h} is not executable and could not be made so"
    fi
  fi
done

# 4. Prove the gate the hook depends on can actually run here. A wired hook that
#    fails on its first real push teaches people to reach for --no-verify.
if [ ! -x tests/verify-set.sh ]; then
  bad "tests/verify-set.sh is missing or not executable, so the pre-push hook cannot run"
else
  if ./tests/verify-set.sh >/dev/null 2>&1; then
    ok "tests/verify-set.sh passes, so a push would go through"
  else
    printf 'WARN  tests/verify-set.sh does not pass right now.\n'
    printf '      The hook is wired correctly. Run ./tests/verify-set.sh to see why,\n'
    printf '      and note that without tests/forbidden-terms.local it scans against\n'
    printf '      the public example list instead.\n'
  fi
fi

printf '\n'
if [ "${fail}" -eq 0 ]; then
  printf 'PASS  hooks wired. `git push` now runs tests/verify-set.sh first.\n'
  exit 0
fi
printf 'STOP  fix the FAIL lines above; the push gate is not wired.\n'
exit 1
