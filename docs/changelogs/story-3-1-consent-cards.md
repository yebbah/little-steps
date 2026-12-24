# Changelog: Story 3.1, Consent cards

| | |
|---|---|
| Story | 3.1, issue #219 |
| Epic | 3, First launch, consent and the Family on this phone |
| Branch | feature/epic-3-issue-219-consent-cards |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-24 |
| Security report | [story-3-1-consent-cards.md](../security-reports/story-3-1-consent-cards.md) |

## Summary

The consent step:

- three plain consent cards: what's kept on this phone, how on-device AI uses it, and how sharing a Summary works;
- "I agree" after the third card;
- the "Consent not given" state, with "Read the cards".

Agreeing with no Family yet hands an in-memory consent to the Family step (Story 3.2), and nothing is written. Agreeing when the Family's consent version is old records the new version through `FamilyStore` and writes an audit event.

This story wires only the re-consent path: a Family with an old consent version sees the cards before the tabs. Story 3.2 wires the fresh-install path, and Story 3.3 moves the launch decision into `LaunchRoute`.

## Added

- **Domain:**
  - `Consent` (`currentVersion` "1", `isCurrent`) and `HeldConsent`;
  - `ConsentRead` and `ConsentGate.decide`, the pure gate decision;
  - `AuditKind.consentGiven`.
- **Services:**
  - `FamilyStore.recordConsent(version:)`;
  - `consentRead` and `consentGate`, which fail closed when the Family can't be read;
  - `needsConsent`;
  - `StoreContext.consentCardsShown`, a device flag that holds no Family data.
- **Features/Consent:** `ConsentFlowModel` (`start()`, `next`, `back`, `readAgain`, `agree`), `ConsentFlow`, `ConsentCard` and `ConsentNotGivenView`.
- **Catalog:** card headings and bodies, "n of 3", Next, Back, "Read the cards" and the save-failure line.

## Changed

- `RootView` shows the consent flow when the gate says so, and the tabs after the new consent is recorded. The Debug gallery, data screen and demo label are unchanged.
- READMEs: `Features/README.md` lists `Consent/` and `Domain/README.md` mentions `Consent`. `ios/README.md` and the root `README.md` were reviewed and need no change until first launch is complete (Story 3.3).
- `epic-3-context.md` is new. Its wording on reopening before agreeing matches the story.

## Fixed

None (new code). The review fixes are listed in the spec's triage log.

## Removed or deprecated

None.

## Security

The secret scan passes on the staged change and on the whole history. No Family data is written before "I agree". Details are in the [security report](../security-reports/story-3-1-consent-cards.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Bump `Consent.currentVersion` when the consent text changes; every Family sees the cards again | `ios/LittleSteps/Features/README.md` |
| Release | None | None |
| Deployment | None | None |
| CI | None | None |

## After you pull

`cd ios && xcodegen generate`.

## Tests

- **New positive tests:**
  - the flow starts at card 1 and sets the flag only in `start()`;
  - Next and Back move between the cards, and "I agree" shows only on card 3;
  - a held agree writes nothing and clears the flag;
  - a recorded agree sets the version and time and writes one `consentGiven` event, with the other data unchanged;
  - the gate decision covers old, current, no Family, unreadable, and after recording;
  - the flag is the only key added to the defaults.
- **New negative tests:**
  - after leaving without agreeing, the next start shows "Consent not given";
  - `recordConsent` with no Family or an empty version throws and saves nothing;
  - a failed save keeps card 3 and the flag;
  - an unreadable Family shows the cards and never hands out a held consent.
- **Non-regression:** 352 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2); the Release build has no Swift warnings; shell suite ios-project 41 passed.

## Deferred and known issues

- #249: tour checks for the heading focus on each card and the save-failure line, with the Story 3.3 tour. Target 2027-01-15.
