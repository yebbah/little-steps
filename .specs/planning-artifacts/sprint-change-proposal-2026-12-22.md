---
date: 2026-12-22
status: approved
scope: major
trigger: replace the web and Java platform with a native iPhone app built like Finmo
supersedes-in-part: sprint-change-proposal-2026-11-09.md (build order of Epics 3 to 6 and 25)
---

# Sprint change proposal: a native iPhone app, on the device

## 1. Issue summary

**Trigger.** On 2026-12-21 and 2026-12-22 the maintainer decided to replace the platform with a native iPhone app, built the same way as the maintainer's Finmo app (`~/Dev/finmo/ios`).

**Type.** A strategic pivot. The product's purpose (Goals into short Activities, Prep, Review, Summaries for the Care Team) does not change. The platform, the deployment model and the pilot model do.

**Decisions already made by the maintainer:**

| # | Decision |
| --- | --- |
| D-1 | Native iPhone app in SwiftUI, set up like Finmo: XcodeGen `project.yml`, Swift 6, iOS 27, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`, approachable concurrency, a unit-test target and a scripted UI tour target, `DEVELOPMENT_TEAM` from the environment and never committed. |
| D-2 | Data stays on the iPhone in **SwiftData**, with **no iCloud sync**. One Caregiver per Family on one phone for v1. Sharing with a co-caregiver waits until SwiftData supports sharing, or until it is built later (section 6). |
| D-3 | **No paid Apple Developer Program** for now. The app is installed from Xcode with a free account and reinstalled every 7 days, as with Finmo. |
| D-4 | **iPhone only.** Android, browser and laptop users are out of scope for v1. iPad can come later. |
| D-5 | The Java backend, Keycloak, PostgreSQL, Docker Compose, Mailpit, the React/Vite PWA and Ollama are retired. AI runs on the device through Apple Intelligence, with curated content as the fallback. |
| D-6 | The app lives in `ios/` in this repository. The web and Java code is archived under the tag `archive/web-stack` on commit `c1a39bf` (the finished Epic 25), not merged, and is then removed from `main`. |

**Evidence that shaped D-2 and D-3:**
- SwiftData's CloudKit integration supports only the private database (one person's own devices). Apple's developer support says it does not support CloudKit sharing, and WWDC26 announced nothing on it. Apple recommends Core Data's `NSPersistentCloudKitContainer` for sharing. ([forum thread](https://developer.apple.com/forums/thread/825496), [forum thread](https://developer.apple.com/forums/thread/756721))
- iCloud and push need a paid membership; free personal teams cannot use them. ([Apple DTS answer](https://developer.apple.com/forums/thread/811929), [enabling CloudKit](https://developer.apple.com/documentation/cloudkit/enabling-cloudkit-in-your-app))
- With no iCloud and no paid account, a device-only app built exactly like Finmo is the simplest working route, and it needs no server, no hosting and no container images.

## 2. Impact analysis

### 2.1 What the pivot removes

- **The server side:** accounts, sign-in, invites, tenancy, Keycloak, the API contract, Flyway, server jobs, Docker images, Tailscale, the image scans and `dhi.io`.
- **The open security block (#193):** it applies to code that leaves `main`. It and the other web-only issues are closed as superseded.
- **Offline engineering:** the app is offline by nature, because all data is on the phone. The outbox, the snapshot and replay (AD-5, AD-15, Epic 10) are no longer needed.
- **Identifier masking for AI:** it existed so that nothing identifying reached a hosted AI provider. With on-device AI, nothing leaves the phone. The privacy rule still holds ("no identifiers are required anywhere"), but the masking review is no longer a safety gate.

### 2.2 What the pivot costs

- **No co-caregiver in v1.** CAP-1's "an invited Caregiver sees the same Goals, Plan and Observations" cannot be met. Every Observation is still attributed to the one Caregiver, so the data model is ready for sharing later.
- **No multi-Family pilot yet.** Without TestFlight (paid program), the app cannot be installed on other families' phones. The 8-week pilot and its success signal (SPEC "Success signal") move from v1 to "after distribution". v1 is tried by the maintainer on one phone.
- **No push.** Reminders become local notifications, which need no paid account.
- **Apple Intelligence availability.** On-device AI runs only on iPhones that support Apple Intelligence. Every AI feature already has a curated fallback (AD-12), and that fallback becomes the normal path on other phones.
- **The built work.** Epics 1, 2 and 25 (about six weeks of work) are not carried over as code. What carries over: the domain model and its rules (Restrictions, `Guardrail`, revisions, Sources), the design tokens and the copy catalog, the demo data content, and the UX flows.

### 2.3 Epic impact

| Epic | Status now | Impact |
| --- | --- | --- |
| 1 Local environment | done | **Superseded.** Archived. Replaced by Epic 26 (Xcode project, scripts, CI). |
| 2 App shell and design | done | **Superseded.** Tokens, type scale, copy catalog and the tone check carry over as content; the code is rebuilt in SwiftUI in Epic 26. |
| 25 Demo Family and foundations | done, not merged | **Superseded.** Archived under the tag. Its model, `Guardrail` and demo content are rebuilt on the device in Epic 27. |
| 3 Sign-in, Family and consent | approved, not started | **Replaced** by a smaller epic: first launch, consent, the Family and the Caregiver on this phone. No accounts, invites or console. Sub-issues #44–#53 closed as superseded. |
| 4, 5, 6 Setup (forms) | planned | **Kept**: forms, editing and history in SwiftUI. Their read side is in Epic 27. |
| 7 to 9 Core loop | planned | **Kept**, rebuilt in SwiftUI on SwiftData. |
| 10 Offline practice | planned | **Retired.** The app is offline by nature. Its one remaining rule (nothing lost if the app is closed mid-session) moves into Epic 9. |
| 11, 12 | planned | **Kept.** |
| 13 AI foundation | planned | **Rewritten**: Apple Intelligence on the device (Foundation Models), allow-listed inputs, the `Guardrail`, a curated fallback. No Ollama, Spring AI or usage budget. The evaluation set stays a release gate, run against the on-device model. |
| 14 Summary | planned | **Kept**: the PDF is rendered on the phone and shared through the share sheet. |
| 15 Appointment Feedback | planned | **Kept.** |
| 16 Reminders | planned | **Rewritten**: local notifications only. Security notices to other Caregivers are dropped (there are none in v1). |
| 17 Privacy controls | planned | **Rewritten**, like Finmo: export a backup file, restore it, back up to an iCloud Drive folder chosen once (a file, not CloudKit), delete everything with a typed confirmation. No server purge, retention job or audit server. The audit log stays, on the phone. |
| 18, 19 Import (P2) | planned | **Rewritten**: text read on the phone (Vision), extraction by on-device AI, draft review. Masking becomes optional covering of a photo before it is kept. |
| 20 to 23 (P2) | planned | **Kept**, on the device. |
| 24 Assistive tech (P2) | planned | **Narrowed** to VoiceOver on iPhone, with Dynamic Type and Voice Control passes. |
| **26 (new)** | | **iPhone foundation**: Finmo's project setup, design tokens and components in SwiftUI, the copy catalog and tone check, the tab shell, CI with `xcodebuild test`, removal of the web stack from `main`. P1, built first. |
| **27 (new)** | | **Domain model on the device**: SwiftData models for the Family, Caregiver, Child Profile, Care Team, Goals, Goal Periods, Strategies and Restrictions, revision history, the `Guardrail` in Swift, and demo data behind Finmo's `-demo-data` launch argument. P1, built second. |
| **28 (new, P2, parked)** | | **Sharing a Family**: co-caregivers through iCloud sharing. Needs the paid program and a storage choice (Core Data sharing or a custom sync). Not scheduled. |

**New build order:** 26, 27, then 3 (rewritten), 7, 8, 9, 11, 12, 13, 4, 5, 6, 14, 15, 16, 17, then P2. The core loop still runs on demo data before the setup screens, as decided on 2026-11-09.

### 2.4 Artifact conflicts

| Artifact | Conflict | Owner |
| --- | --- | --- |
| SPEC | Platform ("a responsive PWA with no native app"), the non-goal "native apps", deployment and cost, privacy (operator, server purge, encryption at rest), supply chain, CAP-1, CAP-5, CAP-13, CAP-19, the demo identity, the success signal. | PM |
| PRD | Same sections, plus §6 NFRs (browsers, hosting, cost) and the pilot plan. | PM |
| Architecture spine | Written for a Spring modular monolith and a PWA. About two thirds of the decisions are retired or rewritten (table in 4.3). A new spine for the iPhone app is needed. | Architect |
| UX (EXPERIENCE, DESIGN) | Web-only parts: browser support, the install offer, the service worker, the `-apple-system-body` CSS work-around, bottom nav versus left rail, the web share fallback, push permission. The flows, tone, tokens and component intent stay. | UX |
| Epics and requirements | Section 2.3. | PM / SM |
| Repo docs | `AGENTS.md` (stack line), `docs/CONTRIBUTING.md` (security gate, images, branch and story rules that name the web stack), the README, `security/`, `.github/workflows/`, the release-note tooling. | Dev |

## 3. Recommended approach

**A combination: MVP review plus a rollback of the built web stack (archived, not lost).** A direct adjustment does not fit: the platform, the deployment and the pilot model all change.

- **Effort:** high for planning (SPEC, PRD, a new spine, UX adaptation), then a reset of the build. Epics 26 and 27 replace about six weeks of web work, but more simply: no server, no images, no offline layer, no auth.
- **Risk: medium.**
  - Without sharing, v1 cannot be tried by two caregivers or by pilot families. Mitigation: the model keeps a Family root and per-Caregiver attribution, so Epic 28 adds sharing without a migration of meaning.
  - Apple Intelligence may be missing on the test phone. Mitigation: the curated fallback is the default path and is tested first.
  - The 7-day reinstall is a nuisance. Mitigation: as with Finmo, data survives a reinstall; the paid program can be joined at any time without code changes, apart from Epic 28.
- **Timeline:** P1 is shorter than the web plan, because Epic 10 goes away and Epics 3, 16 and 17 shrink.

## 4. Detailed change proposals

### 4.1 SPEC (`.specs/specs/spec-little-steps/SPEC.md`)

**Title.** OLD: `LittleSteps v1 (invite-only pilot)` → NEW: `LittleSteps v1 (iPhone, on the device)`.

**Constraints, Platform.**
OLD: A responsive PWA with no native app. Every feature works uninstalled in current Chrome, Safari, Firefox, Edge and Samsung Internet. Install is offered where the browser supports it. Support is claimed only for browsers whose automated test results are recorded…
NEW: A native iPhone app (SwiftUI, iOS 27), built like Finmo. iPhone only; iPad and other platforms are not supported in v1. Support is claimed for the iOS versions and simulators whose automated test results are recorded.

**Constraints, Deployment and cost.**
OLD: Runs end to end, AI included, on a Mac with no paid services. Portable to low-cost hosting without code changes. At most US$5 per Family per month at pilot usage.
NEW: Everything runs on the iPhone, AI included. There is no server to host and no paid service. It is built with Xcode on a Mac and installed with a free Apple account (reinstalled every 7 days). Distribution to other families (TestFlight, the App Store) needs the paid Apple Developer Program and is out of v1.

**Constraints, Privacy.**
OLD: … Only the Family's Caregivers can access Family data, with no operator access except time-limited support access granted by a Caregiver. An append-only audit log is visible to the Family. All data is encrypted in transit and at rest. Caregivers can do a full export. Family deletion needs a typed confirmation, notifies the other Caregivers and can be undone for 7 days. All data is deleted on a pre-announced schedule when the pilot ends.
NEW: No identifiers are required anywhere. All Family data stays on the iPhone, in the app's own storage, protected by iOS data protection. Nothing is sent to any server; AI runs on the device. There is no operator and no operator access. An append-only audit log on the phone is visible to the Caregiver. The Caregiver can export a full backup file, restore it, and keep a daily backup in an iCloud Drive folder they choose. Deleting all data needs a typed confirmation.

**Constraints, Observability.**
OLD: Structured logs, traces and AI evaluation metrics. Logs never contain child content or identifiers.
NEW: Logs use Apple's unified logging with private-by-default values. They never contain child content or identifiers. AI evaluation results are recorded by the evaluation run, not collected from users.

**Constraints, Supply-chain security.**
OLD: Every commit passes a vulnerability scan (secrets, dependencies and images)… Container images come from Docker Hardened Images where available…
NEW: Every commit passes a secrets scan (pre-commit hook and CI). Third-party Swift packages are avoided; any package added is pinned to an exact version, listed in the release note, and checked against published advisories before it is added and before each release. There are no container images.

**Constraints, Demo identity.**
OLD: Until sign-in is built, a seeded demo Caregiver and Family let the core loop be tried. It is enabled by a flag in the local and test profiles only…
NEW: **Demo data.** Debug builds only: the launch argument `-demo-data` loads an invented demo Family into an in-memory store, as in Finmo. It never touches the real store and does not exist in a Release build.

**Constraints, Speed.** Unchanged, plus: on-device AI tips appear within 2 seconds or are skipped.

**Constraints, Resilience.**
OLD: Practice Session data survives a dropped connection. Prep cards and starter tips for the current Plan work offline.
NEW: Everything works with no connection. A Practice Session survives the app being closed or killed.

**CAP-1.**
OLD: A Caregiver signs in, gives consent, creates or joins a Family by invite, and can leave or remove other Caregivers. Success: Without consent the account can't be used. An invited Caregiver sees the same Goals, Plan and Observations. Every write is attributed. Removal notifies the remaining Caregivers. Sign-in works in every supported browser, installed or not.
NEW: **Caregiver and Family on this iPhone.** On first launch the Caregiver gives consent and creates the Family and their own Caregiver record (display name only). Success: without consent the app shows nothing else. Every write is attributed to the Caregiver. There is no sign-in. Sharing a Family with a co-caregiver is Epic 28 (P2, parked).

**CAP-5 (P2).** In "success", OLD: Identifiers are detected and masked, and the Caregiver confirms before any AI call. No unmasked identifier ever reaches the AI provider. → NEW: Text is read and extracted on the phone; nothing is sent anywhere. The Caregiver can cover parts of a photo before it is kept. (The rest is unchanged.)

**CAP-13.** OLD: … push reminders are opt-in after install. → NEW: … reminders are local notifications, opt-in. (The rest is unchanged.)

**CAP-17.** OLD: … It exports as a PDF or through the share sheet. → NEW: … The PDF is made on the phone and shared through the share sheet.

**CAP-19.**
OLD: Local development environment (PostgreSQL, Keycloak, Mailpit, Tailscale, `dev-up` and `dev-down`).
NEW: **Build and install.** A developer generates the Xcode project with one XcodeGen command, runs the tests with one `xcodebuild` command on a simulator, and installs a Release build on an iPhone with the commands in `ios/README.md`. CI runs the unit tests on every pull request.

**Non-goals.** Remove "Native apps". Add: "Android, web and iPad apps", "Sharing a Family between Caregivers (Epic 28, P2)", "Any server, account or sign-in".

**Success signal.** OLD: Over an 8-week invite-only pilot… → NEW: v1 is tried by the maintainer on one iPhone with real routines for 4 weeks: the core loop is used on at least 3 days a week, and a Summary is shared with a Care Team Member. The multi-Family pilot and its three measures (PRD §9) start once the app can be distributed (paid program).

### 4.2 PRD

Update §5 (privacy), §6 (platform, browsers, deployment, cost), the pilot plan and §9 (success measures) to match 4.1. FR-1 is rewritten as CAP-1 above. FR-19 is rewritten as CAP-19 above. Each changed section names this proposal.

### 4.3 Architecture spine

A new spine for the iPhone app replaces the current one, which is kept as a record of the web design. The new spine is written with `bmad-architecture`, starting from this table.

| Current decision | Fate | Note |
| --- | --- | --- |
| Design paradigm (Spring modular monolith, React PWA) | Rewrite | SwiftUI app with folders like Finmo's: `App`, `Models`, `Domain`, `Features`, `Services`, `Shared`. Pure Swift domain logic, unit-tested. |
| AD-1 Module graph | Rewrite | Folder boundaries: `Domain` imports no SwiftUI; features don't import each other. |
| AD-2 Tenancy | Retire | One Family per phone. Every model still hangs off the Family root, ready for Epic 28. |
| AD-3 Keycloak | Retire | |
| AD-4 IDs | Keep, adapted | UUIDs from the app; UUIDv5 from slugs for curated content. |
| AD-5 Outbox | Retire | |
| AD-6 Revisions | Keep | Revision rows in SwiftData; concurrent edits are not possible in v1 but the rule stays for Epic 28. |
| AD-7 Session owned by the client | Keep, simplified | The session is saved as one unit when the Review is saved; it survives the app being killed. |
| AD-8 Time | Keep, simplified | The phone's calendar and the Family's week start. |
| AD-9 Ownership | Keep | Ownership by `Domain` type, not module. |
| AD-10 Source and origin | Keep | |
| AD-11 Restrictions and `Guardrail` | Keep | Rebuilt in Swift with the same cases. |
| AD-12 AI tasks | Rewrite | Apple Intelligence on the device, same named tasks and allow-listed inputs, schema-checked outputs, curated fallback. No budget. |
| AD-13 Cited AI text | Keep | |
| AD-14 Import | Rewrite | On-device reading and extraction; still a gated sequence with a draft review. |
| AD-15 Offline snapshot | Retire | |
| AD-16 Deletion, export | Rewrite | Backup and restore like Finmo; delete everything. |
| AD-17 Jobs | Retire | Local notifications scheduled on the phone. |
| AD-18 Copy and content | Keep | String Catalog for UI copy; curated content as bundled files with slugs and versions. |
| AD-19 No child content in logs | Keep | `Logger` with private values. |
| AD-20 API and migrations | Rewrite | SwiftData versioned schemas and migration plans. |
| AD-21 Encryption | Rewrite | iOS data protection; backup files are plain JSON the Caregiver controls (as in Finmo), with a note in the UI. |
| AD-22 Deployable | Rewrite | XcodeGen and `xcodebuild`, configured by build settings; `DEVELOPMENT_TEAM` from the environment. |
| AD-23 Client data layer | Rewrite | SwiftData `@Model` and `@Query`; no other store. |
| AD-24 Tests | Rewrite | Swift Testing / XCTest for the domain; a UI tour target; the guardrail evaluation set as a test plan. |
| AD-25 Vulnerability gate | Rewrite | Secrets scan on every commit and in CI; package policy from 4.1. |
| AD-26 Hardened images | Retire | |
| AD-27 Release notes | Keep | The tooling is adapted to Xcode test output. |
| AD-28 Frontend layers, browsers | Rewrite | SwiftUI layering rule and the supported iOS versions. |

### 4.4 UX

Adapt EXPERIENCE.md and DESIGN.md with `bmad-ux`: tab bar instead of bottom nav and left rail; native Dynamic Type instead of the CSS work-around; native share sheet and PDF; local notification permission; remove browser support, install offer and service worker sections. The flows, tone, tokens (flat "Playroom", no shadows, thin borders) and component intent stay.

### 4.5 Epics and tracking

- Rewrite `epics/index.md` with the table and build order of 2.3. Add epic files for 26 and 27 with stories after the spine is approved. Rewrite Epic 3.
- GitHub (after approval): create issues for Epics 26, 27 and 28; close #178 and #179–#183 (Epic 25), #44–#53 (Epic 3 stories) and the web-only `deferred` issues (#193, #189, #186, #184, #175, #146, #139, #138, #137, #136, #132, #130, #129, #127 and the older ones listed in `deferred-work.md`) as superseded by this proposal, each with a link to it.
- `sprint-status.yaml`: Epics 1, 2 and 25 marked `superseded`; Epics 26 and 27 added as `backlog`; Epic 10 `retired`.

### 4.6 Repository

- Push the tag `archive/web-stack` on `c1a39bf` (Epic 25 complete) before anything is removed. The Epic 25 branch is not merged.
- The first story of Epic 26 removes `backend/`, `frontend/`, `deploy/`, `content/` (moved to the iOS bundle), `eval/` (kept as the evaluation cases, moved under `ios/`), the web CI jobs and `security/exceptions.yaml`, and adds `ios/`.
- Update `AGENTS.md` (stack line), `docs/CONTRIBUTING.md` (security gate, images, scripts), the README and the release-note template in the same story.

## 5. Implementation handoff

**Scope: major.** A replan by the PM and the Architect before any code.

| Step | Who | What | Done when |
| --- | --- | --- | --- |
| 1 | Maintainer | Approve this proposal. | `status: approved` here. |
| 2 | Dev | Push the archive tag; update the GitHub issues and `sprint-status.yaml` (4.5). | Tag on GitHub; issues closed with links. |
| 3 | PM (`bmad-prd`, `bmad-spec`) | Apply 4.1 and 4.2. | SPEC and PRD updated and validated. |
| 4 | Architect (`bmad-architecture`) | Write the iPhone spine from 4.3. | New spine adopted. |
| 5 | UX (`bmad-ux`) | Apply 4.4. | DESIGN and EXPERIENCE updated. |
| 6 | PM / SM (`bmad-create-epics-and-stories`) | Epics 26 and 27 with stories; Epic 3 rewritten. | Epic files reviewed one at a time, as before. |
| 7 | Dev (`bmad-build`) | Story 26.1: the Finmo-style project in `ios/`, the web stack removed, CI on `xcodebuild test`. | The app launches on a simulator and on the maintainer's iPhone; CI green. |

**Success criteria for the whole change:** the SPEC, PRD, spine and UX agree with D-1 to D-6; no planning document still promises a browser, a server, sign-in or a multi-Family pilot in v1; the web stack is recoverable from the tag; and the first SwiftUI build runs on the maintainer's iPhone.

## 6. Later: when sharing is wanted

Sharing needs the paid Apple Developer Program, then one of two storage routes: Core Data with `NSPersistentCloudKitContainer` and a `CKShare` per Family (Apple's supported route), or SwiftData plus a custom sync with `CKSyncEngine`. The choice is made in Epic 28, with whatever Apple has shipped by then. The v1 model keeps a Family root and per-Caregiver attribution so that either route works.
