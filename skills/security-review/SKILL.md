---
name: security-review
description: "Use when auditing code, APIs, or infrastructure for security vulnerabilities. Covers authentication flaws, injection risks, data exposure, and OWASP Top 10 issues. Also the Security dimension (A) of a full audit, and the checklist pre-push and review-pr apply inline when a diff touches an auth, payment, or user-data path."
---

# Skill: Security Review — Security

## When to use

A change or system needs a security assessment, an audit needs its
**Security** dimension (catalog dimension A, always-on), or `pre-push` or
`review-pr` reaches a diff that touches an auth, payment, or user-data path.

> Distinct from `security-guardian`, which is a blocking review gate with fixed
> detection rules. This is an investigation. The guardian catches known patterns
> in a diff; this looks for the weakness nobody wrote a rule for yet. It is
> also, at the same time, an invoked command. `pre-push` and `review-pr` call
> into it rather than carrying their own copy of the checklist. Neither role
> makes it a guardian, it stays open-ended investigation in both.

## Modes

Three modes, one discipline, one checklist.

- **Review**, scoped to a change, a flow, or a config, run on demand. Is this
  safe?
- **Dimension**, scoped to a system, dispatched by `audit`. Where is this
  attackable?
- **Invoked**, when `pre-push` or `review-pr` reaches a diff touching an auth,
  payment, or user-data path. It applies the checklist below inline against
  that diff and folds the result into the caller's own report instead of
  emitting a second one.

### Scope resolution

- An explicit path or glob argument reviews those files.
- A diff range argument reviews the diff.
- No argument reviews the current diff against the default branch.
- An internal invocation, from `pre-push` or `review-pr`, inherits the
  caller's already-flagged scope. Whatever files or diff the caller identified
  as touching a sensitive path is the scope here too.

`pre-push` and `review-pr` apply this checklist inline against their own diff.
They do not shell out to a separate `security-review` call, and this file is
the only copy of the checklist, so a future change to it has exactly one place
to land.

## Method

Before applying the checklist, establish the context that decides which of it
actually applies. Guessing this generically is how a check gets applied to
the wrong stack, or skipped where it was needed.

- **Application type**: web API, mobile backend, internal tool, or
  public-facing.
- **Auth mechanism**: JWT, session, OAuth, or API key, inferred from the
  codebase or `CLAUDE.md`.
- **Data sensitivity**: PII, financial, healthcare, or low, checked against
  `CLAUDE.md`'s Sensitive Areas section.
- **Framework**: NestJS, Django, Next.js, or other, which selects the
  framework-specific notes on the concrete checks below.

Inherit the investigation discipline in `../audit/method-core.md` (read before grep,
trace features end-to-end, diff siblings, inventory all surfaces, prove the
negative, and its anti-patterns). On top of that, for security specifically:

1. **Inventory the attack surface before assessing any part of it.** Every route,
   every message consumer, every file upload, every webhook, every admin path,
   every scheduled job. One framework's route list is not an inventory when a
   second entry point exists.
2. **Trace authentication and authorization separately.** They fail differently.
   Authentication asks who this is; authorization asks whether they may touch
   *this specific record*. Broken object-level authorization is the most common
   serious finding and is invisible unless you follow a request to the query.
3. **Follow untrusted input to every sink.** From the boundary to the database,
   the shell, the template, the file path, the HTTP client, the deserializer.
   The finding is at the sink, but you only find it by starting at the source.
4. **Read the failure paths.** Error handlers leak stack traces, internal
   identifiers, and existence information. They are the least-reviewed code in
   any system.
5. **Assume the client is hostile.** Any validation, authorization, price, or
   limit enforced only in the frontend is not enforced.
6. **Prove the negative with evidence.** "No hardcoded secrets" is worthless.
   State what was grepped, across which files, for which patterns.

## Checklist

Grouped by how they fail, not by OWASP number — map to OWASP in the output.

- **Authentication** — session handling, token validation and expiry, password
  storage, brute-force protection, and the reset flow (usually the weakest path).
- **Authorization** — every read and write of an owned resource filtered by
  ownership; no identifier that grants access by being guessed; role checks at
  the data layer rather than the route layer alone.
- **Injection** — SQL, NoSQL, command, LDAP, template, path traversal,
  deserialization. Parameterised everywhere, with no string-built query.
- **Secrets** — nothing hardcoded, committed, logged, returned in a response, or
  stored in browser storage. No dynamic `process.env[...]` access.
- **Data exposure** — responses returning more than the caller needs; personal
  data in logs; internal identifiers leaked in errors.
- **Transport and headers** — TLS enforced; CSP, HSTS, and frame options present.
- **Rate limiting** — on authentication, on anything expensive, on anything
  enumerable.
- **File handling** — upload type and size validated by content rather than
  extension; no user-controlled path reaching the filesystem.
- **Dependencies** — known vulnerabilities and unmaintained packages. Overlaps
  dimension I; report once and cite both.
