#!/usr/bin/env bash
#
# safety-gate.sh — PreToolUse gate that turns OPERATIONAL_SAFETY.md Categories
# A (destructive), B (bypass), and F (state-changing) from prose into a
# deterministic permission prompt.
#
# WHY THIS EXISTS: Anthropic's prompting guidance is explicit that "must never
# happen without approval" constraints belong in deterministic hooks and
# permissions, not in natural-language instructions — an instruction is
# advisory, a hook is a guarantee. Before this gate, all 394 lines of
# OPERATIONAL_SAFETY.md relied on Claude reading and honoring them. Now the
# contract is physical: a matching command CANNOT run until the user approves
# it in the permission prompt.
#
# DECISION SEMANTICS — "ask", not "deny": OPERATIONAL_SAFETY.md does not forbid
# these actions; it forbids running them WITHOUT explicit user approval (the
# 5-step authorization pattern at the end of each category). PreToolUse JSON
# output with permissionDecision "ask" maps that doctrine exactly: the user sees
# the command plus the category citation and decides. A false positive costs one
# prompt; a false negative costs an incident — so the patterns OVER-match on
# purpose.
#
# NOT A SANDBOX. Quoted or constructed forms ($(echo rm) -rf, aliases, base64)
# still evade the match. This is an honest-actor guardrail against ACCIDENTAL
# destructive shapes, not a containment boundary. no-shortcuts-guardian Group 6
# catches the same shapes in committed files; this catches them at execution.
#
# Claude Code PreToolUse contract used here:
#   - stdin: { "tool_name", "tool_input": { "command" } }
#   - exit 0, empty stdout  -> no opinion (normal permission flow applies)
#   - exit 0, JSON stdout   -> hookSpecificOutput.permissionDecision "ask"
#                              forces the permission prompt with our reason
#   - exit 2                -> hard block. Reserved for internal crashes: a gate
#                              that cannot run is not a pass (fail-closed, per
#                              orchestration-matrix.md §7).
#
# DELIBERATE NON-MATCHES (each is a documented decision, not an oversight):
#   - Plain `git push` (Category D1). Category D is not one this gate claims.
#     Push approval is a conversational-process control, not a command-shape
#     control; gating it would prompt on every feature-branch push inside an
#     already-approved plan.
#   - B4 to B8 and F7 are patterns inside a FILE, not shapes of a command, so a
#     PreToolUse Bash hook cannot see them at all. no-shortcuts-guardian Groups
#     2 and 4 catch them in the diff. See docs/enforcement-layer.md for the
#     full 24-gated / 6-out-of-reach / 3-carve-out split.
#   - `npm install -g` (F2) and `kill -9` (F10). Both are routine local tooling
#     actions whose blast radius is the developer's own machine. If a project
#     wants them gated, add them — the pattern block is the only edit needed.
#   - `rm -rf` whose every path argument is a node_modules directory, in a
#     SIMPLE command (F4). Reinstalling dependencies is routine. The
#     simple-command condition matters: in a chained command a second
#     destructive segment could otherwise ride the first segment's exemption.
#
# Tests: tests/test-safety-gate.sh. Run after ANY edit to this file.
# Primary platform is macOS bash 3.2 (no ${var^^}, no associative arrays,
# no mapfile — keep it that way).

set -euo pipefail

# Fail CLOSED on an internal error. The sentinel is authoritative because bash
# 3.2 hands the EXIT trap $? == 0 on a `set -u` abort, so $? alone is unusable.
GATE_DECIDED=""
gate_exit_guard() {
  local rc=$?
  case "${GATE_DECIDED}" in
    allow|ask) exit 0 ;;
    *)
      printf 'SAFETY GATE: internal error — crashed before reaching a decision. Failing closed.\n' >&2 || true
      printf 'Last status: %s. Fix the gate (tests/test-safety-gate.sh reproduces it); do not bypass.\n' "${rc}" >&2 || true
      exit 2
      ;;
  esac
}
trap gate_exit_guard EXIT

allow() { GATE_DECIDED=allow; exit 0; }

