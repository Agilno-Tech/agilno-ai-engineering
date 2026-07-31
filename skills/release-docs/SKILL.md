---
name: release-docs
description: "Use when shipped work needs to reach a features page as a user-facing release note, at a release, or after a meaningful push during MVP."
---

> **Resolving MCP tool names.** This skill names the connector tools by what they
> do, not by their exact identifier. Identifiers differ between connectors and
> change between versions, so a hardcoded one is wrong for most installs. Look up
> the actual name in the session's available tools before calling it, and if the
> connector is absent take the fallback path each step describes.

# Skill: Release Docs

## When to use

It's time to publish what shipped, in plain language, for Marketing and the
client: gather everything merged since the last run, pull context from the
tracker, and write the update.

> Distinct from `doc-consistency-guardian`, which audits the whole
> documentation corpus for drift and never writes a word. This skill writes
> the release note itself: a new page section, drafted from merged work and
> its tickets, shown to the user for confirmation before anything publishes.

Run this from the **FE repo** whenever docs need publishing, on a prod release or after a
meaningful dev push during MVP.

## Usage

```
release-docs
release-docs since=2026-04-01
release-docs since=v1.2.0
```

---

## Instructions

### 1. Read config from CLAUDE.md

Read the following fields from `CLAUDE.md` in the current repo:

- `siblingRepoPath`, relative path to the sibling (BE) repo, e.g. `../project-be`
- `lastReleaseDocsDate`, ISO timestamp of the last successful run (may not exist yet)
- `confluenceFeaturePageId`, Confluence page ID to update, if the project publishes there

If `confluenceFeaturePageId` is missing and the project does use Confluence, tell the user
to run `project-context` first to create the page, or ask where else the content should go.
If the project has no Confluence space at all, skip straight to generating the content in
Steps 5 to 10 and hand it to the user directly at the end instead of publishing it, per the
fallback in Step 11.

### 2. Resolve the "since" date

Use the first that applies:

1. `since=` argument passed by the user
2. `lastReleaseDocsDate` from CLAUDE.md
3. Ask the user: "No previous run found. Enter a date (YYYY-MM-DD), tag, or leave blank to fetch all merged PRs."

### 3. Detect the host and derive repo slugs

Run in the current repo, same detection `pr-and-commits` uses:
```bash
REMOTE="$(git remote get-url origin 2>/dev/null || true)"
if [ -z "$REMOTE" ]; then
  echo "No 'origin' remote."
else
  case "$REMOTE" in
    *github.com*)    HOST=github ;;
    *bitbucket.org*) HOST=bitbucket ;;
    *gitlab*)        HOST=gitlab ;;
    *)               HOST=unknown ;;
  esac
  SLUG="$(printf '%s' "$REMOTE" \
    | sed -E -e 's#^git@([^:]+):#https://\1/#' -e 's#\.git$##' \
    | sed -E -e 's#^https?://[^/]+/##')"
fi
```

No remote, or `$HOST=unknown`: the API fetch in Step 5 doesn't apply. Ask the user for the
list of merged work directly instead, titles and descriptions of what shipped, or a `git log`
range, and continue from Step 6 using ticket IDs parsed from that instead of from an API
response. This is an ordinary outcome, not a failure, this skill's job is the release note, not
the fetch mechanism behind it.

How proven each path is: the Bitbucket calls in Step 5 are what this set runs on
daily, the `gh` calls are exercised on this repository's own remote, and the
`glab` calls are written from GitLab's documented API and have not been run
against a live GitLab instance here.

Run in the sibling repo, if there is one, same detection again:
```bash
git -C <siblingRepoPath> remote get-url origin
```

The slug derivation strips the host prefix and the `.git` suffix the same way for all three
hosts:
- SSH: `git@bitbucket.org:workspace/repo.git` gives `workspace/repo`
- SSH: `git@github.com:org/repo.git` gives `org/repo`
- HTTPS: `https://bitbucket.org/workspace/repo.git` gives `workspace/repo`
- A nested GitLab group, `git@gitlab.com:group/sub/repo.git`, gives `group/sub/repo`, both
  path segments survive

### 4. Get credentials, only for `bitbucket`

**macOS:**
```bash
security find-internet-password -s "bitbucket.org" -g
```
Extract `acct` (to `$BB_USER`) and `password` (to `$BB_PASS`).

**Linux/Windows, or if the keychain lookup fails:** use `BITBUCKET_USERNAME` and
`BITBUCKET_APP_PASSWORD` env vars. If neither yields credentials, ask the user.

`github` authenticates through the already-logged-in `gh` CLI, `gitlab` through the
already-logged-in `glab` CLI (or a `GITLAB_TOKEN` personal access token if `glab` isn't
installed). Neither needs this keychain/env-var/netrc dance, Bitbucket keeps it because it has
no first-party CLI of its own.

Write a temporary .netrc file so Bitbucket credentials never appear as shell arguments:
```bash
printf 'machine api.bitbucket.org login %s password %s\n' "$BB_USER" "$BB_PASS" \
  > /tmp/.bb_netrc && chmod 600 /tmp/.bb_netrc
```

### 5. Fetch merged PRs from both repos

