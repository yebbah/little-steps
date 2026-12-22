# Changelog: Story 27.4, Strategies, Restrictions and the Guardrail

| | |
|---|---|
| Story | 27.4, issue #214 |
| Epic | 27, Domain model on the device |
| Branch | feature/epic-27-issue-214-strategies-restrictions-guardrail |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-22 |
| Security report | [story-27-4-strategies-restrictions-and-the-guardrail.md](../security-reports/story-27-4-strategies-restrictions-and-the-guardrail.md) |

## Summary

Anything the app shows can now be checked against what the care team said to avoid.

- **Models:** Strategies and Restrictions are stored with their original wording, Source and origin, attached to Goals. A Restriction can also apply to the whole Family.
- **The check:** one Guardrail compares items with the Restrictions and the Child Profile's "avoid" sensitivities.
  - A built-in or AI suggestion that matches, or that can't be checked, is dropped.
  - Something a therapist prescribed is never dropped. It is shown with "Conflicts with a recorded Restriction — check with your therapist".
- **Guardrail cases:** the cases from the web version now run as Swift tests, with their expected results unchanged.

There are no screens yet.

## Added

- **Models** (in `LittleStepsSchemaV1`, which has not shipped): `Strategy`, `Restriction`, `StrategyRevision` and `RestrictionRevision`. Deleting the Family deletes them.
- **`GoalStore`:**
  - create and edit Strategies;
  - create, edit and retire Restrictions; each of these raises the Restriction version in the same save;
  - reads per Goal or Family;
  - `restrictionSet()`, which reads Restrictions and "avoid" sensitivities live.
- **Domain:**
  - `Guardrail` with `check` and `result`. A result is valid only for the version it was made for.
  - `PhraseMatcher`, ported from the web version. It understands lead-ins such as "no", "don't", "avoid" and "allergic to", lists, and singular and plural forms.
- **Copy:** the two flag texts (conflict, and check unavailable) are in the String Catalog.

## Changed

- The guardrail cases moved from YAML to JSON with identical content, because Swift reads JSON without a package.
- `LittleStepsApp` is unchanged; `GoalStore` was already injected.
- READMEs: `Domain`, `Models`, `Services`, `LittleStepsTests/Guardrails` and `ios/README.md`. `docs/CONTRIBUTING.md` describes the Guardrail rule. The root `README.md` was reviewed and needs no change.

## Fixed

None (new code). The review fixes, among them singular and plural forms that did not match, are listed in the spec's triage log.

## Removed or deprecated

- The YAML copies of the guardrail cases (replaced by JSON).

## Security

The secret scan passes on the staged change and on the whole history. This story adds the safety check itself. Details are in the [security report](../security-reports/story-27-4-strategies-restrictions-and-the-guardrail.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Every path that shows Activities, Plan items, Prep cards or Coach Tips must run `Guardrail.check`; add a guardrail case as a JSON file | `ios/LittleStepsTests/Guardrails/README.md` |
| Release | None | None |
| Deployment | The data store gains the Strategy and Restriction tables | None |
| CI | None | None |

## After you pull

`cd ios && xcodegen generate`.

## Tests

- **New positive tests:**
  - all 18 guardrail cases, built through the real Stores so that version changes are real;
  - prescribed items are flagged, never dropped;
  - AI items fail closed;
  - Goal and Family scope;
  - a cached result is invalid after a version change;
  - 16 singular and plural pairs match both ways;
  - every lead-in word;
  - semicolon and newline lists;
  - the set reads a sensitivity change live.
- **New negative tests:**
  - a Caregiver or unknown member as a Restriction Source;
  - unknown or closed Goals, on create and on edit;
  - a changed original wording;
  - retiring twice;
  - a Strategy with no Goals.
- **Non-regression:**
  - 270 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2);
  - the Release build has no warnings;
  - shell suite ios-project 29.

## Deferred and known issues

None. The scope step for AI items, which can add "check with your therapist", comes with Epic 13. Until then AI items are always dropped.
