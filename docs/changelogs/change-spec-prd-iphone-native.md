# Changelog: SPEC, PRD, architecture spine and UX for the native iPhone app

| | |
|---|---|
| Issue | Epic 26 #194 (steps 3, 4 and 5 of the sprint change proposal of 2026-12-22) |
| Kind | docs (planning change) |
| Origin | [sprint-change-proposal-2026-12-22.md](../../.specs/planning-artifacts/sprint-change-proposal-2026-12-22.md), sections 4.1 to 4.4 |
| Branch | docs/spec-prd-iphone-native |
| Commits | the hash is in the pull request |
| Date | 2026-12-22 |
| Security report | [change-spec-prd-iphone-native.md](../security-reports/change-spec-prd-iphone-native.md) |

## Summary

The SPEC and the PRD now describe v1 as a native iPhone app with all data on the device, one Caregiver per Family, no server and on-device AI. The approved edits from the proposal are applied as written. Each changed PRD section names the proposal.

## Added

- The iPhone architecture spine, `.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md` (AD-1 to AD-21), with its memlog and reviewer-gate notes. It is the SPEC's architecture companion. A table maps each web AD to its fate.

- PRD FR-19 "Build and install" (§4.7), which matches SPEC CAP-19. CAP-1 to CAP-19 now map one to one to FR-1 to FR-19.
- A v1 success signal (one iPhone, 4 weeks) in the SPEC and PRD §9. The pilot metrics stay, and apply once the app can be distributed.

## Changed

- The web spine of 2026-11-05 is marked superseded; it binds nothing. `docs/architecture.md` says it draws the retired web stack until Story 26.1 redraws it.
- SPEC architecture constraint: the iPhone spine's AD-1 to AD-21 bind.
- EXPERIENCE.md: native iPhone foundation, the system tab bar, first launch instead of sign-in and invites, local reminders, the cover review instead of the masking gate, backup and restore in Settings → Privacy, "delete everything" with no undo window, VoiceOver and Dynamic Type semantics instead of web semantics, and the flows (UJ-3 deferred to Epic 28). Offline, sync, invite and security-notice states are removed.
- DESIGN.md: tokens, colours, shapes and components unchanged; `px` read as points, `1rem` as 16pt; type tokens mapped to Dynamic Type text styles (the `rem` values and font stack stay, because the web frontend's token test reads them until Story 26.1); the tab bar; native reflow rules; tablet and laptop layouts removed.

- SPEC: the title, CAP-1, CAP-5, CAP-13, CAP-17, CAP-19, the constraints (privacy, platform, deployment and cost, speed, resilience, observability, supply chain, architecture, demo data), the non-goals and the success signal.
- PRD: user journeys UJ-0 to UJ-4 (UJ-3 is deferred to Epic 28), the glossary (Family, Caregiver), FR-1, FR-5, FR-13, FR-17, §5 privacy, §6 NFRs, §7, §8 scope, §9 and the §10 decisions. Superseded decisions are struck through, not deleted.
- PRD addendum: sections A (technology direction) and B (device considerations) are rewritten for the iPhone, and section E (masking, observability, audit log) is adapted to on-device processing. The web text is in git history and under the tag `archive/web-stack`.
- One addition to the proposal's wording, made to stay consistent with AD-12: the SPEC privacy constraint keeps the rule that AI requests carry only the nickname or "the child".

## Fixed

None.

## Removed or deprecated

- PRD decisions superseded: the hosted-AI and masking decisions, the PWA decision, the invite-only pilot, the US$5 cost ceiling and the 7-day undo of deletion.
- NFR-21 (hardened images) is retired.

## Security

Planning documents only; no code, dependency or image changes. See [the security report](../security-reports/change-spec-prd-iphone-native.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | reviewed, no change (the README is rewritten in Story 26.1) | — |
| Development | reviewed, no change | — |
| Release | reviewed, no change | — |
| Deployment | reviewed, no change | — |

## After you pull

Nothing to do.

## Tests

Not applicable (planning change). `deploy/check-records.sh` passes. A search of the SPEC, PRD and addendum for web terms (PWA, browser, Keycloak, server, sign-in, invite, push, hosted) finds only deliberate notes of what changed.

## Deferred and known issues

- The epic files still describe the web design. They are updated in the next steps of the proposal (section 5), and the proposal wins where they disagree.
- `epics/requirements.md` still lists the old FR and NFR wording; it is rewritten with the Epic 26 and 27 files (proposal step 6).