For each repo (current + sibling), per its own `$HOST`, the two repos can be on different hosts:

```bash
case "$HOST" in
  bitbucket)
    # GET https://api.bitbucket.org/2.0/repositories/$SLUG/pullrequests
    #   ?state=MERGED&q=updated_on>="<since-date>"
    #   &fields=values.id,values.title,values.description,values.source.branch.name,values.merge_commit
    #   &pagelen=50
    # curl --netrc-file /tmp/.bb_netrc, paginate if `next` is present
    ;;
  github)
    gh pr list --repo "$SLUG" --state merged --search "merged:>=<since-date>" \
      --json number,title,body,headRefName,mergeCommit --limit 200
    ;;
  gitlab)
    glab api "projects/$SLUG/merge_requests?state=merged&updated_after=<since-date>&per_page=100" \
      --paginate
    ;;
esac
```

If `$HOST` is `unknown`, or there is no remote at all, this whole step doesn't apply for that
repo, fall back to the Step 3 ask (a pasted list of merged work, or a `git log` range) for it.

From each PR, extract:
- Ticket ID from **title** using pattern `[A-Z]+-\d+` (e.g. `PROJ-123: Add chat feature` gives `PROJ-123`)
- Ticket ID from **branch name** as fallback (`feature/PROJ-123/chat` gives `PROJ-123`)
- **PR description**, keep as supplementary context

### 6. Deduplicate ticket IDs

Combine ticket IDs from both repos (or from the pasted list, in the no-recognised-host
fallback, a different condition from having no issue tracker, see Step 7).
Remove duplicates. Skip any ID that cannot be parsed from either title or branch name.

### 7. Fetch tracker details for each ticket, if there is a tracker

For each unique ticket ID:

```
the Atlassian MCP **get issue** tool  ->  summary, description, acceptance criteria
the Atlassian MCP **remote issue links** tool  ->  linked issues
```

Also check the `parent` field for Epic name, use Epic name as the feature heading when available.

If there's no tracker, or Atlassian MCP is unavailable, use the PR titles and descriptions
gathered in Step 5 as the only source for each feature instead, and say so in the summary.

### 8. Group tickets into features

- Tickets linked to each other in the tracker (BE + FE pair) become one combined feature entry
- Tickets under the same Epic become grouped under the Epic name
- Unlinked single ticket becomes a standalone entry

Use the Epic name (or ticket summary for standalone tickets) as the feature heading.

### 9. Fetch the current page, if there is one to update

```
the Atlassian MCP **get page** tool  (pageId = confluenceFeaturePageId)
```

Parse the existing feature headings so you can update existing sections and append new ones, don't wipe the whole page. Skip this step entirely if the project has no Confluence page, there is nothing to merge against yet.

### 10. Generate updated content

Write for a **Marketing and Project Client audience**, non-technical, focused on what the feature does and why it matters.

For each feature:
- **Heading**: Epic name or ticket summary (consistent across releases)
- **Body**: 2 to 4 sentences on what it is, what users can do with it, key capabilities
- Use the tracker description and AC as primary source; PR descriptions for supplementary detail
- Avoid technical terms, implementation details, or code references

Page structure:
```
# {Project Name}, Features
Last updated: {today's date}

## {Feature Name}
{User-friendly description}

## {Feature Name}
...
```

For features already on the page: update the section if new work improves or extends it. For new features: append.

### 11. Confirm before publishing

If the project has no Confluence space, there is nothing to confirm publishing to, show the
generated content to the user directly (in chat, or written to a file) and stop here, skip
Steps 12 and 13.

Otherwise: this page is externally visible to Marketing and the Project Client, show the full
generated content (or a diff against the current page from step 9) and ask:

> "Publish this to Confluence? (yes / edit / cancel)"

- **yes**, continue to step 12.
- **edit**, take the requested changes, regenerate, and ask again.
- **cancel**, stop here. Do not update Confluence or `lastReleaseDocsDate`.

Do not publish without an explicit "yes", this is the only mandatory skill that pushes
AI-drafted content straight to an externally-visible page, so it does not get the
implicit trust other skills' local file edits do.

### 12. Update Confluence

```
the Atlassian MCP **update page** tool
```

Use the generated content as the full page body.

### 13. Update CLAUDE.md

Write the current UTC timestamp to `lastReleaseDocsDate` in `CLAUDE.md`:

```
lastReleaseDocsDate: 2026-05-27T14:00:00Z
```

If the field already exists, replace it. If not, add it to the skill config block
at the end of the file. If there is no config block at all, which is the case for
a `CLAUDE.md` copied from the project kit and never run through
`project-context`, create one at the end of the file:

```
<!-- AI skill config, do not remove -->
lastReleaseDocsDate: 2026-05-27T14:00:00Z
```

Append only. Never rewrite a section of `CLAUDE.md` you did not create.

Confirm to the user: how many tickets were processed, how many features were added/updated, and the destination (Confluence page URL, or "not published, shown above" if there's no Confluence space).

### 14. Clean up credentials

Only applies if either repo's `$HOST` was `bitbucket`, that is the only path that writes this file.

```bash
rm -f /tmp/.bb_netrc
```

Skip silently otherwise.
