---
name: pr-and-commits
description: "Use when writing commit messages, generating a PR description, or creating a pull request, the full flow from staged changes to a reviewable PR. Detects the origin remote and opens the PR on GitHub, Bitbucket, or GitLab. An unrecognised host still gets the branch, the commit, and a drafted description, and degrades to printed instructions for the PR itself instead of failing."
---

> **Resolving MCP tool names.** This skill names the connector tools by what they
> do, not by their exact identifier. Identifiers differ between connectors and
> change between versions, so a hardcoded one is wrong for most installs. Look up
> the actual name in the session's available tools before calling it, and if the
> connector is absent take the fallback path each step describes.

# Skill: PR & Commit Workflow

## When to use

Writing commit messages, generating PR descriptions, and creating pull
requests, the full flow from staged changes to a reviewable PR, with real
branch naming, a real commit, and a real PR opened on whichever host the
project actually uses.

> This skill reads the `origin` remote once, at the start of the flow, and
> keeps working whatever it finds. GitHub, Bitbucket, and GitLab each get
> their native create path. A host this skill does not recognise still gets
> every step up to the PR itself, branch, commit, push, drafted title and
> description, and at the point of opening the PR it prints the branch, the
> base, and the remote instead of guessing at an API it does not know. It
> never exits for not recognising a host, and it never reports a PR as open
> when nothing was created.

## Instructions

### Step 1: Detect the host and derive the repo slug

Read the remote once, this drives every host-specific choice later in the flow:

```bash
REMOTE="$(git remote get-url origin 2>/dev/null || true)"
if [ -z "$REMOTE" ]; then
  echo "No 'origin' remote. Add one, or open the pull request manually."
  exit 1
fi
case "$REMOTE" in
  *github.com*)    HOST=github ;;
  *bitbucket.org*) HOST=bitbucket ;;
  *gitlab*)        HOST=gitlab ;;
  *)               HOST=unknown ;;
esac
SLUG="$(printf '%s' "$REMOTE" \
  | sed -E -e 's#^git@([^:]+):#https://\1/#' -e 's#\.git$##' \
  | sed -E -e 's#^https?://[^/]+/##')"
echo "host=$HOST slug=$SLUG"
```

`sed -E` matters here and is not cosmetic. The `\?` optional-match syntax is a
GNU extension, macOS ships BSD `sed`, and `\?` silently fails to match there,
which leaves the host prefix stuck to the slug instead of erroring, an easy
miss unless the derivation is actually run rather than read. `-E` (extended
regex, with a plain `?`) parses identically on both, and is what the
worked examples below were verified against.

The only `exit` in this whole flow is the one above, and it fires because
there is no remote to push to at all, not because the host went
unrecognised. An unrecognised host still gets `HOST=unknown` and a slug, and
the flow continues.

Worked examples, the third is the one that actually needs checking:
- `git@github.com:agilno-tech/agilno-ai-engineering.git` → `agilno-tech/agilno-ai-engineering`
- `https://bitbucket.org/team/repo.git` → `team/repo`
- `git@gitlab.com:group/sub/repo.git` → `group/sub/repo`, a nested GitLab
  group keeps both path segments. A naive `basename` would keep only `repo`
  and silently drop the group.

---

### Step 2: Check the current branch

```bash
git branch --show-current
```

- Already on a feature or fix branch (not `main`, `develop`, or `release/*`):
  extract a ticket key using the pattern `[A-Z]+-\d+` (e.g. `PROJ-123`, `BC-7`).
  - No key in the name, and the project uses a tracker: ask the user for it.
  - No key in the name, and the project has no tracker: that is an ordinary
    outcome, not a problem to solve, proceed with a short description
    derived from the staged changes instead.
  - Skip to Step 3.
- On `main`, `develop`, or `release/*`: continue below to create a branch first.

---

### Step 3: Create a branch

Branch naming:
- Feature work: `feature/<ticket-key>/<short-description>`, or
  `feature/<short-description>` when there is no ticket key
