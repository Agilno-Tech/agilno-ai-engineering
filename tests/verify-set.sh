#!/usr/bin/env bash
#
# verify-set.sh, the deterministic gate for this repo.
#
# Runs on every change and blocks every push. It exists because this set was
# assembled from two private repositories, and the two failure modes that
# matter cannot be caught by reading. A client identifier surviving into a
# public repo, and a template placeholder surviving into a plugin that has no
# init step to fill it in.
#
# Exit 0 means the set is publishable. Any FAIL line means it is not.

set -uo pipefail
cd "$(cd "$(dirname "$0")/.." && pwd)" || exit 2

fail=0
bad() { printf 'FAIL  %s\n' "$*"; fail=1; }
ok()  { printf 'ok    %s\n' "$*"; }
warn() { printf 'WARN  %s\n' "$*"; }

# ------------------------------------------------------------- 0. file list
# The content scans run over what a push would publish, which is NOT the same as
# what happens to be sitting on disk. `git ls-files --cached --others
# --exclude-standard` is exactly that set. Every tracked file, plus new untracked
# files that are not ignored.
#
# Both halves of that matter. Ignored scratch is invisible, because it will never
# be published, and the build's own review artifacts live under an ignored path.
# A file you just created and have not staged yet is still visible, because you
# are about to publish it, and that is the case where a leaked client name would
# otherwise sail through.
#
# Two ways NOT to write this, both tried and both wrong:
#   find .            walks the working tree, so any stray untracked artifact
#                     raises a false alarm. A gate that cries wolf gets switched
#                     off, and takes the real checks with it.
#   grep -r -- "$t" . --exclude=...
#                     the `--` ends option parsing, so every flag after it is
#                     read as a filename. It looks like it works, prints "No such
#                     file or directory" twice, and excludes nothing at all.
#
# This script scans itself like every other file, and it must pass. Nothing here
# names a real client term, in code or in a comment, which is the whole reason the
# term list lives in an ignored file. An earlier draft excluded this script from
# its own scan and that exclusion was a blind spot, not a convenience. It let a
# real identifier sit in a public file while the gate reported clean.
FILES=()
while IFS= read -r f; do
  FILES+=("$f")
done < <(git ls-files --cached --others --exclude-standard 2>/dev/null)

