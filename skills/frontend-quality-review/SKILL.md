---
name: frontend-quality-review
description: "Use when reviewing web UI quality — accessibility, semantic HTML, keyboard operability, SEO and indexability, and responsive behavior."
---

# Skill: Frontend Quality Review

## When to use
Auditing a web UI for accessibility, semantic correctness, and SEO/indexability.
Conditional dimension — only for projects with a browser UI.

> Distinct from `ux-language-guardian`, which blocks a frontend diff on wrong
> language text, missing empty/loading/error states and technical jargon. This is
> the accessibility, semantics and indexability audit. The guardian reads a diff
> against fixed rules; this reads the whole UI against what a real user needs.

## Method
Inherit `../audit/method-core.md`. On top of that, for frontend quality:
1. **Semantic structure.** Heading order, landmarks; are interactive elements real
   `<button>`/`<a>`, or `<div>`/`<span>` faking it? Faked controls are a11y and
   keyboard failures.
2. **Keyboard & focus.** Full keyboard operability, visible focus, a skip-to-content
   link, focus trapping in modals, logical tab order — test as if the mouse is gone.
3. **ARIA & accessible names.** Names on every control, correct `aria-expanded`/
   `aria-pressed`; alt text that is *meaningful*, not merely present.
4. **Motion & scheme preferences.** `prefers-reduced-motion` honored by animations;
   `prefers-color-scheme` where relevant.
5. **SEO & indexability.** Per-page `title`/`description`; `canonical` consistency;
   Open Graph presence **and image format** (SVG OG images do not render on major
   platforms); `sitemap.xml`/`robots.txt`; structured data (JSON-LD); is each route
   actually indexable (not JS-only content).
6. **Responsive.** Viewport meta, touch-target size, no horizontal overflow.

## Frontend-quality checklist
- Semantic HTML & real controls · keyboard operability & skip-link · focus
  management (incl. modals) · ARIA & accessible names · meaningful alt text ·
  reduced-motion / color-scheme · per-page title/description · canonical
  consistency · OG presence + raster image · sitemap/robots/JSON-LD · indexability ·
  responsive & touch targets.

## Frontend-quality anti-patterns (beyond method-core.md)
- **"alt exists, so a11y is fine."** Presence ≠ meaning; and it says nothing about
  keyboard, focus, or fake controls. Verify controls are real and operable.
- **"It renders on my screen."** Test keyboard-only and with a screen-reader lens;
  visual rendering hides most a11y defects.
- **"SEO = meta tags."** Canonical consistency, indexability, and OG image format
  matter as much as the tags existing.

## Output contract
Inherit `../audit/method-core.md`, and lead the report with an **Accessibility posture**
paragraph and an **SEO / indexability posture** paragraph. Then severity-rated
findings and the mandatory **Checked & clean** section.
