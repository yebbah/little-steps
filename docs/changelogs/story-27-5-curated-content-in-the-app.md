# Changelog: Story 27.5, Curated content in the app

| | |
|---|---|
| Story | 27.5, issue #215 |
| Epic | 27, Domain model on the device |
| Branch | feature/epic-27-issue-215-curated-content |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-23 |
| Security report | [story-27-5-curated-content-in-the-app.md](../security-reports/story-27-5-curated-content-in-the-app.md) |

## Summary

The app ships a starter library of 18 Activities (3 per Domain family), each with its own Cues, plus 15 Coach Tips. The library sits on the phone, so Prep and Coach Tips never wait on AI or a connection.

The content is invented and generic:

- play-based, using everyday household things;
- no food as material and no hand-over-hand prompting;
- every Activity that uses water, bubbles, cloth or small objects carries a short safety note.

`ContentLibrary` reads it once. Every item it returns has passed the Guardrail against the current Restrictions; if the Restrictions can't be read, nothing is returned. A qualified professional reviews the library before real use (#244).

## Added

- **Content:** `Resources/Content/activities.json` (18 Activities with nested Cues) and `coach-tips.json` (15 tips). Each item has a slug, a content version and an ID derived from the slug (UUIDv5 under a fixed namespace).
- **Domain:**
  - `CuratedActivity`, `CuratedCue`, `CoachTip` and `ContentNamespace`.
  - `ContentValidator`, which checks:
    - required fields and bounds;
    - unique slugs and known tip links;
    - Domains that map to a family;
    - the tone check;
    - food and physical-prompting words;
    - safety notes where needed;
    - library size per family.
- **Services:** `ContentLibrary` with Guardrail-checked reads:
  - Activities by scope or Goal Domain;
  - an Activity by ID and its Cues;
  - Coach Tips by Domain and moment, or by an Activity's links;
  - `loadFailed`.

  Every read needs a `GuardrailScope`.

## Changed

- `LittleStepsApp` creates `ContentLibrary` with the live Restriction set from `GoalStore` and puts it in the environment.
- READMEs:
  - `Domain`, `Services` and `Resources`;
  - `Resources/Content`, which covers the item format, the content rules, how to add an item and the review note.

  The root `README.md` was reviewed and needs no change.

## Fixed

None (new code). The review fixes are listed in the spec's triage log.

## Removed or deprecated

None.

## Security

The secret scan passes on the staged change and on the whole history. Curated content is never written to the store, and every item passes the Guardrail before it is returned. Details are in the [security report](../security-reports/story-27-5-curated-content-in-the-app.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Add or change curated content in the JSON files, then bump `contentVersion` on a change; never change a slug | `ios/LittleSteps/Resources/Content/README.md` |
| Release | The library ships in the app bundle | None |
| Deployment | None | None |
| CI | None | None |

## After you pull

`cd ios && xcodegen generate`.

## Tests

- **New positive tests:**
  - the shipped library validates, with at least 3 Activities per family and at least 12 tips;
  - IDs are UUIDv5 (the RFC example vector), and the namespace and two shipped IDs are pinned;
  - with no Restrictions everything is returned;
  - a Family Restriction drops the matching Activity;
  - a Goal Restriction drops items only for that Goal, including tips and lookups by ID;
  - each text part of an Activity (purpose, a variation, a Cue, what to observe) can trigger a drop;
  - a Restriction saved through `GoalStore` drops an Activity;
  - the bundle is parsed once;
  - reading writes nothing to the store.
- **New negative tests:**
  - duplicate slugs;
  - missing fields and out-of-range values;
  - unknown tip links;
  - unmapped Domains;
  - tone failures;
  - food words and physical-prompting wording, with "price tag" not flagged as food;
  - a missing safety note;
  - a family with no Activities;
  - an unavailable Restriction set returns nothing;
  - a missing or broken content file fails, naming the file.
- **Non-regression:**
  - 310 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2);
  - the Release build has no warnings and contains both JSON files;
  - shell suite ios-project 29.

## Deferred and known issues

- #244: professional review of the starter library before v1 is used with real routines. Target 2027-04-01.
- #245: match a Goal's free-text Domain to curated items (for the Library and Plan in Epic 7). Target 2027-02-15.