# ---------------------------------------------------------------- 1. tokens
# Placeholders are legal nowhere. project-kit/ used to be exempt, because it was
# a template and an init skill filled its placeholders in. That skill is gone,
# the kit is copied and edited by hand, and the exemption went with it. So the
# check now covers every file, and it is what stops the fill mechanism growing
# back: the moment anything reintroduces a placeholder, the push is refused.
leaked=""
if [ ${#FILES[@]} -gt 0 ]; then
  leaked="$(grep -lE '\{\{[A-Z_]+\}\}' "${FILES[@]}" 2>/dev/null || true)"
fi
if [ -n "$leaked" ]; then
  bad "template placeholders in the set:"
  printf '        %s\n' $leaked
else
  # Deliberately worded without the literal pattern. This script is scanned by
  # its own checks, so a message that shows the syntax it hunts for would report
  # itself. The rule generalises. A gate that reads itself may not contain a
  # specimen of what it looks for.
  ok "no template placeholders anywhere in the set"
fi

# ------------------------------------------------- 2. forbidden identifiers
#
# The term list is deliberately NOT written into this file. This script ships
# publicly, and a list of client names with their internal system identifiers is
# exactly the material the gate exists to keep out of a public repo. A blocklist
# that ships publishes the blocklist, which means it publishes the clients.
#
# So the list lives in an ignored local file. A gate that does nothing when its
# input is absent is worse than no gate, because the output still reads like
# approval, so the absent case must never be silent.
#
# It must also never be a dead end. Anyone who clones the public repo has no
# local list, and failing outright there would mean a contributor cannot pass
# the repo's own gate on a clean checkout, and cannot push at all through
# .githooks/pre-push. So a missing local list falls back to the public example
# and says so on every run. The scan still happens, against a weaker list, and
# nobody can mistake which list ran.
#
# Explicit beats both: set FORBIDDEN_TERMS_FILE to point anywhere. CI does that.
#
# Format, one term per line. Blank lines and # comments ignored. A leading `w:`
# makes the term whole-word, which is what the short acronyms need so they do not
# match inside ordinary words.
TERMS_FILE="${FORBIDDEN_TERMS_FILE:-tests/forbidden-terms.local}"
TERMS_FALLBACK=0
if [ ! -f "$TERMS_FILE" ] && [ -z "${FORBIDDEN_TERMS_FILE:-}" ] && [ -f tests/forbidden-terms.example ]; then
  TERMS_FILE=tests/forbidden-terms.example
  TERMS_FALLBACK=1
fi
if [ ! -f "$TERMS_FILE" ]; then
  bad "term list missing at $TERMS_FILE, so this gate cannot run"
  bad "        copy it from the private workspace, or set FORBIDDEN_TERMS_FILE"
  bad "        see tests/forbidden-terms.example for the format"
else
  if [ "$TERMS_FALLBACK" -eq 1 ]; then
    warn "no tests/forbidden-terms.local, scanning against the public example instead."
    warn "      The example is a format demonstration, not the real list. If you"
    warn "      have the private list, put it at tests/forbidden-terms.local, or"
    warn "      point FORBIDDEN_TERMS_FILE at it."
  fi
  # The one exclusion this script allows itself, and only by exact path. The
  # public example is a tracked file whose entire content is specimen terms, so
  # scanning it against itself reports the demonstration as a leak, every term,
  # every run. It is the same rule section 1 already states: a gate that reads
  # itself may not contain a specimen of what it looks for.
  #
  # This is NOT the blind spot the comment above warns about. That one exempted
  # a whole script from scanning. This exempts two files whose reason for
  # existing is to hold the pattern, and it names them literally so the
  # exemption cannot widen by accident.
  TERMS_SELF="tests/forbidden-terms.example"
  SCAN_FILES=()
  for f in ${FILES[@]+"${FILES[@]}"}; do
    case "$f" in "$TERMS_SELF"|"$TERMS_FILE") continue ;; esac
    SCAN_FILES+=("$f")
  done

  scan() {  # scan <grep-flags> <term>
    [ ${#SCAN_FILES[@]} -gt 0 ] || return 0
    grep "$1" -e "$2" "${SCAN_FILES[@]}" 2>/dev/null || true
  }
  nterms=0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|\#*) continue ;; esac
    case "$line" in
      w:*) t="${line#w:}"; flags="-ilw" ;;
      *)   t="$line";      flags="-il"  ;;
    esac
    nterms=$((nterms + 1))
    # Content.
    h="$(scan "$flags" "$t")"
    [ -n "$h" ] && { bad "forbidden term '$t' in the content of:"; printf '        %s\n' $h; }
    # Paths too. A file named after a client leaks the client even when its
    # content is spotless, and the content scan cannot see a filename.
    # The marker has to reach this grep as well. It is the same flag, forgotten
    # in a third place, which is how a short code matches inside a longer path.
    case "$line" in
      w:*) pflags="-iw" ;;
      *)   pflags="-i"  ;;
    esac
    p="$(printf '%s\n' ${FILES[@]+"${FILES[@]}"} | grep $pflags -e "$t" 2>/dev/null || true)"
    [ -n "$p" ] && { bad "forbidden term '$t' in the path of:"; printf '        %s\n' $p; }
  done < "$TERMS_FILE"
  [ "$nterms" -gt 0 ] || bad "$TERMS_FILE has no terms in it"

  # ------------------------------------------------- 2b. commit metadata
  # Content and paths are not the only way an identifier reaches a public repo.
  # Author and committer lines are permanent, they are published with the history,
  # and no file scan can see them. This is the third channel and it is the easiest
  # one to forget, because nothing you can open in an editor shows it.
  idents="$(git log --all --format='%an <%ae>%n%cn <%ce>' 2>/dev/null | sort -u)"
  if [ -n "$idents" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in ''|\#*) continue ;; esac
      # The w: marker has to reach the grep, not just get stripped off the term.
      # Drop it and a short code starts matching inside longer ordinary words.
      case "$line" in
        w:*) t="${line#w:}"; mflags="-iw" ;;
        *)   t="$line";      mflags="-i"  ;;
      esac
      m="$(printf '%s\n' "$idents" | grep $mflags -e "$t" 2>/dev/null || true)"
      if [ -n "$m" ]; then
        bad "forbidden term '$t' in commit author or committer metadata:"
        printf '%s\n' "$m" | sed 's/^/        /'
      fi
    done < "$TERMS_FILE"
  fi

  # ------------------------------------------------- 2c. history content
  # Every check above reads the current tree. History is what a push actually
  # publishes, and deleting a file in a later commit does NOT remove it from the
  # repository. A term that was committed once and removed afterwards still sits
  # in a blob, and the current-tree scans report ok the whole time. This is the
  # channel that cost this repository a full history rewrite before its first
  # push, so it is checked on every run from now on.
  #
  # `$revs` is deliberately unquoted. git grep needs one argument per revision,
  # and this script is bash, where unquoted expansion word-splits. Measured well
  # under a second for the whole term list.
  revs="$(git rev-list --all 2>/dev/null)"
  if [ -n "$revs" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in ''|\#*) continue ;; esac
      # Same rule as 2b. git grep takes -w, and without it a short code
      # matches inside ordinary English and the gate cries wolf.
      case "$line" in
        w:*) t="${line#w:}"; gflags="-I -i -l -w" ;;
        *)   t="$line";      gflags="-I -i -l"    ;;
      esac
      # Same exclusion as the content scan, applied to the `<rev>:<path>` lines
      # git grep emits. Every historical blob of the example file is the example
      # file, and reporting 14 copies of the demonstration is noise that buries
      # a real hit.
      hits="$(git grep $gflags -e "$t" $revs 2>/dev/null | grep -v ":${TERMS_SELF}\$" || true)"
      if [ -n "$hits" ]; then
        n="$(printf '%s\n' "$hits" | wc -l | tr -d ' ')"
        bad "forbidden term '$t' in committed history, which a push would publish"
        bad "        $n blob(s), showing up to 8, the rest are the same problem"
        printf '%s\n' "$hits" | head -8 | sed 's/^/        /'
      fi
    done < "$TERMS_FILE"
  fi