- Bug fix: `fix/<ticket-key>/<short-description>`, or `fix/<short-description>`
- `<short-description>`: 2 to 5 words, lowercase, hyphen-separated, derived
  from the ticket title, or from the staged changes when there is no ticket

```bash
git checkout -b feature/<ticket-key-or-description>
```

---

### Step 4: Stage and commit

Check what is staged and unstaged:

```bash
git status
git diff --stat
```

If there are unstaged changes, ask the user which files to include before
staging anything. Never run `git add .` or `git add -A` without confirmation.

Commit message format, Conventional Commits:
- With a ticket key: `type(TICKET-KEY): short imperative description`
- Without one: `type(scope): short imperative description`
- Types: `feat`, `fix`, `refactor`, `docs`, `style`, `perf`, `chore`, `ci`,
  `build`, `test`
- Description: lowercase, imperative ("add", not "added"), under 72 chars total
- Body, when there is one, explains *why*, not *what*, the diff already shows what
- Footer, when there is one: `Refs: TICKET-KEY` only when the project uses a
  tracker and the key isn't already in the subject line, and `BREAKING
  CHANGE: <description>` whenever the commit breaks a public API or contract,
  tracker or no tracker, that footer is not tracker ceremony, it's the
  convention itself

Examples:
- `feat(PROJ-123): add search filter component`
- `fix(auth): prevent token refresh race condition`
- `refactor(PROJ-123): extract shared hook for form validation`

Do not add `Co-Authored-By` lines or EOF markers, write only the plain
commit message.

```bash
git commit -m "type(scope-or-ticket): short description"
```

---

### Step 5: Push the branch

```bash
git push -u origin <current-branch>
```

If the branch is already up to date on remote, the push is a no-op, proceed
to PR creation.

---

### Step 6: Bitbucket credentials, only when `$HOST` is `bitbucket`

GitHub authenticates through the already-logged-in `gh` CLI, and GitLab
authenticates through git's own transport, an SSH key or stored HTTPS
credentials. Neither needs a separate credential step here. Bitbucket has no
CLI equivalent of `gh`, its REST API needs its own token, so it keeps the
heavier path below. Skip this step entirely for `github` and `gitlab`.

macOS:
```bash
security find-internet-password -s "bitbucket.org" -g
```
Extract the `acct` (→ `$BB_USER`) and `password` (→ `$BB_PASS`) fields.

Linux / Windows, or if the keychain lookup fails: use `BITBUCKET_USERNAME`
and `BITBUCKET_APP_PASSWORD` env vars. If neither source yields credentials,
ask the user.

Write a temporary `.netrc` file so credentials never appear as shell arguments:
```bash
printf 'machine api.bitbucket.org login %s password %s\n' "$BB_USER" "$BB_PASS" \
  > /tmp/.bb_netrc && chmod 600 /tmp/.bb_netrc