- **Client-side trust** — nothing security-relevant enforced only in the browser.

File handling, dependencies, and client-side trust carry no concrete checks
below. That is not an oversight in the writing, it is an honest reflection of
what has actually been learned so far. The list grows the day a real incident
teaches something in one of those three, not before.

These ten categories are not redundant with what follows, they organise
Dimension mode, when `audit` dispatches this skill at a whole system and
findings from unrelated parts of the codebase need a shared bucket. Review
and Invoked mode verify against something more specific: the concrete checks
below, each carrying a number, a named mechanism, and the failure it exists
to prevent. A check that says "rate limit auth endpoints" without the number
is advice. The one below is an instruction.

Each concrete check is tagged with its OWASP Top 10 2021 category. A01
Broken Access Control. A02 Cryptographic Failures. A04 Insecure Design. A05
Security Misconfiguration. A07 Identification and Authentication Failures.
A09 Security Logging and Monitoring Failures.

Items marked **[NestJS]**, **[Django]**, or **[Next.js]** carry a
framework-specific note. Everything else applies to any stack. Skip a check
that does not apply to the stack in scope, do not report an inapplicable
framework note as a finding.

### Auth & Tokens (A07)

- [ ] **Refresh tokens in httpOnly cookies, not localStorage.** Any XSS script
  can read `localStorage`. Cookie must have `httpOnly: true`, `Secure: true`
  (HTTPS), `SameSite: Strict`, and `Path` scoped to the auth route (e.g.,
  `/v1/auth`).
  - **[NestJS]** Use `cookie-parser` middleware + `res.cookie(name, value, options)` in the auth controller. Frontend must pass `credentials: "include"` on all fetch calls.
  - **[Django]** Set `SESSION_COOKIE_HTTPONLY = True`, `SESSION_COOKIE_SECURE = True`, `SESSION_COOKIE_SAMESITE = "Strict"` in `settings.py`. For JWT, write the token in a view using `response.set_cookie(...)` with same flags.

- [ ] **Rate limiting on all auth endpoints.** Minimum: register ≤3/min,
  login ≤5/min, forgot-password ≤3/min, reset-password ≤5/min.
  - **[NestJS]** `ThrottlerGuard` must be registered as `APP_GUARD` in `AppModule` (configuring it without registering the guard has no effect). Add `@Throttle({ default: { ttl: 60000, limit: 5 } })` per endpoint.
  - **[Django]** Use `django-ratelimit` (`@ratelimit` decorator) or DRF's `DEFAULT_THROTTLE_CLASSES` with `AnonRateThrottle`/`UserRateThrottle`. For brute-force lockout use `django-axes`.

- [ ] **Password complexity beyond min length.** `@MinLength(8)` or
  `min_length=8` alone allows "12345678". Require at least 1 uppercase, 1
  lowercase, 1 digit.
  - **[NestJS]** `@Matches(/^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)/)` on register and reset-password DTOs.
  - **[Django]** Add `MinimumLengthValidator` + custom `validate()` function in `AUTH_PASSWORD_VALIDATORS`.

- [ ] **Password reset tokens hashed in DB.** Store `SHA-256(token)`, send
  the raw token by email. A DB breach must not allow password reset for any
  account.

- [ ] **Refresh token reuse detection.** When a used token is re-presented,
  invalidate the entire token family (all sessions for that login chain) and
  log a warning. Deleting only the latest token on refresh is insufficient.

- [ ] **Session/presence cookies HMAC-signed.** A cookie whose value is only
  checked for presence (`if (!cookie?.value)`) can be forged with
  `document.cookie = "session=1"`. The value must include a timestamp +
  HMAC-SHA256 signature verified server-side.
  - **[Next.js]** Verify in `middleware.ts` (or `proxy.ts` for Next.js 16+) using `crypto.subtle`.

- [ ] **2FA partial tokens not in sessionStorage.** `sessionStorage` is
  accessible to XSS. Pass via URL query param (`/verify-2fa?t=<token>`) or
  keep in React state only.

### Input Validation & Mass Assignment (A04)

- [ ] **Validated schema objects on all request bodies.** TypeScript type
  annotations (`body: { name?: string }`) are erased at runtime. Inline
  interfaces provide no runtime validation.
  - **[NestJS]** Always use class-validator DTOs with `@Body() dto: MyDto`. Without this, `ValidationPipe({ whitelist: true })` cannot strip/reject extra fields, enabling mass assignment.
  - **[Django/DRF]** Always use a serializer class, never pass `request.data` directly to `Model.objects.create(**data)`. Set `read_only_fields` to prevent privilege escalation via writable fields.

- [ ] **UUID validation on all ID params.** Reject malformed IDs at the
  routing layer before they reach the DB.
  - **[NestJS]** `@Param('id', ParseUUIDPipe)` on every `:id` route param. `@IsUUID()` on UUID fields in DTOs (not just `@IsString()`).
  - **[Django]** Use `<uuid:pk>` URL converter. DRF `UUIDField` on serializer fields.

