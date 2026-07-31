---
name: compliance-privacy-review
description: "Use when reviewing how a system handles personal data, consent, and licensing obligations — GDPR lawful basis, data subject rights, retention, third-party processors, and dependency licences. Also the Compliance & Privacy dimension (L) of a full audit."
---

# Skill: Compliance & Privacy Review

## When to use

The system handles personal data or operates under a regulatory obligation, or
an audit needs its **Compliance & Privacy** dimension (catalog dimension L,
conditional).

This is a **technical** review, not legal advice. It establishes what the system
actually does with personal data so that someone qualified can judge whether that
is lawful. Findings describe behaviour and gaps; they do not assert legality.

## Method

Inherit the investigation discipline in `../audit/method-core.md` (read before grep,
trace features end-to-end, diff siblings, inventory all surfaces, prove the
negative, and its anti-patterns). On top of that, for this dimension:

1. **Inventory every piece of personal data first.** Not just the obvious
   columns. IP addresses, device identifiers, session tokens tied to a person,
   free-text fields users type names into, uploaded files, and anything in logs
   or analytics. An inventory built from the database schema alone is not an
   inventory.
2. **Follow each item to every place it comes to rest.** Database, cache, logs,
   backups, error tracker, analytics, email, and every third party. Data leaves
   through integrations far more often than through the database.
3. **Enumerate the third parties that receive it.** Every SDK, pixel, hosted
   service, and API call out. For each: what it receives, where it processes,
   and whether an agreement covers it.
4. **Trace each data-subject right to the code that would satisfy it.** Access,
   export, correction, deletion, objection. "We would handle it manually" is a
   finding when the data is spread across systems that a manual process will
   miss.
5. **Check consent where it is claimed.** If the interface asks, verify that
   refusing actually stops the processing. Analytics that load before the banner
   resolves are the common case.
6. **Prove the negative deliberately.** "No personal data in logs" needs the
   evidence of the check — what was grepped, across which files, and what
   patterns.

## Checklist

- **Data inventory** — every personal-data item, its purpose, and its stated
  lawful basis. Data held without an articulable purpose is the finding.
- **Minimisation** — nothing collected because it might be useful later.
- **Retention** — a rule per item, and something that enforces it. A rule with no
  enforcement is a document, not a control.
- **Data subject rights** — access, export, correction, deletion, objection each
  have a path that reaches every store, including backups and third parties.
- **Consent** — granular where required, refusable without penalty, recorded, and
  actually gating the processing it claims to gate.
- **Third-party processors** — inventoried, with what each receives and where it
  processes.
- **Cross-border transfer** — where data physically goes, if outside the
  originating jurisdiction.
- **Logging hygiene** — no personal data in application logs, error reports, or
  analytics payloads.
- **Encryption** — in transit always; at rest for sensitive categories.
- **Breach readiness** — a documented path from detection to notification, with a
  named owner and a clock.
- **Dependency licences** — every dependency's licence identified and compatible
  with how this project ships. Copyleft in a distributed product is a finding.
- **Attribution** — licences requiring attribution actually carry it.

## Anti-patterns (beyond `../audit/method-core.md`)

- **Auditing the privacy policy instead of the system.** The policy is a claim.
  The question is what the code does, and whether the two agree.
- **Stopping at the database.** Logs, backups, analytics, and third-party SDKs
  are where personal data actually accumulates unnoticed.
- **Accepting "we do not store personal data" without checking.** Session
  identifiers, IP addresses in access logs, and free-text fields are personal
  data, and every system has at least one.
- **Offering legal conclusions.** State what the system does and which obligation
  it touches. Whether that is lawful is not this review's call, and pretending
  otherwise gives false comfort.
- **Treating licences as a formality.** A copyleft dependency in a distributed
  product is a real constraint on how the product can ship.

## Output contract

Inherit the shared contract in `../audit/method-core.md` (five-tier severity, every
finding carrying `file:line` · evidence · impact · fix · verification, and the
mandatory **Checked & clean** section). Lead the report with:

- **Scope statement** — one line: this is a technical review of data handling,
  not legal advice.
- **Personal-data inventory** — every item, where it rests, who else receives it,
  and its retention rule or the absence of one.
- **Rights gaps** — data subject rights with no working path.
- **Licence obligations** — anything constraining how this project may ship.