```

**Token requirements:** the password must be an Atlassian API token **with
scopes** (`read:account`, `read:repository`, `read:pullrequest`,
`write:pullrequest`, Bitbucket app). Unscoped API tokens return 401 on
`api.bitbucket.org`.

Do **not** pre-check auth with `GET /2.0/user`, it can return 403 even with
a valid scoped token. Just attempt the PR creation (Step 9) and handle
errors there.

---

### Step 7: Target branch and PR context

**Target branch**, the branch this feature branch was created from. Resolve in order:

1. `CLAUDE.md`, a `defaultBranch` / `targetBranch` entry, if present
2. The branch the current branch diverged from, among the repo's long-lived
   branches, pick the one closest to HEAD (fewest commits between
   merge-base and branch tip):

   ```bash
   for b in dev develop main master; do
     git show-ref --verify --quiet "refs/remotes/origin/$b" \
       && echo "$b $(git rev-list --count "$(git merge-base HEAD "origin/$b")..origin/$b")"
   done | sort -k2 -n | head -1
   ```

   (e.g. if the repo's default working branch is `dev`, this yields `dev`, not `main`)

3. Fall back to `main`

Set `BASE` to whatever this resolves to.

**Gather context for the PR description:**

```bash
git fetch origin "$BASE"
git log "origin/$BASE...HEAD" --oneline
git diff "origin/$BASE...HEAD" --name-status
```

Draft:
- **Title**: `TICKET-KEY: Short imperative description` (under 70 chars) when
  there is a ticket key, otherwise a plain imperative description, same
  length limit
- **Summary**: 2 to 4 sentences on what changed and why
- **Changes**: bulleted list grouped by area (backend, frontend, infra, tests)
- **How to test**: manual or automated verification steps
- **Screenshots**: note where one is needed if the UI changed, rather than
  shipping a placeholder image
- **Risks & rollback**: anything reviewers should watch for
- **Related tickets**: only when the project uses a tracker

---

### Step 8: Quality gate check

If `/pre-push` has not been run yet in this session, ask before opening the PR:

> "pre-push hasn't been run yet, run it now before opening the PR, or proceed anyway?"

- If the user asks to run it, run `/pre-push` and report the result. If it
  finds Critical issues, ask whether to fix them first or proceed to the PR
  regardless.
- If the user says proceed anyway, continue to Step 9 without re-prompting.

If `/pre-push` already ran this session, skip this step silently. The absence of
`.claude/pre-push-rules.md` is not a reason to skip it: `pre-push` runs without
one and reports the narrower scope.

---

### Step 9: Open the pull request

Use `$HOST`, `$SLUG`, and `$BASE` resolved above.

```bash
case "$HOST" in
  github)
    gh pr create --fill --base "$BASE"
    # or, to use the fuller title and description drafted in Step 7:
    # gh pr create --title "<title>" --body-file <path-to-drafted-description> --base "$BASE"
    ;;
  gitlab)
    git push -o merge_request.create -o merge_request.target="$BASE" \
      -o merge_request.title="<title>" -o merge_request.description="<description>"
    # GitLab opens the MR as part of the push and prints its URL in the
    # push output, there is no separate create call.
    ;;
  bitbucket)
    # the API path below
    ;;
  unknown)
    BR="$(git branch --show-current)"
    echo "Unrecognised git host for origin: $REMOTE"
    echo "Branch: $BR"
    echo "Base:   $BASE"
    echo "Remote: $REMOTE"
    echo
    echo "No pull request was created, this host isn't one this skill knows how to call."
    echo "Two commands finish it by hand:"
    echo "  1) git push -u origin $BR"
    echo "  2) open $REMOTE in a browser and create a pull/merge request from"
    echo "     $BR into $BASE"
    ;;
esac
```

An unrecognised host is not asked about and not retried, it prints exactly
this and stops. Say plainly what happened, never claim a PR exists that does
not.

**Bitbucket, the API path.** Check if a reviewer is configured via
`BITBUCKET_PR_REVIEWER` env var. If set, include it, if not, omit the
`reviewers` field entirely.

```bash
# Without reviewer:
curl -s --netrc-file /tmp/.bb_netrc \
  -X POST \
  -H "Content-Type: application/json" \
  https://api.bitbucket.org/2.0/repositories/$SLUG/pullrequests \
  -d '{
    "title": "<title>",
    "description": "<description>",
    "source": { "branch": { "name": "<current-branch>" } },
    "destination": { "branch": { "name": "<target-branch>" } },
    "close_source_branch": true
  }'

# With reviewer (when BITBUCKET_PR_REVIEWER is set):
curl -s --netrc-file /tmp/.bb_netrc \
  -X POST \
  -H "Content-Type: application/json" \
  https://api.bitbucket.org/2.0/repositories/$SLUG/pullrequests \
  -d '{
    "title": "<title>",
    "description": "<description>",
    "source": { "branch": { "name": "<current-branch>" } },
    "destination": { "branch": { "name": "<target-branch>" } },
    "close_source_branch": true,
    "reviewers": [{ "account_id": "<BITBUCKET_PR_REVIEWER>" }]
  }'
