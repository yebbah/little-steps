# Guardrail cases

Cases for the on-device `Guardrail` (spine AD-10, AD-18). Each file holds a list of `cases`; a case has a `name`, `tags` and
`steps`. A step gives the Restriction set the Guardrail sees (`restrictions` with `text`, optional `goal`
(`a` or `b`), `retired` and `avoidTerms`; `sensitivities` with `text` and `avoid`), the `scope`
(`family`, `goal-a` or `goal-b`), `lookup: throws` to make the lookup unavailable, the `items` to check
(`kind`, `origin`, `text`) and what is `expect`ed for each (`outcome` of `keep` or `drop`, and `flags`).
`versionChanged: true|false` asserts whether the set's version differs from the previous step's.

The cases are JSON files (`*.json`, converted from the YAML that came over from the web version in Story 26.1; the expectations are unchanged), because Swift reads JSON without a third-party package. `GuardrailCaseTests` reads every file in this folder from the repository and runs each case: every step builds its Restrictions and sensitivities through the real `GoalStore` and `ChildStore`, adding, editing or retiring relative to the previous step (Restrictions are matched by position; new wording is a new Restriction, since `originalText` is write-once), reads the set with `GoalStore.restrictionSet()` (`lookup: throws` passes `nil`), runs `Guardrail.check`, and asserts each item's outcome and flags and, when given, `versionChanged`. `origin` values are `curated`, `prescribed`, `ai_suggested`; flags are `restriction-conflict` and `check-unavailable`.

A case tagged `needs-model` is skipped, and its name is printed, until Epic 13. None is tagged yet. To add a case, add it to a file here; no code change is needed. A new file only has to be a `.json` file with a `cases` list.
