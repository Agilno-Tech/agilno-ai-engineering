---
name: check-ac
description: "Use when a branch is ready to move forward and its acceptance criteria need checking against the linked ticket before it does."
---

> **Resolving MCP tool names.** This skill names the connector tools by what they
> do, not by their exact identifier. Identifiers differ between connectors and
> change between versions, so a hardcoded one is wrong for most installs. Look up
> the actual name in the session's available tools before calling it, and if the
> connector is absent take the fallback path each step describes.

# Skill: Check Acceptance Criteria

## When to use

A branch looks done and needs its acceptance criteria verified against the
linked ticket before it goes to review or PR.

> Distinct from `spec-alignment-guardian` and `implementation-guardian`, which
> are automatic gates with fixed rules. This is the invoked pass that asks
> whether the acceptance criteria are met, reasoned over a diff rather than
> matched against a checklist.

## Usage

- `check-ac` runs the AC check.
- `check-ac no` runs the same check, kept only for backwards compatibility
  with the argument the source skill accepted.

## Instructions

1. Get the current branch name:

   ```
   git branch --show-current
   ```

   Extract the ticket ID. It follows the pattern `[A-Z]+-\d+` anywhere in the branch name
   (e.g. `feature/PROJ-123/increase-image-number` gives `PROJ-123`, `fix/BC-12/auth-bug` gives `BC-12`).

   If no ticket ID is found and the project has a tracker, inform the user and stop. If the
   project has no tracker at all, skip straight to step 3 and ask the user to paste the
   acceptance criteria directly, then continue from step 4 with those.

2. Fetch the issue using the Atlassian MCP **get issue** tool:

   - issueIdOrKey: the extracted ticket ID (e.g. `PROJ-123`)

   If Atlassian MCP is unavailable, tell the user and offer the same fallback as step 1: ask
   them to paste the acceptance criteria directly rather than blocking the whole check on the
   tracker being reachable.

   Extract from the response:
   - `fields.summary`, the ticket title
   - `fields.description`, full description (acceptance criteria are usually listed here)
   - `fields.status.name`, current status

   Parse out the acceptance criteria. They may be:
   - A section explicitly labelled "Acceptance Criteria" or "AC"
   - A bulleted or numbered list in the description
   - Inline conditions described in prose

   If no criteria are found, note that and proceed with a general diff review.

3. Resolve the base branch, then diff against it. Do not assume `main`: a repo
   whose base is `develop` or `dev` gets a wrong verdict from a diff against the
   wrong branch, and it looks like a real result. Resolve in the same order
   `pr-and-commits` uses:

   1. A `defaultBranch` entry in `CLAUDE.md`, if present.
   2. The long-lived branch this one diverged from, closest to HEAD.
   3. `main`.

   ```bash
   BASE="$(grep -oE '^defaultBranch:[[:space:]]*\S+' CLAUDE.md 2>/dev/null | awk '{print $2}')"
   if [ -z "$BASE" ]; then
     BASE="$(for b in dev develop main master; do
       git show-ref --verify --quiet "refs/remotes/origin/$b" \
         && echo "$b $(git rev-list --count "$(git merge-base HEAD "origin/$b")..origin/$b")"
     done | sort -k2 -n | head -1 | awk '{print $1}')"
   fi
   BASE="${BASE:-main}"
   git fetch origin "$BASE"
   git diff "origin/$BASE...HEAD"
   ```

4. For each acceptance criterion, reason over the diff and assign a status:

   - PASS, the diff clearly satisfies this criterion
   - FAIL, the diff clearly does not satisfy this criterion, or contradicts it
   - MANUAL, cannot be verified from code alone (UI behaviour, device testing, edge cases, etc.)

5. Output format:

   ```
   ## AC Check, PROJ-XXX: <ticket title>

   ### Acceptance Criteria

   | # | Criterion | Status | Notes |
   |---|-----------|--------|-------|
   | 1 | <criterion text> | PASS / FAIL / MANUAL | <brief reasoning or what to test> |
   | 2 | ...               | ...                   | ...                              |

   ### Summary
   - PASS: X / Y
   - FAIL: X / Y
   - MANUAL (requires testing): X / Y

   ### Verdict
   <One of the following>
   - Ready to ship, all criteria passed or require manual QA only
   - Blocked, X failing criteria must be resolved before merging
   ```

6. After the AC table, scan the diff for missing best practices and UX standards. These do NOT affect the verdict, they are advisory only. Apply only the categories relevant to the stack identified in `CLAUDE.md`:

   **Universal (all stacks)**
   - Empty state handling, lists or data with no feedback when empty
   - Loading states, async operations with no loading indicator
   - Error states, inputs or API calls with no error feedback to the user
   - Trim/sanitize, user text inputs that aren't trimmed before submission
   - Disabled state, submit buttons that remain active while a request is in flight

   **Frontend / mobile**
   - Accessibility, missing `aria-label` / `accessibilityLabel` on interactive elements, images without alt text
   - Placeholder text, inputs missing placeholder or label
   - Text inputs, `autoCapitalize`, `autoComplete`, `keyboardType` (mobile); `autocomplete`, `inputmode` (web)
   - Keyboard avoiding, forms that may be obscured by the on-screen keyboard (mobile only)

   **Backend / API**
   - Input validation, required fields not validated, no 400 response for malformed input
   - Auth checks, endpoints missing authentication or authorisation guards
   - Error codes, errors returning 200 with an error body instead of a proper HTTP status

   Only flag items relevant to what changed in the diff. Skip categories with no related changes.

   Append to the output after the Verdict:

   ```
   ### Best Practice Tips
   <Only include if there are findings. If nothing to flag, omit this section entirely.>

   - <file:line>, <what was missed and why it matters>
   - <file:line>, ...
   ```

7. If there are FAIL items:
   - List specific file paths and line numbers from the diff that evidence the failure
   - Tell the user: "Fix the failing criteria and re-run check-ac."

8. If there are NO FAIL items (all are PASS or MANUAL):
   - Tell the user the branch is ready to PR. If the project publishes a features page, remind them to run `release-docs` at release time.

## Notes

- Focus on what changed, not the entire codebase. Only diff against the resolved base branch.
- Be conservative: if you are unsure, mark MANUAL rather than PASS.
- UI-only criteria (animations, visual polish, layout) are always MANUAL.
- Criteria about API behaviour, error handling, or backend responses are always MANUAL unless the diff includes explicit handling for those cases.
- No tracker, no problem: this skill runs the same diff-based reasoning whether the criteria came from a fetched Jira ticket or were pasted in directly by the user.
