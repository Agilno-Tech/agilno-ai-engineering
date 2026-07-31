# Security Policy

This project treats security as an absolute priority. If you have discovered a vulnerability or a security problem, thank you for taking the time to report it responsibly.

> Two values below are marked `TO BE FILLED IN`, the disclosure address and the
> in-scope domain. Fill both before this file is published anywhere. A
> disclosure policy with no address is worse than no policy at all, because it
> tells a finder the report is wanted and then drops it.

## Reporting a Vulnerability

**Email:** `TO BE FILLED IN, the security disclosure address`
**PGP key:** available on request.
**Response SLA:**
- **24 h** — acknowledgment of receipt.
- **72 h** — preliminary triage + severity assessment + plan communication.
- **30 days** — patch and release for high/critical findings.
- **90 days** — public disclosure (responsible disclosure timeline).

Please **do not publicly disclose** the vulnerability before we have had a chance to fix it.

## Scope

**In-scope:**
- Web applications: `TO BE FILLED IN, the project's primary domain`.
- API endpoints under that domain.
- Backend, frontend, database, cache, and any message consumption.
- Auth (login, password reset, 2FA, sessions, lockout).
- Tenant isolation (BOLA / IDOR), authorization (privilege escalation).
- Backup / restore.
- Supply chain (packages, container base images).

**Out-of-scope:**
- Third-party systems the project integrates with (provider responsibility).
- Hosting infrastructure (provider responsibility).
- DoS / DDoS tests (provider mitigation level).
- Phishing / social engineering of staff.
- Physical security (data center provider).

## Severity guidelines

We use CVSS v3 as a reference, but the final categorization is done by Claude together with the project owner.

| Severity | Typical signal | Response time |
|---|---|---|
| **Critical** | RCE, full DB exposure, mass tenant compromise, auth bypass granting admin | Immediate (24 h patch + emergency rotation where applicable) |
| **High** | Cross-tenant data leak (BOLA), privilege escalation, sensitive PII exposure | 7 days patch |
| **Medium** | Information disclosure, CSRF with state mutation, weak rate limit | 30 days patch |
| **Low** | Missing header, version disclosure, theoretical weakness | Tracked + patched in the next release |

## Testing guidelines

- **Test only your own account.**
- **Never test on the production data of other users.**
- **Rate limit testing** is allowed, but only against your own account.
- **Backup / restore testing** only in coordination with us, at the address above.
- **DoS / volumetric** tests are out-of-scope.
- **Automated scanners** (Burp, ZAP, Nuclei): OK against your own account, but please limit aggressive payload injection so as not to disturb other users.

## Bounty / acknowledgment

No formal bug bounty initially. We credit reporters through a public Hall of Fame after the coordinated disclosure timeline.

## Encryption

For sensitive vulnerability reports, use PGP. Request the public key at the address above.

Do not send credentials, exploit code, or sensitive PII in plaintext email.

## References

- OWASP ASVS L2 + OWASP API Security Top 10 — security baseline.
- NIST 800-63B Rev.3 — auth design baseline.
- GDPR art. 32 — security obligation.
- Internal documentation: `docs/specs/security-specification.md` (master) + sub-specs.

## Prompt input hygiene

`OPERATIONAL_SAFETY.md` covers what Claude must never do. This section covers
the other direction, what a human should never paste into a prompt.

### Sensitive data

Do not paste the following into prompts:
- Credentials, API keys, tokens, passwords.
- Production connection strings.
- Customer PII (names, emails, phone numbers, addresses) unless explicitly
  approved and anonymized.
- Proprietary client documents unless you have permission and the tool is
  approved for it.

If you need to reference sensitive values:
- Use placeholders (for example `<API_KEY>`, `<USER_EMAIL>`).
- Provide redacted snippets.
- Describe structure rather than content.

### Security defaults

- Treat user input as untrusted. Validate and sanitize it.
- Apply least-privilege permissions and explicit authorization checks.
- Avoid logging secrets or full payloads containing PII.
- Call out security implications in a "Risks / Edge cases" section for
  non-trivial changes.

### Legal and licensing

- Do not copy licensed code verbatim from unknown sources.
- Prefer existing internal patterns and official documentation.
- Keep generated content original and aligned to internal policies.

### Incident handling

AI can help draft incident notes or runbooks, but it does not replace incident
commander judgment.
