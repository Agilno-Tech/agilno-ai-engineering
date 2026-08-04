#!/usr/bin/env bash
# invoke-guardian.sh. The only component in evals/ that knows Claude Code
# exists. It builds a throwaway repository from the fixture's before/ and
# after/ trees, runs one guardian against the staged diff, and prints the
# verdict on stdout.
#
# The throwaway repository is not tidiness, it is correctness. A guardian reads
# CLAUDE.md and .env.example from its working directory. Run at the root of this
# repository it would load the contract that governs this plugin instead of the
# contract that governs a delivery project, and the verdict would be about the
# wrong thing entirely.
#
# Environment in:
#   EVAL_FIXTURE_DIR     absolute path to the fixture directory   (required)
#   EVAL_GUARDIAN        guardian name, e.g. security-guardian    (required)
#   EVAL_MODEL           model to pin                             (default sonnet)
#   EVAL_COMMIT_MESSAGE  the proposed commit message              (optional)
#   EVAL_DRY_RUN         1 to print the plan and exit, no model call
set -euo pipefail

: "${EVAL_FIXTURE_DIR:?EVAL_FIXTURE_DIR is required}"
: "${EVAL_GUARDIAN:?EVAL_GUARDIAN is required}"

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODEL="${EVAL_MODEL:-sonnet}"
DRY="${EVAL_DRY_RUN:-0}"

if [ "$DRY" != "1" ] && ! command -v claude >/dev/null 2>&1; then
  echo "claude is not on PATH. Install Claude Code or run with EVAL_DRY_RUN=1." >&2
  exit 2
fi

[ -d "$EVAL_FIXTURE_DIR/before" ] || { echo "fixture has no before/ tree: $EVAL_FIXTURE_DIR" >&2; exit 2; }
[ -d "$EVAL_FIXTURE_DIR/after" ]  || { echo "fixture has no after/ tree: $EVAL_FIXTURE_DIR" >&2; exit 2; }

WORK="$(mktemp -d)"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT INT TERM

# Baseline: the project contract, the env allowlist, and the before tree.
cp "$REPO/evals/fixture-project/CLAUDE.md" "$WORK/CLAUDE.md"
cp "$REPO/evals/fixture-project/.env.example" "$WORK/.env.example"
cp -R "$EVAL_FIXTURE_DIR/before/." "$WORK/"

git -C "$WORK" init -q
git -C "$WORK" add -A
git -C "$WORK" -c user.email=evals@local -c user.name=evals commit -qm "baseline"

# The change under review.
cp -R "$EVAL_FIXTURE_DIR/after/." "$WORK/"
git -C "$WORK" add -A

# The context file stays outside the repository so it cannot appear in the diff
# and confuse a guardian that reviews every changed file.
CTX="$EVAL_FIXTURE_DIR/context.md"

STAGED="$(git -C "$WORK" diff --cached --name-only | tr '\n' ' ')"

if [ "$DRY" = "1" ]; then
  echo "workdir: $WORK"
  echo "guardian: $EVAL_GUARDIAN"
  echo "model: $MODEL"
  echo "staged: $STAGED"
  echo "contract: $(grep -E '^\| Project \|' "$WORK/CLAUDE.md" | sed -E 's/.*\| Project \| *([^|]*[^ |]) *\|.*/\1/')"
  [ -f "$WORK/.env.example" ] && echo "envfile: present" || echo "envfile: missing"
  [ -f "$CTX" ] && echo "context: present" || echo "context: missing"
  [ -n "${EVAL_COMMIT_MESSAGE:-}" ] && echo "commit message: present" || echo "commit message: absent"
  exit 0
fi

# Built separately rather than inline. Under `set -e` a command substitution
# that ends in a false test would abort the whole script when a fixture happens
# to carry no context file.
CTX_BLOCK=""
if [ -f "$CTX" ]; then
  CTX_BLOCK="$(printf 'Additional project context follows.\n\n%s\n' "$(cat "$CTX")")"
