# Security Specification

> **Status:** DRAFT (v0.1). Must be approved by the user before implementation.
> The baseline is OWASP ASVS L2 + OWASP API Security Top 10 + NIST 800-63B.

## 1. Security baseline

> Fill this in: the headers, input validation, supply-chain, secrets-rotation,
> and SDLC-gate policy. The security-guardian enforces these.

## 2. Sub-specs

Detailed security design lives in `security/`:

- [Authentication & session design](security/auth-design.md)
- [Threat model](security/threat-model.md)
- [Data classification](security/data-classification.md)
- [Audit logging](security/audit-logging.md)
- [Incident response](security/incident-response.md)

## 3. Ownership and authorization

> Fill this in: the ownership model from CLAUDE.md's Project facts, and how every
> owned resource is scoped by the ownership key named there. This is the
> BOLA/IDOR contract the security-guardian checks.

## 4. Secrets management

> Fill this in: where secrets live, how they rotate, per-environment isolation.
> See OPERATIONAL_SAFETY.md Category E for the operational prohibitions.

## 5. Reporting

See `SECURITY.md` at the project root for the vulnerability disclosure policy.
