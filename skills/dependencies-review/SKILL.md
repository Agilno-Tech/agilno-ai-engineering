---
name: dependencies-review
description: "Use when reviewing dependencies and supply chain — external inventory, version pinning, provenance, licensing, and bus factor."
---

# Skill: Dependencies & Supply-Chain Review

## When to use
Auditing what the system depends on and the risk that carries: third-party
packages and runtime assets, their provenance, pinning, licenses, and availability.

## Method
Inherit `../audit/method-core.md` — especially **inventory ALL external surfaces** — and
add:
1. **Full external inventory.** Every dependency and external origin regardless of
   syntax: `import`/`require`, package manifests, `src=`/`href=`, CSS `url()` /
   `@import`, `fetch()`/XHR, `@font-face`, iframes. One syntax is not an inventory.
2. **Pinning & provenance.** Is each dependency version-pinned? Where from (npm /
   a CDN / a git tag)? Is the source maintained, or abandoned (bus factor)?
3. **Manifest & lockfile.** Is there a `package.json`/lockfile (or equivalent)? Are
   builds reproducible? "No manifest" does not mean "no dependencies" — runtime CDN
   assets are still dependencies.
4. **Licenses.** For declared/bundled deps, license presence and compatibility with
   the project's use.
5. **Runtime SPOF & fallback.** Load-bearing external assets (fonts, scripts, images)
   hotlinked from a third party with no bundled fallback — availability risk.
6. **Known-vulnerability surface.** Where a manifest exists, exposure to known CVEs
   in declared/transitive deps.

## Dependencies checklist
- Complete external inventory (all syntaxes) · version pinning · provenance &
  maintenance/bus-factor · manifest & lockfile / reproducibility · licenses ·
  runtime SPOF / missing fallback for hotlinked assets · CVE exposure.

## Dependencies anti-patterns (beyond method-core.md)
- **Single-syntax inventory.** Grepping `src=`/`href=` and missing CSS `url()` /
  `@import` / `@font-face` / manifest deps.
- **"No package.json, so no dependencies."** Runtime CDN/hotlinked assets are
  dependencies with real availability and supply-chain risk.
- **Ignoring availability.** A pinned font from a third-party CDN is still a SPOF if
  there is no self-hosted fallback.

## Output contract
Inherit `../audit/method-core.md`, and lead the report with an **External dependency
inventory** (a table: dependency · source/origin · pinned? · load-bearing?). Then
severity-rated findings and the mandatory **Checked & clean** section.