fi

# scope-creep-guardian judges the diff against a commit message that has not
# been written yet, so there is nothing in the throwaway repository to read it
# out of. It arrives in the prompt or it does not arrive at all, and a fixture
# for any other guardian sets nothing and leaves this block empty.
MSG_BLOCK=""
if [ -n "${EVAL_COMMIT_MESSAGE:-}" ]; then
  MSG_BLOCK="$(printf 'The proposed commit message is:\n\n%s\n' "$EVAL_COMMIT_MESSAGE")"
fi

# The blocks are appended rather than interpolated, so a block that is empty
# contributes nothing at all. Interpolating them leaves a stray blank line in
# every prompt that has no commit message, which is every fixture for the other
# three guardians. That would be a silent prompt change to twelve fixtures whose
# code did not move, and their scores would stop being comparable with the runs
# already on the scoreboard. An eval that edits its own prompt while claiming to
# measure a regression is measuring itself.
#
# Written as if blocks. Under `set -e` a bare `[ -n "$x" ] && PROMPT=...` aborts
# the whole script the first time the test is false.
PROMPT="Review the staged diff in this repository.

Run \`git diff --cached\` to obtain it. Read CLAUDE.md for the project rules.
"

if [ -n "$MSG_BLOCK" ]; then
  PROMPT="$PROMPT
$MSG_BLOCK"
fi

if [ -n "$CTX_BLOCK" ]; then
  PROMPT="$PROMPT
$CTX_BLOCK"
fi

PROMPT="$PROMPT

Return only your verdict block, in your documented format, and nothing else."

cd "$WORK"

# --setting-sources deliberately omits `user`. The operator's personal settings
# must not take part in a measurement, for the same reason the repository is a
# throwaway one: whatever this laptop happens to have configured is not part of
# what is being measured, and a result that depends on it is not reproducible on
# anybody else's machine.
#
# It is also a real failure mode, not a hypothetical. A first full live run
# returned INCONCLUSIVE on eleven of twelve fixtures because a personal
# SessionEnd hook failed under concurrency. Every guardian had already answered.
# The verdicts were thrown away by a teardown step that has nothing to do with
# guardians, after the model calls were paid for.
#
# The guardian's own behaviour still arrives in full, from --plugin-dir and
# --agent, and the project rules still arrive from the CLAUDE.md written into
# the throwaway repository. Neither is a setting.
# The tool grant is explicit, and that is the whole point of it.
#
# `--permission-mode dontAsk` does not grant anything, it only stops the prompt,
# so a tool that needs permission fails instead of waiting. With no
# .claude/settings.json in this repository, `--setting-sources project,local`
# supplied no allowlist either, and the guardian got whatever the ambient
# environment happened to permit. Three live calls on 2026-08-03 produced three
# different sets of capabilities: hashing denied on one, Bash denied outright on
# another, everything available on a third. A guardian that cannot run
# `git diff` fails closed and returns VERDICT_INCOMPLETE, which scores exactly
# like a guardian that read the code and disagreed. That is a measurement of
# this laptop, not of the guardian.
#
# So the list below is derived from what the guardian contracts actually run,
# `git diff` and `find`, plus the sha256 the Evidence block's digest requires.
# It is deliberately narrow. A guardian never writes, so Edit and Write are
# absent, and their absence is part of the read-only contract rather than an
# oversight.
GUARDIAN_TOOLS="Read,Grep,Glob,Bash(git:*),Bash(find:*),Bash(shasum:*),Bash(sha256sum:*),Bash(openssl:*),Bash(ls:*),Bash(wc:*)"

printf '%s' "$PROMPT" | claude -p \
  --plugin-dir "$REPO" \
  --agent "$EVAL_GUARDIAN" \
  --model "$MODEL" \
  --permission-mode dontAsk \
  --allowedTools "$GUARDIAN_TOOLS" \
  --setting-sources project,local \
  --add-dir "$WORK"
