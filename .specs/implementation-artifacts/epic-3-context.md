# Epic 3 Context: First launch, consent and the Family on this phone

<!-- Compiled from planning artifacts. Edit freely. Regenerate with compile-epic-context if planning docs change. -->

## Goal

On first launch, a Caregiver reads three plain consent cards, agrees, and creates the Family with their own display name. The app then opens to Today. Nothing is kept before they agree, and every later record is attributed to them. There is no account, sign-in or invite. This is the first real (non-demo) path into the app: after it, a fresh install on an iPhone reaches the tabs with a real Family in the store. It replaces the retired web sign-in epic.

## Stories

- Story 3.1: Consent cards
- Story 3.2: Create the Family and your display name
- Story 3.3: First-launch routing and the demo boundary

## Requirements & Constraints

- Consent comes first. Until a Family exists with the current consent version, the app shows only first launch. No Family data is written before "I agree". The consent version and time are held in memory until the Family is created.
- Closing the app before "I agree" keeps no Family data. On reopening, the app shows "Consent not given" with "Read the cards" (only a device flag that holds no Family data remembers that the cards were shown). After "I agree" but before the Family is created, the Family step can resume for the same launch only. If the app was killed, it starts at the cards. Nothing half-made is ever in the store.
- A new consent version shows the cards again before anything else. "I agree" then updates the Family's consent version and time and writes an audit event. The data stays.
- The Family step asks only for a display name: required, with a hint that a first name or "Mum"/"Dad" is fine. It asks for no email and no surname. Week start defaults to Monday and can be changed in Settings.
- Settings lets the Caregiver change their display name (with an audit event) and the week start (effective from the next week). Records store the Caregiver's ID, so past records show the new name.
- Privacy: everything stays on this phone, and the cards say plainly that nothing is sent to a server and there is no account. A display name is the only personal detail asked for.
- Tone and accessibility: all copy is in the String Catalog and passes the tone check. VoiceOver focus lands on each card's heading, and Back returns to the previous card. The flow works at AX5.
- A Debug `-demo-data` launch skips first launch (the demo Family has current consent) and never opens the real store.
- The epic ends with the Definition of done: secret scan clean, full test suite passing, a release note (`docs/release-notes/epic-03-first-launch-consent.md`), and README first-run notes describing first launch.

## Technical Decisions

- **Writes:** all writes go through `FamilyStore`, so views never set properties on a saved model. `createFamily(displayName:consentVersion:)` (Epic 27) creates the Family and Caregiver in one save. It writes `consent_given` and `family_created`, and refuses a second Family. Re-consent and the display-name change are new `FamilyStore` methods. Each saves once and records an `AuditEvent`, which holds IDs, enums and timestamps only.
- **Consent version:** the app's current consent version is one constant, compared with `Family.consentVersion`.
- **Launch routing:** one pure `LaunchRoute` function in `Domain`, unit-tested, decides the first screen:
  - the consent cards, when there is no Family or the consent version is old;
  - the Family step, when consent is held and there is no Family;
  - the tabs, when a Family has current consent.

  No feature view can show before it returns the tabs. `Domain` imports only Foundation.
- **The phone's Caregiver** is found through the stored local Caregiver ID (Epic 27). Code never assumes there is only one Caregiver.
- **Debug only:** development launch arguments and demo code stay inside `#if DEBUG`.
- **Tests:** Swift Testing against an in-memory container covers first launch, leaving without agreeing, an old consent version, agreeing, and the routing table. `LittleStepsTour` walks a fresh install through the cards, "I agree", the display name and Today. It also checks "Consent not given" and re-consent at the default text size and at AX5. The tour runs locally; it is not in CI (#232).

## UX & Interaction Patterns

- **Consent cards:** three full-width cards, each showing "n of 3" with a heading and body, and each readable on its own:
  1. what's kept on this phone;
  2. how on-device AI uses it;
  3. how sharing a Summary works.

  There are no checkboxes and nothing is pre-ticked. A primary "I agree" follows the third card.
- **Consent not given:** "LittleSteps needs your agreement to keep your family's information on this iPhone. You can read the cards again whenever you're ready.", with "Read the cards". Nothing else opens.
- **After the Family step:** Today shows the first-run state "Let's add your first goal." until the Child Profile and Goal steps arrive (Epics 4 and 5). Those steps slot in after the Family step.
- **Shared components:** use the Epic 26 controls, surfaces, theme tokens and the existing Settings screen. Copy comes from the catalog, never hard-coded.

## Cross-Story Dependencies

- Build order: 3.1, then 3.2, then 3.3.
- Depends on:
  - Epic 26: project, catalog, tone check, controls, tab shell, Settings and tour;
  - Epic 27: `FamilyStore`, `AuditEvent`, `FamilyCalendar`, the local Caregiver ID, and demo data with its isolation.
- Feeds Epics 4 and 5 (Child Profile, Care Team and first Goal steps after the Family step), Epic 16 (reminders offer at the end of first launch), Epic 17 (audit log viewer, delete everything) and Epic 28 (each co-caregiver gives their own consent).
