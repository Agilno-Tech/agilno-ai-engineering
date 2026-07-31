---
name: bug-ticket-creation
description: "Use when turning a postmortem action item, debugging finding, monitoring alert, or ad-hoc discovery into a ready-to-file bug ticket, for any tracker."
---

# Skill: Bug Ticket Creation

## When to use

Something needs to become a ready-to-file bug ticket: a postmortem action
item, a debugging finding, a monitoring alert, or an ad-hoc discovery made
during development.

## Method

Take whatever source material is already in the conversation, postmortem
notes, debugging findings, alert details, a bug description, and turn it into
one or more tickets. The output below is tracker-agnostic prose: it pastes into
Jira, Linear, GitHub Issues or a plain document without rework, which is
deliberate, since the set does not assume one tracker anywhere else either. Tickets should be
actionable and self-contained, another engineer should be able to pick one
up without extra context. Reference the source (postmortem doc, incident
ID, alert name) when one exists.

## Output per ticket

- **Title**: short, specific (e.g., "Fix race condition in token refresh causing 401s under load")
- **Type**: Bug
- **Priority**: Critical / High / Medium / Low
- **Labels**: whichever apply, postmortem, incident-followup, monitoring, tech-debt, etc.
- **Description**:
  - What happened / what's broken
  - Root cause (if known)
  - How it was discovered (postmortem, alert, user report, code review)
- **Steps to reproduce** (if applicable)
- **Expected vs actual behavior**
- **Affected services / components**
- **Environment**: dev / staging / production
- **Acceptance criteria**:
  - [ ] Bug is resolved
  - [ ] Regression test added
  - [ ] Monitoring/alert covers this scenario
- **Linked tickets**: related incident, parent epic, or postmortem doc
- **Assignee suggestion**: team or area owner based on affected component