# --- read the tool call from stdin ------------------------------------------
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

# --- normalise --------------------------------------------------------------
# Fold line continuations and tabs so a wrapped command scans like a flat one.
command_match="${command_str//\\$'\n'/}"
command_match="$(printf '%s' "${command_match}" | tr '\t' ' ' | tr -s ' ')"
# Shell separators isolated as their own tokens, so `x|bash`, `x;y` and `x&&y`
# scan identically to their spaced forms. In the sed replacement `&` means "the
# matched character", which is exactly what we want here.
pipe_match="$(printf '%s' "${command_match}" | sed 's/[|;&]/ & /g' | tr -s ' ')"
# Uppercase copy for case-insensitive SQL keywords (bash 3.2: tr, not ${var^^}).
upper_match="$(printf '%s' "${command_match}" | tr '[:lower:]' '[:upper:]')"

# --- decision emitters ------------------------------------------------------
# ask <category-item> <reason-sentence>
# The permission dialog already shows the command, so the reason carries the
# citation and the doctrine, not the command. The sentinel is set ONLY after a
# successful emit: if stdout is gone the decision would silently degrade to "no
# opinion" (fail-open), so a failed emit falls through to the crash trap.
ask() {
  local item="$1" why="$2" reason
  reason="OPERATIONAL_SAFETY.md ${item}: ${why} Explicit approval required (authorization pattern) — approve to run it, deny to stop."
  if command -v jq >/dev/null 2>&1; then
    jq -cn --arg r "${reason}" \
      '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"ask",permissionDecisionReason:$r}}'
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json,sys
print(json.dumps({"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":sys.argv[1]}}))' "${reason}"
  else
    # Static fallback — the reason is built only from literals above, but
    # without a JSON encoder we emit a fixed, known-safe string rather than
    # interpolating into JSON by hand.
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"OPERATIONAL_SAFETY.md gate: this command matches a Category A/B/F pattern; explicit approval required."}}\n'
  fi
  GATE_DECIDED=ask
  exit 0
}

# --- token helpers ----------------------------------------------------------
# has_word WORD — exact token match in the normalised command.
has_word() {
  local w
  set -f
  for w in ${command_match}; do
    if [ "${w}" = "$1" ]; then set +f; return 0; fi
  done
  set +f
  return 1
}

# has_short_flag_with CHAR — any single-dash token (not --long) containing CHAR,
# e.g. `-rf` for r, `-am` for a. Reading every token cannot miss a flag; it can
# only over-ask, which is the cheap direction.
has_short_flag_with() {
  local w
  set -f
  for w in ${command_match}; do
    case "${w}" in
      --*) : ;;
      -*"$1"*) set +f; return 0 ;;
    esac
  done
  set +f
  return 1
}

# has_token_substr TEXT — TEXT appears inside any token. Needed where a verb is
# glued to its command by a separator the shell does not split on:
# `migration:revert`, `migrate:rollback`, `--rollback` are each ONE token, so an
# exact-token match silently never fires on them. Found by the suite, not by
# reading, which is the whole reason the suite exists.
has_token_substr() {
  local w
  set -f
  for w in ${command_match}; do
    case "${w}" in
      *"$1"*) set +f; return 0 ;;
    esac
  done
  set +f
  return 1
}

# no_package_named NEUTRAL... is true when the caller named no package. Every
# token has to be the tool, the verb, a flag, or the operand of a flag that
# takes one. Anything left over is the package, and updating ONE named package
# is the documented RIGHT step, so only the bulk form asks.
#
# This is F5's original npm test, lifted out unchanged so every ecosystem asks
# the same question rather than growing its own answer to it.
#
# `-r requirements.txt` is the one shape where a bare token is not a package.
# pip spells its bulk upgrade exactly that way, so reading the file name as a
# package would make the bulk form look targeted and let it straight through.
no_package_named() {
  local w neutral=" $* " skip=0
  set -f
  for w in ${command_match}; do
    if [ "${skip}" -eq 1 ]; then skip=0; continue; fi
    case "${w}" in
      -r|--requirement) skip=1; continue ;;
      -*) continue ;;
    esac
    case "${neutral}" in
      *" ${w} "*) : ;;
      *) set +f; return 1 ;;
    esac
  done
  set +f
  return 0
}

