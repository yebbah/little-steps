# Architecture diagrams

Three views of the LittleSteps iPhone app: where it runs, how the code is layered, and how a change is saved. The rules behind them are in the [iPhone architecture spine](../.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md) (AD-1 to AD-21). This page only draws them. If a diagram and the spine disagree, the spine wins: fix the diagram.

The retired web version (Spring Boot, React PWA, Docker) is drawn in the [web spine](../.specs/planning-artifacts/architecture/architecture-little-steps-2026-11-05/ARCHITECTURE-SPINE.md); its code is under the tag `archive/web-stack`.

Status legend: solid boxes exist today; dashed boxes are planned and arrive with later stories.

## 1. Where it runs

Everything runs on the phone. Nothing is sent to a server; the only data that leaves the app is a file the Caregiver chooses to write or share.

```mermaid
graph LR
  subgraph phone["iPhone (iOS 27)"]
    app["LittleSteps app"]
    store[("SwiftData store<br/>iOS data protection")]
    fm["Apple Intelligence<br/>on-device model"]
    un["Local notifications"]
    app --> store
    app -.-> fm
    app -.-> un
  end
  drive[("iCloud Drive folder:<br/>backup file")]
  share["Share sheet:<br/>Summary PDF"]
  app -. "file, at most daily, Caregiver's choice" .-> drive
  app -. "Caregiver confirms" .-> share
  subgraph mac["Mac (development)"]
    xcode["Xcode 27 + XcodeGen"]
  end
  xcode -- "Release build, free Apple account, reinstall every 7 days" --> app
  ci["GitHub Actions, xcode-27 image:<br/>xcodegen + xcodebuild test"]
```

| Concern | Development | v1 use |
|---|---|---|
| Build | `xcodegen generate`, then Xcode or `xcodebuild` ([ios/README.md](../ios/README.md)) | Release build from the Mac |
| Install | Simulator | The maintainer's iPhone with a free Apple account; reinstall every 7 days, data kept |
| Data | In memory with `-inMemoryStore` (and `-demo-data` from Epic 27) | On the phone; optional backup file in iCloud Drive (Epic 17) |
| AI | Curated fallback on the simulator | On-device model where available (Epic 13); never a cloud model |
| Signing | None in CI (`CODE_SIGNING_ALLOWED=NO`) | Automatic, team from the `DEVELOPMENT_TEAM` environment variable |

## 2. Layers

One SwiftUI app with a functional core (AD-1). An arrow means "may reference". `Domain` imports only Foundation, and one feature folder never names another's types; `ArchitectureTests` checks both on every test run.

```mermaid
graph TD
  App --> Features
  App --> Services
  App --> Models
  Features --> Services
  Features --> Domain
  Features --> Models
  Features --> Shared
  Services --> Domain
  Services --> Models
  Models --> Domain
  Shared --> Domain
```

| Layer | Folder (`ios/LittleSteps/`) | Today | Planned |
|---|---|---|---|
| App | `App/` | `LittleStepsApp` with the one `ModelContainer`, `RootView`, `LaunchOptions` (Debug-only arguments), `Prefs` (appearance) | tab shell (26.6), `DemoData` (27.6), first-launch routing (Epic 3) |
| Domain | `Domain/` | empty | `FamilyCalendar`, `Guardrail`, measures, Plan and Summary drafting |
| Models | `Models/` | `LittleStepsSchemaV1` (no models yet) and `LittleStepsMigrationPlan` | the Family and the domain models (Epic 27) |
| Services | `Services/` | `Log` categories, `CaregiverText`, `AIText` | one `Store` per aggregate, `OnDeviceAI`, `ReminderScheduler`, `BackupService`, `CloudBackup`, `ContentLibrary` |
| Features | `Features/<Area>/` | empty | Today, Goals, Activities, Share, Family, Settings, FirstLaunch, ... |
| Shared | `Shared/` | `Theme` (see [Shared/README.md](../ios/LittleSteps/Shared/README.md)) | controls and surfaces (26.4, 26.5) |

## 3. How a change is saved

Views read with `@Query` and never set properties on a saved record. They hand a draft value to the aggregate's `Store`, which validates, applies, writes the revision and audit event, and saves once (AD-4, AD-5). Anything the app suggests passes the `Guardrail` first, and fails closed (AD-10). This arrives with Epic 27.

```mermaid
graph LR
  view["Feature view"] -- "@Query (read)" --> store[("SwiftData")]
  view -- "draft value" --> s["Aggregate Store<br/>(GoalStore, PracticeStore, ...)"]
  s -- "validate, apply, revision, audit event, save() once" --> store
  s -.-> other["Another Store's method<br/>(no save of its own)"]
  ai["OnDeviceAI / curated content"] -.-> g["Guardrail<br/>(Restrictions, avoid sensitivities)"]
  g -.-> view
```

## Keeping these current

Update this page in any story that adds a layer, a store, a service, a platform capability or an environment, and record it in the changelog's Operations impact table ([CONTRIBUTING](CONTRIBUTING.md#finishing-a-story)).
