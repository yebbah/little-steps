---
epic: 3
title: First launch, consent and the Family on this phone
status: planned
phase: P1
build-order: 3
---

# Epic 3: First launch, consent and the Family on this phone

On first launch a Caregiver reads three plain consent cards, agrees, and creates the Family with their own display name. Nothing is kept before they agree. Every later record is attributed to them. There is no account, sign-in or invite.

Rewritten by the sprint change of 2026-12-22 ([proposal](../sprint-change-proposal-2026-12-22.md)). It replaces the web Epic 3 ([epic-03-sign-in-family-consent.md](epic-03-sign-in-family-consent.md), superseded; its stories #44–#53 are closed). Epic issue #4. Stories are below for review; their sub-issues are created when the epic is approved.

**Done when:**
- A fresh install opens to the consent cards. After "I agree" and a display name, the app opens to Today, and the Family and Caregiver exist in the store with the consent version and time.
- Closing the app at any point before "I agree" keeps nothing; reopening starts the cards again. Closing it after "I agree" but before the Family is created resumes at the Family step.
- A new consent version shows the cards again before anything else, and the data stays.
- The Caregiver can change their display name in Settings; past records keep their attribution.
- A Debug launch with `-demo-data` skips first launch (the demo Family has consent).
- The Definition of done in the index is met (secret scan clean, full test suite passing, release note).

## Requirements covered

- **FRs:** FR-1 (Caregiver and Family on this iPhone, consent, attribution).
- **NFRs:** NFR-8 (tone), NFR-14 (accessibility), privacy (§5: consent first, display name only, data on the phone).
- **Architecture (iPhone spine):** AD-2 (one Family, consent version, nothing written before consent), AD-4 (writes through `FamilyStore`), AD-5 (`AuditEvent`), AD-15 (copy in the String Catalog), AD-18 (tour coverage).
- **UX:** EXPERIENCE.md › Consent cards, First launch (Information Architecture), State Patterns › Consent not given, Privacy & Consent Surfaces, Flow 0 steps 1–3.
- **Not in this epic:**
  - The Child Profile, first Care Team Member and first Goal steps of first launch come with Epics 4 and 5; they slot in after the Family step.
  - The reminders offer at the end of first launch comes with Epic 16.
  - The audit log viewer, backup and delete everything come with Epic 17.
  - Sharing a Family with a co-caregiver is Epic 28 (P2, parked).

## Build order

- 3.1, then 3.2, then 3.3.

## Stories

### Story 3.1: Consent cards

As a Caregiver opening LittleSteps for the first time,
I want to read in plain words what is kept on this phone, how on-device AI uses it and how sharing a Summary works, and agree before anything is kept,
So that I know exactly what I'm agreeing to.

**Acceptance Criteria:**

**Given** a store with no consent for the current consent version
**When** the app opens
**Then** it shows the three consent cards and nothing else: what's kept on this phone, how on-device AI uses it, how sharing a Summary works. Each card is full width, shows "n of 3", has a heading and body copy from the String Catalog, and reads on its own. There are no checkboxes and nothing is pre-ticked. A primary "I agree" follows the third card.
**And** VoiceOver focus lands on each card's heading when it is shown, and Back returns to the previous card (EXPERIENCE.md › Accessibility Floor).
**And** the cards' copy passes the tone check, and says plainly that nothing is sent to a server and that there is no account.

**When** the Caregiver chooses "I agree"
**Then** the consent version and time are held for the Family step (Story 3.2); nothing is written to the store yet, because there is no Family to hold it (AD-2).

**Given** the Caregiver leaves the cards without agreeing
**When** they open the app again
**Then** it shows "LittleSteps needs your agreement to keep your family's information on this iPhone. You can read the cards again whenever you're ready." with "Read the cards" (State Patterns › Consent not given). Nothing has been kept.

**Given** an existing Family whose `consentVersion` is older than the app's current consent version
**When** the app opens
**Then** the cards show again before any other screen; "I agree" updates the Family's `consentVersion` and `consentedAt` through `FamilyStore` and writes an `AuditEvent` (`consent_given`). The Family's data is untouched.
**And** tests cover: first launch, leaving without agreeing, an old consent version, and agreeing.

### Story 3.2: Create the Family and your display name

As a Caregiver who has agreed,
I want to create our Family with the name I'd like to be shown,
So that everything I add from now on is kept for our Family and shows who logged it.

**Acceptance Criteria:**

**Given** the Caregiver has agreed in Story 3.1
**When** the Family step shows
**Then** it asks only for a display name (required, a hint says a first name or "Mum", "Dad" is fine; no email, no surname), with week start defaulting to Monday and changeable later in Settings.
**And** "Continue" calls `FamilyStore.createFamily(displayName:consentVersion:)` (Story 27.1), which creates the Family and the Caregiver with the consent version and time in one save, and writes `AuditEvent`s `consent_given` and `family_created` (AD-2, AD-4, AD-5).
**And** the app then opens Today. Until Epics 4 and 5, Today shows the first-run state "Let's add your first goal." (State Patterns › First run).

**Given** the app is closed after "I agree" and before "Continue"
**When** it opens again
**Then** it shows the Family step again with the consent still held for this launch only; if the app was killed and the held consent is gone, it starts at the cards. Nothing half-made is ever in the store.

**Given** Settings
**When** the Caregiver changes their display name
**Then** `FamilyStore` updates the Caregiver, records an `AuditEvent`, and every record shows the new name, because records store the Caregiver's ID, not the name.
**And** Settings also lets the Caregiver change the week start, which takes effect from the next week (AD-7).

### Story 3.3: First-launch routing and the demo boundary

As a developer,
I want one place that decides what the app shows at launch,
So that consent can never be skipped and demo mode never touches real data.

**Acceptance Criteria:**

**Given** `App` at launch
**When** it decides the first screen
**Then** one `LaunchRoute` function in `Domain` (pure, unit-tested) picks: the consent cards (no Family, or an old consent version), the Family step (consent held, no Family), or the tabs (a Family with current consent). No feature view can be shown before it returns the tabs.

**Given** a Debug build with `-demo-data`
**When** the app launches
**Then** `LaunchRoute` returns the tabs, because the demo Family has current consent, and the real store is never opened (Story 27.6).

**Given** `LittleStepsTour`
**When** it runs
**Then** it walks a fresh install through the three cards, "I agree", the display name and Today, and separately checks the "Consent not given" state and the re-consent path, at the default text size and at AX5.

**Given** the epic is complete
**When** it is closed
**Then** `docs/release-notes/epic-03-first-launch-consent.md` is published, and the README's first-run notes describe first launch.