# is_simple_command — no shell chaining/piping tokens. The node_modules
# carve-out applies ONLY to simple commands: in a compound command a second
# destructive segment could ride the first segment's exemption.
is_simple_command() {
  local w
  set -f
  for w in ${pipe_match}; do
    case "${w}" in
      ';'|'|'|'&') set +f; return 1 ;;
    esac
  done
  set +f
  return 0
}

# --- Category A — destructive -----------------------------------------------

# A11 bulk deletion driven by find. `-delete` and `-exec rm` reach the same blast
# radius as A1/A2 through a different verb, and a bare `find . -delete` carries no
# rm and no recursive flag for the checks below to see. Placed FIRST so that a
# `find -exec rm -rf` cites the rule that actually describes it.
if has_word "find"; then
  if has_word "-delete"; then
    ask "A11" "find -delete removes every path the expression matched; one wrong -name and the match set is not the one you pictured."
  fi
  if has_word "-exec" || has_word "-execdir"; then
    if has_word "rm" || has_word "unlink" || has_word "shred"; then
      ask "A11" "find -exec rm deletes by pattern across a whole tree; the expression decides the blast radius and nothing echoes it back first."
    fi
  fi
fi

# A1/A2 recursive rm. Gated on the recursive flag alone (with or without -f):
# the blast radius comes from recursion, not from skipping the prompt.
if has_word "rm"; then
  if has_short_flag_with "r" || has_short_flag_with "R" || has_word "--recursive"; then
    # node_modules carve-out: simple command, every path argument is a
    # node_modules directory -> routine dependency reinstall, no prompt.
    nm_exempt=1
    if is_simple_command; then
      path_args=0
      seen_rm=0
      set -f
      for w in ${command_match}; do
        if [ "${seen_rm}" -eq 0 ]; then
          [ "${w}" = "rm" ] && seen_rm=1
          continue
        fi
        case "${w}" in
          -*) : ;;
          *node_modules*) path_args=$((path_args + 1)) ;;
          *) nm_exempt=0 ;;
        esac
      done
      set +f
      [ "${path_args}" -gt 0 ] || nm_exempt=0
    else
      nm_exempt=0
    fi
    if [ "${nm_exempt}" -eq 0 ]; then
      ask "A1/A2" "recursive rm — one empty variable or a path outside the project is an irreversible delete."
    fi
  fi
fi

# A3 destructive SQL — matched case-insensitively anywhere in the command,
# including inside quoted -c strings (that is the intent, not a false positive).
case "${upper_match}" in
  *"DROP DATABASE"*|*"DROP TABLE"*|*"DROP SCHEMA"*|*TRUNCATE*)
    ask "A3" "destructive SQL (DROP/TRUNCATE) — irreversible data loss; requires an env check and a verified backup first."
    ;;
esac

# A12 unqualified DELETE or UPDATE. Without a WHERE clause these
# empty or rewrite the whole table, which is the TRUNCATE blast radius written a
# different way. The WHERE test is over the whole command, so two statements in
# one call where only the second is qualified will pass. That is a known limit of
# scanning a string instead of parsing SQL, and it errs toward not nagging.
case "${upper_match}" in
  *"DELETE FROM"*)
    case "${upper_match}" in
      *WHERE*) : ;;
      *) ask "A12" "DELETE FROM with no WHERE clause empties the entire table; requires an env check and a verified backup first." ;;
    esac
    ;;
esac
case "${upper_match}" in
  *"UPDATE "*" SET "*)
    case "${upper_match}" in
      *WHERE*) : ;;
      *) ask "A12" "UPDATE with no WHERE clause rewrites every row in the table; requires an env check and a verified backup first." ;;
    esac
    ;;
esac

