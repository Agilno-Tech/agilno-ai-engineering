#!/usr/bin/env bash
# The fixture project contract must be fully filled in. A blank fact makes a
# guardian ask a question instead of returning a verdict, and an unscoreable
# fixture is worse than an absent one because it looks like a failure.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1

fails=0
bad() { echo "  FAIL  $*"; fails=$((fails + 1)); }
ok()  { echo "  ok    $*"; }

C=evals/fixture-project/CLAUDE.md
E=evals/fixture-project/.env.example

[ -f "$C" ] || bad "missing $C"
[ -f "$E" ] || bad "missing $E"

# Every row of the Project facts table must carry a value. A row reads
# "| Fact | Value |", so an unfilled row ends with a pipe, a run of spaces and
# a closing pipe.
if [ -f "$C" ]; then
  if grep -qE '^\| *[A-Za-z].*\| *\|$' "$C"; then
    bad "Project facts table still has an empty cell"
  else
    ok "Project facts table is filled in"
  fi

  for fact in "Ownership model" "Ownership key" "UI language" "End user"; do
    grep -qE "^\| *${fact} *\|" "$C" || bad "contract has no '${fact}' row"
  done
  ok "required facts present"
fi

if [ -f "$E" ]; then
  grep -qE '^[A-Z][A-Z0-9_]*=' "$E" || bad "$E declares no variables"
  ok "env allowlist declares variables"
fi

echo
if [ "$fails" -gt 0 ]; then echo "FAILED ($fails)"; exit 1; fi
echo "PASSED"