- [ ] **No raw SQL with string interpolation.** Use parameterized queries.
  - **[NestJS/Prisma]** Use `` $queryRaw`SELECT * FROM t WHERE id = ${id}` `` (tagged template), not `$queryRawUnsafe`.
  - **[Django]** Use `Model.objects.filter(id=id)` or `cursor.execute(sql, [param])`, never `f"... WHERE id = {id}"`.

### Secrets & Cryptography (A02)

- [ ] **Sensitive third-party config encrypted at rest.** Fields like
  `apiKey`, `botToken`, `password`, `secret` in an integration/connector
  config table must be encrypted before DB persistence (AES-256-GCM or
  equivalent), not stored as plain JSON. A DB dump or SQL injection must not
  expose all third-party credentials.

- [ ] **No PII in log messages.** Log generic messages for missing/invalid
  account scenarios. Write `"password reset for non-existent account"`, not
  `"password reset for ${email}"`.

### Authorization & Tenant Isolation (A01)

- [ ] **Tenant ID from JWT, not request.** Extract `tenantId` from the
  verified JWT payload, never from request body, query params, or headers.
  Trusting client-supplied tenant context allows cross-tenant data access.
  - **[NestJS]** `@CurrentUser('tenantId')` decorator.
  - **[Django]** Read from `request.user.tenant_id` set by the authentication backend, reject any `tenant_id` in the request body for scoped queries.

- [ ] **All execution paths go through the same authorization layer.** If
  there is an AI assistant flow and a direct API endpoint performing the same
  action, both must evaluate the same rules/permissions. Direct API
  shortcuts that bypass the rules engine are a full authorization bypass.

- [ ] **CORS blocks localhost in production.** `http://localhost:*` in the
  CORS allowlist in production allows local malware or browser extensions to
  send authenticated cross-origin requests. Allow localhost only when
  `NODE_ENV !== "production"`.

### Security Logging (A09)

- [ ] **Audit log user ID field matches JWT payload field names.** If the
  JWT strategy returns `{ id, tenantId }`, the audit interceptor must read
  `user.id`, not `user.userId`. A field name mismatch silently writes `null`
  to every audit record, making forensic investigation impossible.

### Headers & Configuration (A05)

- [ ] **HTTP security headers active on the backend.**
  - **[NestJS]** `app.use(helmet())` in `main.ts`, covers CSP, HSTS, `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`.
  - **[Django]** `django.middleware.security.SecurityMiddleware` + `SECURE_HSTS_SECONDS`, `SECURE_CONTENT_TYPE_NOSNIFF`, `X_FRAME_OPTIONS = "DENY"`, `django-csp` for Content-Security-Policy.

- [ ] **Next.js security headers in `next.config.ts`.** Add a `headers()`
  export with at minimum: `X-Frame-Options: DENY`, `X-Content-Type-Options:
  nosniff`, `Strict-Transport-Security`, `Content-Security-Policy`,
  `Referrer-Policy`, `Permissions-Policy`.

- [ ] **Auth state directories restricted.** Directories storing session keys
  or auth state files on disk (e.g., OAuth tokens, bot session data) must be
  `chmod 700` and owned by the service user, not world-readable.

## Security anti-patterns (beyond `../audit/method-core.md`)

- **Grepping for known-bad strings and calling it an audit.** A checklist finds
  what someone already thought of. Tracing a request finds what they did not.
- **Reviewing the auth code and stopping.** Authentication is usually the
  best-reviewed part of a system. The findings are in the ordinary handler that
  forgot the ownership filter.
- **Reporting the scanner's output.** A dependency CVE list is an input, not a
  finding. The finding is whether the vulnerable path is reachable here.
- **Accepting "internal only" as mitigation.** Internal networks are not a trust
  boundary, and today's internal service is tomorrow's exposed one.
- **Escalating theatre.** A missing header on a static page is not Critical.
  Inflating severity spends the reader's attention where it does not belong, and
  they will discount the next Critical too.

## Output contract

Inherit the shared contract in `../audit/method-core.md` (five-tier severity, every
finding carrying `file:line` · evidence · impact · fix · verification, and the
mandatory **Checked & clean** section). This full shape is for **Review** and
**Dimension** mode. In **Invoked** mode, skip it, return only the Critical and
High findings, and let the caller fold them into its own report format.

Lead the report with:

- **Exposure verdict** — one line: what could an attacker do today?
- **Exploitable now** — Critical findings, each with the concrete path from
  attacker to impact. A Critical without a stated path is a Medium with
  ambition.
- **OWASP mapping** — which Top 10 categories the findings touch.

Severity, for this dimension:

- *Critical* — exploitable now: injection, auth bypass, data exposure.
- *High* — serious weakness: weak validation, missing rate limiting.
- *Medium* — real weakness; schedule it.
- *Low* — hardening: headers, sanitisation, logging.
- *Info* — noted, no action required.