# A4 force push.
if has_word "git" && has_word "push"; then
  if has_word "--force" || has_word "--force-with-lease" || has_short_flag_with "f"; then
    ask "A4" "force push — rewrites remote history and can lose other people's commits."
  fi
  # A leading + on a refspec forces that ref with no flag anywhere in the
  # command, so the flag checks above never see it. A bare `+` token, which is
  # how `find -exec ... {} +` ends, is excluded, and this block only runs on a
  # git push anyway.
  set -f
  for w in ${command_match}; do
    case "${w}" in
      '+') : ;;
      +*)
        set +f
        ask "A4" "a leading + on a refspec is a force push written without a flag, and it rewrites remote history the same way."
        ;;
    esac
  done
  set +f
fi

# A5 git reset --hard.
if has_word "git" && has_word "reset" && has_word "--hard"; then
  ask "A5" "git reset --hard — discards uncommitted and staged work irreversibly."
fi

# A6 git clean with force/dir flags; the documented RIGHT step (`git clean -nd`
# dry-run first) passes without a prompt.
if has_word "git" && has_word "clean"; then
  if ! has_word "--dry-run" && ! has_short_flag_with "n"; then
    if has_word "--force" || has_short_flag_with "f" || has_short_flag_with "d"; then
      ask "A6" "git clean — deletes untracked files forever; dry-run (-n) first, then approval."
    fi
  fi
fi

# A7 force-deleting a branch.
if has_word "git" && has_word "branch"; then
  if has_word "-D" || has_short_flag_with "D"; then
    ask "A7" "git branch -D — force-deletes a possibly-unmerged branch; its commits are gone."
  fi
fi

# A8 discarding working-tree changes. `git restore --staged` (unstage only) is
# safe and passes; `--worktree` or a plain restore touches the working tree.
if has_word "git" && has_word "checkout"; then
  if has_word "--" || has_word "."; then
    ask "A8" "git checkout -- / . — silently overwrites uncommitted changes; stash first."
  fi
fi
if has_word "git" && has_word "restore"; then
  if has_word "--worktree" || ! has_word "--staged"; then
    ask "A8" "git restore — silently overwrites uncommitted changes; stash first."
  fi
fi

# Category A (irreversible git operation): dropping stashed work. Not its own
# numbered item in OPERATIONAL_SAFETY.md, but squarely inside Category A's
# trigger ("any irreversible filesystem / database / git operation").
if has_word "git" && has_word "stash"; then
  if has_word "drop" || has_word "clear"; then
    ask "A (git)" "git stash drop/clear — stashed work is deleted irreversibly."
  fi
fi

# A10 docker volume destruction.
if { has_word "docker" && has_word "compose"; } || has_word "docker-compose"; then
  if has_word "down" && { has_word "-v" || has_word "--volumes"; }; then
    ask "A10" "compose down -v — deletes named volumes; a database volume is often shared across worktrees."
  fi
fi
if has_word "docker" && has_word "volume" && { has_word "rm" || has_word "prune"; }; then
  ask "A10" "docker volume rm/prune — persistent data in the volume is deleted."
fi
if has_word "docker" && has_word "system" && has_word "prune"; then
  ask "A10" "docker system prune — bulk-deletes images/containers/networks (and volumes with --volumes)."
fi

# --- Category B — bypass ----------------------------------------------------

if has_word "--no-verify"; then
  ask "B1" "--no-verify skips pre-commit/pre-push hooks (lint, secret scan, and any gate wired there)."
fi
# B1 short form. `-n` on git commit IS --no-verify, and the check above scanned
# only for the long spelling. Scoped to git commit because -n is a dry run on
# git clean and git push, and an ordinary flag on sort, grep and head. A commit
# message that happens to contain a bare `-n` token will also ask, which is the
# cheap direction.
if has_word "git" && has_word "commit" && has_short_flag_with "n"; then
  ask "B1" "git commit -n is --no-verify in short form; it skips the pre-commit hooks (lint, secret scan, and any gate wired there)."
fi

# --- Category B11, turning this set off -------------------------------------
# Every rule in this file points the gate at the project. These three point it
# at the gate. Each one stops the enforcement while leaving everything looking
# normal, which is the property that makes them worth a prompt. Placed above
# Category F so that core.hooksPath cites this rule rather than the generic F9.