fi
[ "$fail" -eq 0 ] && ok "no forbidden identifiers in content, paths or history ($nterms terms from $TERMS_FILE)"

# ------------------------------------------------------- 3. house voice
# Agilno's writing rule bans the long dash. The machine-level guard only fires on
# editor writes, so anything that arrives by copy walks straight past it, which is
# how every migrated file in this repo got here.
#
# Scope is deliberately narrow for now, Ante's call. Documentation a person reads
# is held to the rule. Agent-facing prompt files keep their source punctuation
# until a later pass, because rewriting roughly 1800 instances inside working
# review gates buys style at the cost of risk. Widen this list when that pass
# happens, do not widen it quietly.
DASH="$(printf '\342\200\224')"
voice=""
for f in README.md CLAUDE.md SECURITY.md; do
  [ -f "$f" ] && grep -q -- "$DASH" "$f" 2>/dev/null && voice="$voice $f"
done
if [ -d docs ]; then
  for f in docs/*.md; do
    [ -f "$f" ] || continue
    grep -q -- "$DASH" "$f" 2>/dev/null && voice="$voice $f"
  done
fi
if [ -n "$voice" ]; then
  bad "long dash in documentation a person reads, house voice forbids it:"
  printf '        %s\n' $voice
else
  ok "house voice holds in the documentation"
fi

# ------------------------------------------------- 4. kit pointers resolve
# The kit is copied into somebody's project, so a pointer inside it has to land
# somewhere real. Two destinations are legitimate. A file the kit itself carries,
# which becomes a file in their project, or a document in this plugin repository,
# which they read here. Anything else is a dead pointer in the most-read file of
# a template, and it was inherited wholesale from a repository with a different
# layout, so it is not a rare accident.
if [ -d project-kit ]; then
  dead=""
  for f in $(find project-kit -name '*.md' -o -name '*.sh' -o -name '*.yml' 2>/dev/null); do
    for p in $(grep -ohE 'docs/[a-zA-Z0-9_/.-]+\.md' "$f" 2>/dev/null | sort -u); do
      [ -e "project-kit/$p" ] && continue
      [ -e "$p" ] && continue
      dead="$dead $f->$p"
    done
  done
  if [ -n "$dead" ]; then
    bad "the kit points at documents that exist in neither the kit nor this repo:"
    printf '        %s\n' $dead
  else
    ok "every kit pointer resolves"
  fi
fi

# --------------------------------------------- 5. no private-source artefacts
# This set was assembled from two private repositories and their internal layout
# is not ours to publish. These three paths existed only there. A reference to
# one is both a pointer to nothing and a mention of a private planning artefact
# in a public repository, and the kit-pointer check above cannot see it because
# that check only walks project-kit.
#
# Content and path, both. A file whose own path sits under one of these
# directories is the same leak as one that mentions them, and it would sail past
# a content-only check while carrying perfectly innocuous text. That omission has
# now been made three times in this script, in the forbidden-term check, the
# placeholder check and here, so it is written down rather than remembered.
#
# Same rule as section 1's brace pattern, for both the path test and the content
# test. The three paths are built from a variable at run time rather than
# spelled out contiguously in this file, so this script does not carry a
# literal specimen of what it searches for and fail itself the moment the
# check is written.
SL="/"
PRIVPAT="manifest${SL}PLAN|skills-library${SL}|\\.template${SL}"
priv=""
for f in ${FILES[@]+"${FILES[@]}"}; do
  case "$f" in tests/forbidden-terms.example) continue ;; esac
  case "$f" in
    manifest${SL}*|skills-library${SL}*|.template${SL}*) priv="$priv $f(path)"; continue ;;
  esac
  grep -qE "$PRIVPAT" "$f" 2>/dev/null \
    && priv="$priv $f"
done
if [ -n "$priv" ]; then
  bad "reference to a private source repository's internals:"
  printf '        %s\n' $priv
else
  ok "no private source artefacts referenced"
fi

# ------------------------------------------------------------- 3. structure
for d in .claude-plugin hooks agents skills tests scripts docs evals project-kit; do
  [ -d "$d" ] || bad "missing directory: $d"
done
for f in .claude-plugin/plugin.json .claude-plugin/marketplace.json \
         hooks/hooks.json LICENSE NOTICE README.md CLAUDE.md SECURITY.md \
         project-kit/README.md project-kit/docs/README.md; do
  [ -f "$f" ] || bad "missing file: $f"
done

# ---------------------------------------------------------------- 4. skills
sk=0
for d in skills/*/; do
  [ -d "$d" ] || continue
  n="$(basename "$d")"
  sk=$((sk + 1))
  case "$n" in
    *-agent|*-skill) bad "skill '$n' carries a type suffix" ;;
  esac
  if [ ! -f "$d/SKILL.md" ]; then
    bad "skills/$n has no SKILL.md"
    continue
  fi
  # Frontmatter must open on line 1 and carry name and description.
  [ "$(head -1 "$d/SKILL.md")" = "---" ] \
    || bad "skills/$n/SKILL.md does not open with frontmatter"
  fname="$(sed -n '1,10{s/^name:[[:space:]]*//p;}' "$d/SKILL.md" | head -1 \
    | tr -d '"' | tr -d "'" | tr -d '\r')"
  [ -n "$fname" ] || bad "skills/$n/SKILL.md has no name field"
  [ "$fname" = "$n" ] \
    || bad "skills/$n/SKILL.md name is '$fname', must match the directory"
  grep -qE '^description:[[:space:]]*.+' "$d/SKILL.md" \
    || bad "skills/$n/SKILL.md has no description field"
  # Old-generation shape. These skills predate Agent Skills and are written as
  # templates a human pastes into a chat and fills in. A skill has no blank to
  # fill, the task arrives in the conversation, so a fill-in slot here is not a
  # style preference, it is a leftover from a delivery mechanism that is gone.
  # Frontmatter alone does not make a skill modern, which is why this check
  # reads the body.
  if grep -qE '^## Prompt template|^## Prompt$|\[DESCRIBE |\[LIST ' "$d/SKILL.md"; then
    bad "skills/$n/SKILL.md still carries a paste-and-fill prompt template"
  fi
  # A skill that refuses to run because it did not recognise a git host is
  # broken on arrival for everyone using a different one, including on this
  # repository's own remote. Detecting a host to choose a command is correct.
  # Exiting because the host is not one specific forge is not. An unknown host
  # degrades to instructions.
  if grep -qE '!=[[:space:]]*\*(bitbucket\.org|github\.com|gitlab)' "$d/SKILL.md"; then
    bad "skills/$n/SKILL.md refuses to run unless the remote is one specific host"
  fi
