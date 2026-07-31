---
name: performance-review
description: "Use when reviewing runtime and asset cost — payload weight, images, caching, render-blocking resources, and per-frame work."
---

# Skill: Performance Review

## When to use
Auditing what the system *costs* to load and run: bytes over the wire, main-thread
work, caching, and scaling behavior. Not correctness, not security.

## Method
Inherit `../audit/method-core.md`. On top of that, for performance:
1. **Weigh the payload before anything else.** Measure total page/transfer weight
   and the largest individual assets. The 3.5 MB image matters more than the tidy
   micro-optimization — fix macro before micro.
2. **Images.** Actual dimensions vs display size; format (WebP/AVIF vs raw
   JPEG/PNG); `srcset`/responsive sizing; `loading="lazy"` coverage (report the
   ratio, not just presence).
3. **Caching & reuse.** Is CSS/JS shared and cacheable across pages, or re-shipped
   per page? Compression, CDN, cache headers.
4. **Critical path & render-blocking.** Synchronous scripts, inline vs external,
   content injected after paint (layout shift / CLS), fonts blocking text.
5. **Runtime hotspots.** Per-frame work in animations/canvas (allocations inside
   RAF loops), timers/observers without cleanup, layout thrash.
6. **Scale & resilience.** Behavior under load, N+1 patterns, single points of
   failure, caching strategy (where a backend exists).

## Performance checklist
- Payload weight & largest assets · image optimization (format/size/srcset/lazy) ·
  cross-page caching/reuse · compression · render-blocking & critical path · CLS /
  post-paint injection · per-frame & allocation hotspots · timer/observer cleanup ·
  third-party overhead (DNS/connections) · scale/SPOF/resilience.

## Performance anti-patterns (beyond method-core.md)
- **"It feels fast on my machine."** Measure bytes and main-thread cost; do not
  judge by vibes on a fast laptop.
- **Micro before macro.** Optimizing a render loop while a 3.5 MB hero image ships
  uncompressed. Rank by impact.
- **Counting requests, not weighing bytes.** 40 small cached files can beat 3 huge
  uncached ones. Weigh transfer, not request count alone.

## Output contract
Inherit `../audit/method-core.md`, and lead the report with a **Payload & critical-path
summary** (total weight, largest assets, blocking resources, biggest single win).
Then severity-rated findings and the mandatory **Checked & clean** section.