# The guardian-pass requirement.
if has_token_substr "guardian-verify" && has_word "disable"; then
  ask "B11" "guardian-verify.sh disable removes the guardian-pass requirement, so commits and pull requests stop needing a verdict."
fi

# The path git reads its hooks from. One line here silently disables every hook
# in the repository, including the pre-push gate.
#
# Keyed on the setting alone, never on the verb. Requiring the words `git` and
# `config` caught one spelling and missed the two quieter ones, both verified to
# skip a pre-commit hook that otherwise refuses the commit:
#
#   git -c core.hooksPath=/dev/null commit         a per-command override
#   GIT_CONFIG_KEY_0=core.hooksPath ... git commit the same thing through the env
#
# Both are worse than the form that was caught, because `git config` at least
# leaves the setting behind in .git/config where somebody can find it later.
# Neither of these leaves anything at all. The cost of keying on the setting is
# that reading it also asks, which is the cheap direction and the same argument
# has_short_flag_with is built on.
if has_token_substr "core.hooksPath"; then
  ask "B11" "changing core.hooksPath points git away from the repository's own hooks, which turns off the pre-push gate for every future push."
fi

# The same setting written straight into the config file, which is the third way
# to the same place and carries no `core.hooksPath` token to match, because in
# the file the key sits under a [core] section as `hooksPath`. .git/config is
# untracked, so this leaves no trace in git status either.
if has_token_substr ".git/config"; then
  if has_word "rm" || has_word "mv" || has_word "tee" || has_word "truncate" || has_word "sed"; then
    ask "B11" "rewriting .git/config can set core.hooksPath under its [core] section, which turns off every hook in the repository."
  fi
  case "${command_match}" in
    *">"*)
      ask "B11" "redirecting output into .git/config can set core.hooksPath under its [core] section, which turns off every hook in the repository."
      ;;
  esac
fi

# The build-health config. Reading it is a read. Rewriting, moving or deleting
# it changes what the build-health gate will accept.
if has_token_substr "build-health.conf"; then
  if has_word "rm" || has_word "mv" || has_word "tee" || has_word "truncate" || has_word "sed"; then
    ask "B11" "removing or rewriting build-health.conf changes what the build-health gate enforces, and the gate cannot report a config it no longer has."
  fi
  case "${command_match}" in
    *">"*)
      ask "B11" "redirecting output over build-health.conf rewrites what the build-health gate enforces."
      ;;
  esac
fi
if has_word "--no-gpg-sign"; then
  ask "B2" "--no-gpg-sign bypasses commit signing."
fi
if has_word "--ignore-scripts"; then
  ask "B3" "--ignore-scripts skips package lifecycle scripts; native modules may silently break."
fi
if has_word "chmod" && { has_word "777" || has_word "0777"; }; then
  ask "B10" "chmod 777 — world-writable is a privilege-escalation vector; use minimal permissions."
fi

# --- Category F — state-changing --------------------------------------------

# F1 publishing to a registry; the documented RIGHT step (--dry-run) passes.
if { has_word "npm" || has_word "pnpm" || has_word "yarn"; } && has_word "publish"; then
  if ! has_word "--dry-run"; then
    ask "F1" "publish to a package registry — public and permanent (the registry cache keeps it forever)."
  fi
fi

# F8 piping a downloaded script straight into a shell.
if has_word "curl" || has_word "wget"; then
  prev=""
  set -f
  for w in ${pipe_match}; do
    if [ "${prev}" = "|" ]; then
      case "${w}" in
        sh|bash|zsh|*/sh|*/bash|*/zsh)
          set +f
          ask "F8" "piping a downloaded script into a shell — arbitrary unreviewed code execution; download and read it first."
          ;;
      esac
    fi
    prev="${w}"
  done
  set +f
fi

# F9 global git config.
if has_word "git" && has_word "config" && has_word "--global"; then
  ask "F9" "git config --global affects every repo on this machine; use --local."
fi

