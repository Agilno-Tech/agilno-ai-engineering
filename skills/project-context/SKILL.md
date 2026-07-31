---
name: project-context
description: "Use when setting up a new project, or after a significant change to its architecture, stack, or conventions, to bootstrap or refresh CLAUDE.md and its matching Confluence page."
---

> **Resolving MCP tool names.** This skill names the connector tools by what they
> do, not by their exact identifier. Identifiers differ between connectors and
> change between versions, so a hardcoded one is wrong for most installs. Look up
> the actual name in the session's available tools before calling it, and if the
> connector is absent take the fallback path each step describes.

# Skill: Project Context

## When to use

A repo has no `CLAUDE.md` yet, or the one it has has gone stale against the
project's real architecture, stack, or conventions. Run it once at project
setup, and again whenever that drift happens.

## Usage

```
project-context
```

No arguments. Claude drives the process interactively.

---

## Run Types

- **First run:** no `CLAUDE.md` exists in the repo root. Full extraction, then questionnaire, then generate, then Confluence create.
- **Update run:** `CLAUDE.md` already exists. Full extraction, then questionnaire for changed/missing info, then section-level diff, then patch only changed sections in both `CLAUDE.md` and Confluence.

---

## Phase 1: Extract

Claude asks the developer to provide any existing documentation: Confluence URLs, README content, architecture notes, ADRs, runbooks, or anything else they have. Claude reads what's provided and extracts structured information across all 8 required sections. It produces an internal summary of what's known and what's still missing before proceeding to Phase 2.

If the developer has no existing documentation, Phase 1 is skipped and Claude proceeds directly to the full questionnaire.

---

## Phase 2: Questionnaire

Claude asks targeted follow-up questions for every section that remains incomplete after Phase 1. Questions are asked one at a time, in order of importance. Sections already fully covered by extracted docs are skipped.

This gives developers with good existing documentation a fast path while still filling gaps for projects with sparse docs.

**Always ask these two questions regardless of existing docs** (needed for `release-docs`, and only relevant if this project publishes a features page):

1. "Is this a BE or FE project?" writes `teamType: be` or `teamType: fe`
2. "What is the relative path to the sibling repo from this repo's root? (e.g. `../project-be` or `../project-fe`)" writes `siblingRepoPath: <path>`

These fields are required even if a CLAUDE.md already exists, and only ask them if not already present. Skip both if the project has no sibling repo or doesn't intend to run `release-docs`, noting that in `CLAUDE.md` instead of leaving the fields half-filled.

---

## Phase 3: Write the context into CLAUDE.md

### Never regenerate a contract

**Read `CLAUDE.md` before writing a byte of it.** If it contains a
`## Core Principles` heading, it is the behavioural contract that ships in this
plugin's `project-kit/` and it is **not yours to replace**. Six of the eight
guardians read that file as their governing input, and `OPERATIONAL_SAFETY.md`
cites it throughout. Regenerating it silently disarms the review system.

In that case you are in **merge mode**, and merge mode is not a fallback, it is
the normal path for any project that uses the kit:

1. **Fill the `## Project facts` table.** Project, what it is, end user, UI
   language, ownership model, ownership key, issue prefix. These are the same
   facts Phase 1 and Phase 2 just gathered, and `ux-language-guardian` and
   `security-guardian` both read them.
2. **Fill the `## Tech Stack` table,** and keep it identical to the one in
   `docs/specs/technical-specification.md` if that file exists.
3. **Append the context sections below** that the contract does not already
   have, after `## What Claude Must NEVER Do`. Skip `Tech Stack`, the contract
   owns it. Never insert a second heading that the contract already carries.
4. **Append the config footer** if it is not already present.

Only when `CLAUDE.md` is absent entirely, or present with neither
`## Core Principles` nor the context headings below, do you generate a file
from scratch using the template.

### The context sections

```markdown
# {Project Name}

## Overview
{1-2 sentences: what this project does and why it exists}

## Team & Stakeholders
{team name, key contacts, stakeholder groups}

## Tech Stack
{language versions, frameworks, key libraries, bullet list}

## Architecture
{services, data flow, key components, brief prose plus bullet list}

## Key Conventions
{naming rules, patterns to follow, patterns to avoid}

## Dev Workflow
{how to run locally, branch strategy, CI/CD pipeline summary}

## External Dependencies
{third-party APIs, services, infrastructure, names plus purpose}

## Sensitive Areas
{billing, auth, compliance, what needs extra care and why}

## Onboarding Notes
{gotchas, known quirks, things that trip up new devs}

<!-- AI skill config, do not remove -->
confluenceFeaturePageId: {page_id_written_by_project-context_after_confluence_sync}
defaultBranch: {main_or_develop}
teamType: {be_or_fe}
siblingRepoPath: {relative_path_to_sibling_repo}
```

