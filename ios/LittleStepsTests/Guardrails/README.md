# Guardrail cases

Cases for the on-device `Guardrail` (spine AD-10, AD-18). Each file holds a list of `cases`; a case has a `name`, `tags` and
`steps`. A step gives the Restriction set the Guardrail sees (`restrictions` with `text`, optional `goal`
(`a` or `b`), `retired` and `avoidTerms`; `sensitivities` with `text` and `avoid`), the `scope`
(`family`, `goal-a` or `goal-b`), `lookup: throws` to make the lookup unavailable, the `items` to check
(`kind`, `origin`, `text`) and what is `expect`ed for each (`outcome` of `keep` or `drop`, and `flags`).
`versionChanged: true|false` asserts whether the set's version differs from the previous step's.

The files came over from the web version unchanged. They are not compiled or run yet: Story 27.4 adds the Swift `Guardrail` and a Swift Testing test that reads every case here (converting the files to JSON if that is simpler). A case that needs a model is tagged `needs-model` and is skipped until Epic 13.
