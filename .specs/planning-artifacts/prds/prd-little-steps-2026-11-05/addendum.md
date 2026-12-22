# LittleSteps PRD — Addendum

This addendum holds detail that belongs in downstream documents, such as the architecture and UX specs, rather than in the PRD. It contains no personal data.

## A. Technology direction (product-owner decisions, 2026-12-22)

These decisions come from the approved [sprint change proposal of 2026-12-22](../../sprint-change-proposal-2026-12-22.md) (D-1 to D-6). They replace the web and Java direction of 2026-11-05 (Spring Boot, Keycloak, PostgreSQL, Docker, a React PWA and Ollama). That earlier text is kept in git history and under the tag `archive/web-stack`. The architecture spine settles the remaining choices.

| Concern | Decision |
| --- | --- |
| App | A native iPhone app in SwiftUI, in `ios/`, set up like the maintainer's Finmo app: XcodeGen `project.yml`, Swift 6, iOS 27, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`, approachable concurrency, a unit-test target and a scripted UI tour target. |
| Data | SwiftData on the phone. No iCloud sync. One Family and one Caregiver per phone in v1. |
| AI | Apple Intelligence on the device (Foundation Models), with curated content as the fallback where it is not available. |
| Text from documents (P2) | Read on the phone (Vision), extracted by on-device AI, reviewed as drafts. |
| Reminders | Local notifications. |
| Backup | A backup file the Caregiver exports, restores, or keeps in an iCloud Drive folder they choose once, as in Finmo. |
| Install | Built with Xcode on a Mac, installed with a free Apple account (reinstalled every 7 days). `DEVELOPMENT_TEAM` comes from the environment and is never committed. |
| Distribution and sharing | Need the paid Apple Developer Program; out of v1. Sharing is Epic 28 (proposal §6). |

## B. Device considerations

- **iPhone only in v1.** iPad, Android and the web are not supported.
- **Apple Intelligence** runs only on iPhones that support it, with the feature turned on. Every AI feature has a curated fallback, and the fallback is tested first.
- **The 7-day reinstall** of a free-account install keeps the app's data.
- **Share-sheet import** (receiving content from other apps) is not in v1. For FR-5 and FR-7, the Caregiver takes a photo, picks a screenshot, or pastes text.
- **Notifications** are local and need the Caregiver's permission, asked for in context, never on first launch.

## C. Data-model hints from common therapy document formats
- **SLP goal sheets:** often a Domain → Long-Term Goal → Short-Term Goal table, with no goal IDs, reissued each Goal Period (often quarterly).
  - Criterion types seen: X/Y trials, duration, count of new items, and frequency per session.
  - The Prompt Level and Context are usually written into the goal sentence itself.
- **OT reports:** often broad narrative goals (e.g. "support play participation") measured against a baseline from the initial consultation.
  - Progress is described in narrative phrases such as "evident", "developing", and "emerging".
  - Parent-reported observations are commonly cited as evidence.
- **Status Vocabularies:** a common set is Achieved / Achieved in [context] / Partially achieved / Not yet presented. The product therefore needs a Context qualifier on "Achieved".
- **Common home strategies (seeds for Coach Tips and the starter Activity set):**
  - Adapting repeated scripts by changing 1–2 words to fit the situation.
  - Sensory play actions: press, trace, squeeze, pop, blow.
  - Movement-based engagement.
  - Modelling with repeated exposure.
- **Report headers:** metadata in imported reports can contain errors, so every imported field must be editable (FR-5).
- **Therapy sessions and pricing:** therapy is usually paid per session and per discipline, which limits how often sessions happen. Home practice between them is where most repetition takes place. A session/package counter was considered and deferred.

## D. Starter Coach Tips (seed content)
**Shared reading:**
- The caregiver holds the book and controls the pace.
- Sit face to face at the child's eye level.
- Sing a familiar song about a picture.
- Let the child turn the page after a shared look.
- Keep each Practice Session to a few pages.

## E. Masking, guardrails and observability (for architecture)
- **Covering identifiers (FR-5):** everything runs on the phone, so nothing reaches an AI provider. On-device text recognition can still find likely identifiers (names, dates, phone numbers, addresses, ID numbers, clinic letterheads) and offer to cover them on the photo before it is kept. The Caregiver confirms or adjusts. *(Changed 2026-12-22.)*
  - The original stays in the app's own storage, with a retention timer (12 months; PRD §10).
- **Restriction checks (FR-9, FR-12):** put a deterministic check of each suggestion against the recorded Restrictions in front of model output, plus a scope classifier for "general engagement technique".
  - Keep the evaluation set (at least 30 cases; PRD §10) in the repo, and run it against the on-device model before every release.
- **Observability (PRD §6):** Apple's unified logging with private values. AI evaluation metrics, such as Restriction-check failures, "check with your therapist" rate, and tip helpfulness, come from the evaluation run, not from users. Logs carry IDs only, never child content or identifiers.
- **Audit log (PRD §5):** append-only, on the phone, scoped to the Family, and readable by the Caregiver.