```

Return the PR URL from the `links.html.href` field in the response.

**If the API returns 401** (invalid, expired, or unscoped token), tell the
user to create a scoped API token and update the keychain:

1. Go to <https://id.atlassian.com/manage-profile/security/api-tokens>
2. **Create API token with scopes** → app **Bitbucket** → scopes
   `read:account`, `read:repository`, `read:pullrequest`, `write:pullrequest`
3. Store it in the keychain:

   ```bash
   security add-internet-password -U -s "bitbucket.org" -a "<email>" -w "<token>"
   ```

   (On Linux/Windows, update the `BITBUCKET_APP_PASSWORD` env var instead.)

Then retry the PR creation.

---

### Step 10: Move the tracker ticket to In Review, if there is one

This step applies only when a ticket key was resolved in Step 2 **and**
Atlassian MCP is reachable. Either one missing, no ticket key, or no MCP,
means the project has no tracker in play here, and that is an ordinary
outcome. Skip the step and move on to Step 11 without commenting on it.

When both are present:

Fetch the current ticket status:
```
the Atlassian MCP **get issue** tool  →  fields.status.name
```

If the status is already `In Review` (or equivalent, `Code Review`,
`Under Review`), skip.

Otherwise fetch available transitions:
```
the Atlassian MCP **get transitions** tool  (issueIdOrKey: <TICKET-KEY>)
```

Find the transition whose name matches `In Review`, `Code Review`, or
`Under Review` (case-insensitive). If found, apply it:
```
the Atlassian MCP **transition issue** tool  (issueIdOrKey: <TICKET-KEY>, transitionId: <id>)
```

If no matching transition is found, this is a real signal about that
ticket's own workflow, not ceremony, so it is still worth a note:
> "Could not find an 'In Review' transition for <TICKET-KEY>, move it manually."

---

### Step 11: Clean up credentials

Only applies if Step 6 ran, that is, only on a Bitbucket remote.

```bash
rm -f /tmp/.bb_netrc
```

GitHub and GitLab never write this file, skip silently, there is nothing to remove.

---

## Inconsistency signals, always stop and ask

| Signal | What to ask |
|---|---|
| No ticket key found in branch name, and the project uses a tracker | "No ticket key found, provide the key to continue?" |
| No staged changes and no unstaged changes | "Nothing to commit, stage the relevant files first, or abort?" |
| Bitbucket remote, credentials not found in keychain or env vars | "No credentials found, provide your Atlassian email and a scoped API token?" |
| Bitbucket PR creation returns 401 | Walk the user through creating a scoped token (see Step 9), do not retry with the same credentials |
| PR already exists for this branch | "A PR already exists, show the existing PR link, or create a new one anyway?" |
| Push fails due to non-fast-forward | "Push rejected, pull and rebase first, or force push?" |

An unrecognised host is not on this table. It is not an inconsistency to ask
about, it is a normal, handled case, see Step 9.

---

## Notes

- Step 8 is the only point that runs `/pre-push` automatically-on-prompt,
  don't run it proactively elsewhere in this flow, and don't skip asking in
  Step 8 even if the user seems to be in a hurry.
- If a PR already exists for the branch, the create call will return an
  error, inform the user and provide the existing PR link if available.
- Never force-push unless the user explicitly requests it.
- Do **not** add any AI attribution to commit messages or PR descriptions,
  no "Co-Authored-By: Claude", no "Generated with Claude Code", no similar
  footers.
- Credential handling, Step 6, and its cleanup, Step 11, are Bitbucket-only.
  GitHub and GitLab need none of it.
- A host this skill does not recognise never fails silently and is never
  reported as an opened PR. It prints what running the create step would
  have needed and stops there, the two commands it would take are the
  branch push and opening the request by hand.