`confluenceFeaturePageId` is written automatically during Phase 4 after the Confluence page is created or identified, and only applies if the project uses Confluence. `defaultBranch` is used to target the correct PR destination. `teamType` and `siblingRepoPath` are used by `release-docs` to fetch merged PRs from both repos. Leave them out if there's no sibling repo or no tracker to fetch from.

**Update run diffing:** Section headers act as anchors. Claude reads the existing
`CLAUDE.md`, compares each context section against the newly gathered information,
and replaces only sections where the content has changed. Sections with no new
conflicting information, including sections that were manually edited by the team,
are left untouched. Contract sections are never touched on any run.

If the existing `CLAUDE.md` is missing the context headings, add them, do not
regenerate the file. **Full regeneration happens only when there is no
`CLAUDE.md` at all.** An existing file is somebody's work and possibly the
behavioural contract, and there is no version of "it looked malformed to me"
that justifies overwriting it. If a file exists and cannot be parsed, say so and
stop.

---

## Phase 4: Confluence Sync

Skip this phase entirely for a project with no Confluence space. `CLAUDE.md` generation in Phase 3 does not depend on it.

Claude asks the developer for:

- Target Confluence space key
- Parent page title under which the new page should be created

On first run: creates a new child page titled `{Project Name}, AI Context`. After creation,
writes the returned page ID into `CLAUDE.md` as `confluenceFeaturePageId: <id>` so that
`release-docs` can sync to it without further setup.

On update run: searches for an existing child page with the title `{Project Name}, AI Context` under the same parent. If found, patches only sections that changed. If not found (e.g. page was renamed or moved), treats it as a first run and creates a new page.

**Confluence page structure:** Mirrors the 8 CLAUDE.md sections but formatted for human readers, with more prose, links to related pages, code snippets where useful. Includes a footer:

> _Last updated by AI context skill on {date}. Review and adjust as needed._

If the target parent page is not found, Claude lists available spaces and lets the developer pick interactively.

If a Confluence page with the expected title already exists but was not created by this skill, Claude shows a diff and asks for explicit confirmation before overwriting.

---

## Atlassian MCP check

Before this phase begins, check whether Atlassian MCP is configured and reachable (e.g. via the Atlassian MCP **user info** tool).

**If MCP is available:** Confluence sync proceeds normally in Phase 4.

**If MCP is unavailable, returns an auth error, or the project simply has no Confluence space:** Claude prints setup instructions and skips Phase 4. `CLAUDE.md` is still generated, this is the only required output.

```text
Atlassian MCP is not configured. To enable Confluence sync:

1. Go to claude.ai, Settings, Connectors, connect your Atlassian account
2. Re-run project-context once connected

Your CLAUDE.md will still be generated locally. Confluence sync will be skipped for now.
```

---

## Error Handling

| Situation | Behavior |
| --- | --- |
| No docs provided by developer | Skip Phase 1, go straight to full questionnaire |
| Confluence parent page not found | List available spaces, let developer pick interactively |
| Existing `CLAUDE.md` contains `## Core Principles` | Merge mode. Fill the facts and stack tables, append missing context sections, never replace |
| Existing `CLAUDE.md` missing the context headings | Append them. Never regenerate |
| Existing `CLAUDE.md` present but unparseable | Report it and stop. Do not overwrite |
| Confluence page exists but not created by this skill | Show diff, require explicit confirmation before overwriting |
| No Confluence space, or MCP unavailable | Generate `CLAUDE.md` locally, skip Confluence with setup instructions |

---

## Required Sections (all mandatory)

1. Project overview: purpose, team, stakeholders
2. Tech stack: languages, frameworks, key libraries
3. Architecture: services, data flow, key components
4. Key conventions: naming, code style, patterns to follow/avoid
5. Dev workflow: local setup, branch strategy, CI/CD
6. External dependencies: third-party services, APIs, infrastructure
7. Sensitive areas: billing, auth, compliance, areas needing extra care
8. Onboarding notes: gotchas, quirks, things that trip up new devs

---

## Distribution

This skill ships as part of the Agilno AI Engineering plugin, alongside the rest of the set. Once the plugin is installed for a project, it's available in any Claude Code session working there. There is no separate per-skill install step.

---

## Non-Goals

- This skill does not enforce CLAUDE.md format for existing manually-written files, it only patches them on update runs.
- This skill never deletes or rewrites the behavioural contract from `project-kit/`. It fills the contract's own tables and appends context beneath it.
- This skill does not sync changes made directly in Confluence back into CLAUDE.md. Confluence is write-only from the skill's perspective.
- This skill does not validate whether the information provided by the developer is accurate.