# F5 bulk dependency update. Updating ONE named package is the documented RIGHT
# step, so only the bulk form asks: `npm update` with no package argument, and
# `audit fix`, which rewrites whatever it decides to.
if { has_word "npm" || has_word "pnpm" || has_word "yarn"; }; then
  if has_word "audit" && has_word "fix"; then
    ask "F5" "audit fix rewrites dependency versions in bulk and can pull a breaking major; update one at a time and run the tests between."
  fi
  if has_word "update" || has_word "upgrade"; then
    no_package_named npm pnpm yarn update upgrade \
      && ask "F5" "updating every dependency at once hides which upgrade broke what; update one by one, test, and commit per dependency."
  fi
fi

# F5 in the other ecosystems this set ships skills for. The same question, asked
# with each tool's own spelling of it. Without these, F5 is structurally inert on
# a Python, Rust, Go or PHP project, which is most of what the kit claims to
# support.
if { has_word "pip" || has_word "pip3"; } && has_word "install" \
   && { has_word "--upgrade" || has_word "-U"; } \
   && no_package_named pip pip3 install; then
  ask "F5" "upgrading every pinned dependency at once hides which upgrade broke what; upgrade one by one, test, and commit per dependency."
fi

if has_word "poetry" && has_word "update" && no_package_named poetry update; then
  ask "F5" "poetry update with no package resolves the whole lock file at once; update one by one, test, and commit per dependency."
fi

if has_word "cargo" && has_word "update" && no_package_named cargo update; then
  ask "F5" "cargo update with no package rewrites every version in Cargo.lock; use -p to update one crate, test, and commit per crate."
fi

if has_word "composer" && has_word "update" && no_package_named composer update; then
  ask "F5" "composer update with no package updates every requirement at once; name the package, test, and commit per dependency."
fi

# `go get -u ./...` names a package path, so the leftover-token test would read
# `./...` as a targeted argument. It is the opposite, it is the marker of the
# bulk form, so it counts as neutral here. `all` is the same shape.
if has_word "go" && has_word "get" && has_word "-u" \
   && no_package_named go get ./... all; then
  ask "F5" "go get -u across the whole module tree upgrades every dependency at once; upgrade one module path at a time, test, and commit per module."
fi

# F6 removing a dependency. The documented RIGHT step greps for usage first, and
# the gate cannot see whether that happened, so it asks.
#
# `go mod tidy` is deliberately NOT here. It removes only what the compiler has
# already proved unused, so the usage question F6 exists to ask is one the tool
# has answered for itself.
if { has_word "npm" || has_word "pnpm" || has_word "yarn" \
     || has_word "pip" || has_word "pip3" || has_word "pipenv" \
     || has_word "poetry" || has_word "cargo" || has_word "composer"; } \
   && { has_word "uninstall" || has_word "remove" || has_word "rm"; }; then
  ask "F6" "removing a dependency without grepping its usage first leaves imports that fail only at runtime."
fi

# B9 forcing a merge past the checks that exist to stop it.
if has_word "gh" || has_word "glab"; then
  if has_word "--admin" || has_word "--auto"; then
    ask "B9" "merging with --admin or --auto overrides the required checks and reviews; fix what fails, or escalate if the gate is misconfigured."
  fi
fi
case "${command_match}" in
  *"branches/"*"/protection"*)
    ask "B9" "changing branch protection removes a control everyone else relies on."
    ;;
esac

# A9 / F3 rolling a database migration backwards. Migration commands are
# project-specific, so this matches the shapes the common tools use rather than
# claiming to know the project's own script name.
if has_token_substr "migrat" || has_word "alembic" || has_word "knex" \
   || has_word "typeorm" || has_word "goose" || has_word "dbmate"; then
  # `down` is matched as a whole token on purpose: as a substring it would fire
  # on `download` and on `shutdown`, and a gate that cries wolf gets switched off.
  if has_word "down" || has_token_substr "downgrade" || has_token_substr "revert" \
     || has_token_substr "rollback" || has_token_substr "undo"; then
    ask "A9/F3" "rolling a migration backwards drops whatever the forward migration created; production is forward-only, so this needs a backup and a new forward migration instead."
  fi
fi

allow
