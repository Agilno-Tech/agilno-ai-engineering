# Accessibility

> **Status:** DRAFT (v0.1). Part of the functional specification.
> Approve before implementing the related area.

## Scope

The accessibility level this product commits to, and the rules that follow from
it. This file owns the **requirement**. `docs/specs/technical/frontend-conventions.md`
owns how it is implemented in components.

`ux-language-guardian` reads this file on every frontend diff, and
`frontend-quality-review` covers accessibility as an audit dimension.

## Conventions

> Fill this in: the concrete, enforceable rules for this area. Guardians and the
> three-pass review check against what you write here.
>
> Worth covering:
>
> - **The target level,** for example WCAG 2.2 AA, and anything explicitly out
>   of scope. A target nobody wrote down is a target nobody is held to.
> - **Keyboard.** Every interactive element reachable and operable, visible
>   focus, no keyboard traps, and the tab order rule for modals and drawers.
> - **Screen readers.** When a label, an `aria-label` or a live region is
>   required, and what a decorative element does instead.
> - **Contrast.** The minimum ratio for text and for interactive states.
> - **Motion.** Whether `prefers-reduced-motion` is honoured and what it turns
>   off.
> - **Forms.** How an error is associated with its field and announced.
> - **How it is verified.** Which check runs automatically, and what is only
>   ever caught by a person testing with a keyboard and a screen reader.
