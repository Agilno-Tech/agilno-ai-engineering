# UX Copy

> **Status:** DRAFT (v0.1). Part of the functional specification.
> Approve before implementing the related area.

## Scope

The words the product says to its user. Tone, terminology, error and empty
state wording, button and label conventions, and the locale rules for the
project's UI language.

`ux-language-guardian` reads this file on every frontend diff. Until it is
written the guardian runs with its built-in rules and reports
`UX_COPY_SPEC_MISSING` as a warning, so this is the file that turns that
warning off.

## Conventions

> Fill this in: the concrete, enforceable rules for this area. Guardians and the
> three-pass review check against what you write here.
>
> Worth covering, because the guardian checks each of them and has no
> project-specific rule to check against until you write one:
>
> - **Tone.** Formal or informal address, and whether it is consistent across
>   errors, confirmations and empty states.
> - **Forbidden words.** The technical vocabulary that must never reach a user.
>   `endpoint`, `validation failed`, `null`, `internal server error` and the
>   like. The guardian already fails on a starter list, this is where a project
>   extends it.
> - **Error message shape.** What a user is told when something breaks: what
>   happened, what it means for them, and what to do next.
> - **Empty and loading states.** The wording pattern, so every screen agrees.
> - **Locale rules for the UI language.** Diacritics, declension, plural forms,
>   date and number formats. This set ships no language pack for any language,
>   so a project that wants these enforced writes them here.
