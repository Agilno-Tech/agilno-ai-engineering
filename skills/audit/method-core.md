# METHOD-CORE — Shared Investigation Discipline

Every **dimension** skill in this library inherits this file, and the `audit`
orchestrator loads it alongside each dimension it dispatches. It defines **how to
investigate**, not what to look for. A dimension skill adds its lens on top of
this discipline; it never replaces it.

> All twelve catalog dimensions have a reviewer that inherits this file.
> `dimension-catalog.md` maps each dimension to its skill. Seven are dual-mode, the same
> skill builds and judges, and each names its two modes in `## When to use`:
> `security-review`, `code-review`, `api-contract`, `database-migration`,
> `testing-quality`, `devops-infra`, `documentation`. The other five are
> audit-only lenses.

## The discipline

1. **Read before grep.** Read the representative files fully before running any
   aggregate grep. Grep confirms a hypothesis you already formed by reading; it
   does not form the hypothesis. A finding you reached only by counting is a
   finding you do not yet understand.
2. **Trace features end-to-end.** Pick N user-facing features and follow each one
   trigger → handler → data → render, crossing every file and component boundary.
   This is the only reliable way to find silent-fail bugs and duplicate
   subsystems — they are invisible to per-file scanning.
3. **Diff siblings.** When files look similar (pages, modules, services, configs),
   diff them against each other. Quantify duplication as a number, and locate the
   points where the copies have silently diverged.
4. **Inventory ALL external surfaces.** Enumerate every external URL and
   dependency regardless of syntax: `src=`, `href=`, CSS `url()`, `@import`,
   `fetch()`, `import`, and package manifests. Enumerate every entry point and
   every config file. One grep pattern over one syntax is not an inventory.
5. **Prove the negative.** "Clean" is a claim that requires evidence. Every
   negative conclusion states what was checked and how. "No secrets found" is
   worthless; "grepped tracked files for key/token/BEGIN patterns and CSS url();
   none present" is a finding.
6. **Right-size to the system.** Read enough of the system to understand its
   shape before judging any part. Depth follows risk and complexity, not file
   order.

## Anti-patterns (stop the moment you catch yourself)

- **Counting instead of comprehending** — reporting sizes/counts as if they were
  understanding.
- **Stopping at the first instance** — you found one form system / one handler /
  one config and assumed it is the only one. Confirmation bias. Keep looking until
  you have proven it is the only one.
- **Lowering rigor because severity looks low** — "no Critical, so this is fine"
  is how whole dimensions get skipped. Rigor is set by the mandate, not by the
  first impression.
- **Single-syntax inventory** — grepping `src=`/`href=` and calling it a
  dependency scan, missing CSS `url()` / `@import` / manifest deps.
- **Treating the audit as a search for known bad strings** — the point is to
  understand how the system is built, not to pattern-match a checklist.

## Output contract (shared by every dimension)

- **Severity scale:** Critical / High / Medium / Low / Info.
  - *Critical:* must fix before shipping (exploitable, data loss, hard breakage).
  - *High:* serious; fix soon.
  - *Medium:* real weakness; schedule it.
  - *Low:* minor / hardening.
  - *Info:* noted, no action required.
- **Every finding carries:** `file:line` · evidence (quote/measurement) · impact ·
  fix · verification (how to confirm the fix).
- **Mandatory "Checked & clean" section:** state what was examined and found sound,
  with the evidence of the negative (per discipline #5).
- **One dimension per finding:** each finding maps to exactly one dimension. A
  finding that will not map cleanly, or straddles two, is a signal the dimension
  catalog has a gap — record it for the coverage check.
