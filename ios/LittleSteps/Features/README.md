# Features

One folder per area. A feature never names a type declared in another feature's folder (spine AD-1; ArchitectureTests checks it); shared parts go in Shared. The tab shell (`App/AppShell.swift`) is what names them.

| Folder | What it is |
|---|---|
| `Today` | The Today tab: title, Status line, and the first-run line "Let's add your first goal." until a Goal exists (else an intro placeholder) |
| `Goals` | The Goals tab. A placeholder |
| `Activities` | The Activities tab. A placeholder |
| `Share` | The Share tab. A placeholder |
| `Family` | The Family tab, and `SettingsScreen` (the display name, the week start and the theme choice), pushed from it |
| `Consent` | The consent cards, the "Consent not given" state and their model (`ConsentFlowModel`), then the Family step (`FamilyStepView`, `FamilyStepModel`): your name, and "Continue" creates the Family with the held consent. `RootView` shows them before the tabs when there is no Family or the Family's consent version is old; Story 3.3 folds the routing into `LaunchRoute` and adds the tour |
| `Gallery` | The Debug-only component gallery, opened with `-screen gallery`. Every file is wholly inside `#if DEBUG` (a script rule checks it) and may use literal sample text |
| `DemoData` | The Debug-only demo Family (`-demo-data`), its "Demo data" label and the data screen (`-screen data`). Every file is wholly inside `#if DEBUG` (the same script rule), and unlike the gallery it uses catalog text. `RootView` applies the label once, so any sheet or full-screen cover must apply `demoLabel()` itself |

Later areas (FirstLaunch and others) get their own folder. Each screen opens with a `ScreenTitle` (from Shared), then `.lsStatusLine`.