done
# The exact count is a deliberate tripwire, not laziness. README.md, CLAUDE.md
# and the layout table all state this number, so adding a skill has to be a
# conscious act that updates them together. A minimum would let the set and its
# own description drift apart quietly, which is the failure this gate exists to
# prevent everywhere else.
[ "$sk" -eq 34 ] && ok "34 skills" || bad "expected 34 skills, found $sk"

# -------------------------------------------------------------- 5. guardians
g=0
for f in agents/*.md; do
  [ -f "$f" ] || continue
  g=$((g + 1))
  n="$(basename "$f" .md)"
  case "$(basename "$f")" in
    *-guardian.md) ;;
    *) bad "agents/$(basename "$f") does not end in -guardian.md" ;;
  esac

  # The verdict contract, checked because it is load-bearing rather than
  # stylistic. evals/lib/parse-verdict.mjs is fail-closed: a verdict with no
  # Status line parses as FAIL, and orchestration-matrix.md then treats that as
  # a failed gate. A guardian that documents some other output shape therefore
  # cannot pass, ever, and the failure looks like a real finding rather than a
  # broken contract. One guardian shipped in exactly that state.
  grep -qE "^Guardian: ${n}\$" "$f" || bad "agents/${n}.md never emits 'Guardian: ${n}'"
  grep -qE "^Status: " "$f"         || bad "agents/${n}.md has no Status line, the parser reads that as FAIL"
  grep -qE "^Blocking: " "$f"       || bad "agents/${n}.md has no Blocking line"

  # Every guardian is one of two classes. Hard-block guardians block on any
  # finding and carry no Materiality section on purpose. Every other guardian
  # must define what counts as a finding for it, or it reports everything and
  # trains the reader to skim.
  case "$n" in
    security-guardian|no-shortcuts-guardian)
      grep -q "^# Materiality" "$f" \
        && bad "agents/${n}.md is a hard-block guardian and must not scope materiality" ;;
    *)
      grep -q "^# Materiality" "$f" \
        || bad "agents/${n}.md has no # Materiality section and is not a hard-block guardian" ;;
  esac
done
# Exact for the same reason as the skill count above.
[ "$g" -eq 8 ] && ok "8 guardians, each with the verdict contract and a class" \
  || bad "expected 8 guardians, found $g"

# ------------------------------------------------------------------ 6. gates
h=0
for f in hooks/*-gate.sh; do
  [ -f "$f" ] || continue
  h=$((h + 1))
  [ -x "$f" ] || bad "$f is not executable"
done
[ "$h" -eq 3 ] && ok "3 gates" || bad "expected 3 gates, found $h"

t=0
for f in tests/test-*-gate.sh; do
  [ -f "$f" ] || continue
  t=$((t + 1))
done
[ "$t" -eq 3 ] && ok "3 gate tests" || bad "expected 3 gate tests, found $t"

# Every gate the manifest declares must exist, and vice versa.
for f in hooks/*-gate.sh; do
  [ -f "$f" ] || continue
  grep -q "$(basename "$f")" hooks/hooks.json \
    || bad "$(basename "$f") is not declared in hooks/hooks.json"
done
if [ -f hooks/hooks.json ] && grep -q 'CLAUDE_PROJECT_DIR' hooks/hooks.json; then
  bad "hooks.json uses CLAUDE_PROJECT_DIR, must be CLAUDE_PLUGIN_ROOT"
fi

# ---------------------------------------- 6b. every test is wired into CI
# A test nothing runs reports nothing while looking like coverage, which is
# worse than no test, because the row in the table reads as a promise. Six of
# these sat unrun and passing until somebody counted them by hand. Counting
# them by hand is exactly the kind of rule this repository argues is a wish, so
# the gate counts them instead and the next unrun test fails here.
#
# Naming the file in any step is enough. Asserting one step per test would
# forbid grouping several into one `run:` block, which is the readable way to
# write them.
# Both runners are checked, and for different failures. A test missing from the
# workflow runs nowhere automatic. A test missing from the pre-push hook runs
# only after the push, which is how a red main happens: the author sees a clean
# local gate, pushes, and finds out from CI. Requiring both keeps the two lists
# from drifting apart, so widening one is not a thing anyone has to remember.
CI_WORKFLOW=".github/workflows/verify.yml"
PRE_PUSH=".githooks/pre-push"
for runner in "$CI_WORKFLOW" "$PRE_PUSH"; do
  if [ ! -f "$runner" ]; then
    bad "$runner is missing, so it runs none of these suites"
    continue
  fi
  # Comments are stripped before the search, and the reason is the whole point
  # of this check. Searching the raw file asks whether the name is MENTIONED.
  # A step deleted but left behind in a comment satisfies that and runs nothing,
  # which is the same "a check that cannot fail looks like a pass" shape this
  # section exists to catch. Verified by planting exactly that.
  #
  # Residual limit, stated rather than left to be discovered: a filename inside
  # a step's `name:`, or inside a message the hook prints, would still count.
  # Parsing the YAML to isolate `run:` blocks is the complete answer and is more
  # machinery than a shell gate should carry. Comments are where this actually
  # goes wrong.
  runner_body="$(sed 's/[[:space:]]#.*$//; s/^[[:space:]]*#.*$//' "$runner")"
  unrun=""
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    printf '%s\n' "$runner_body" | grep -qF "$f" || unrun="${unrun} $f"
  done < <(find tests evals \( -name 'test-*.sh' -o -name '*.test.mjs' \) 2>/dev/null \
             | sed 's|^\./||' | sort)
  if [ -n "$unrun" ]; then
    bad "named in no step of $runner, so it does not run there:${unrun}"
  else
    ok "every test is named in $runner"
  fi
done

# ------------------------------------------------------------------- 7. json
for f in .claude-plugin/plugin.json .claude-plugin/marketplace.json hooks/hooks.json; do
  [ -f "$f" ] || continue
  python3 -c "import json,sys;json.load(open(sys.argv[1]))" "$f" 2>/dev/null \
    || bad "$f is not valid JSON"
done

# The two manifests duplicate name, version, description and licence. Nothing
# else keeps them in step, and the realistic failure is a version bumped in one
# and forgotten in the other, so the catalogue advertises a version that is not
# what installs. Cheap to check, embarrassing to ship.
if [ -f .claude-plugin/plugin.json ] && [ -f .claude-plugin/marketplace.json ]; then
  drift="$(python3 -c 'import json
p = json.load(open(".claude-plugin/plugin.json"))
e = json.load(open(".claude-plugin/marketplace.json"))["plugins"][0]
for k in ("name", "version", "description", "license"):
    if p.get(k) != e.get(k):
        print("%s: plugin.json=%r marketplace.json=%r" % (k, p.get(k), e.get(k)))' 2>/dev/null)"
  if [ -n "$drift" ]; then
    bad "the two plugin manifests disagree:"
    printf '        %s\n' "$drift"
  else
    ok "plugin.json and marketplace.json agree"
  fi
fi

# ------------------------------------------------------------------ verdict
echo
if [ "$fail" -eq 0 ]; then
  echo "PASS  the set is publishable"
else
  echo "STOP  fix every FAIL above before committing or pushing"
fi
exit "$fail"
