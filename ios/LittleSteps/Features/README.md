# Features

One folder per area. A feature never names a type declared in another feature's folder (spine AD-1; ArchitectureTests checks it); shared parts go in Shared. The tab shell (`App/AppShell.swift`) is what names them.

| Folder | What it is |
|---|---|
| `Today` | The Today tab. A placeholder: title, Status line and intro |
| `Goals` | The Goals tab. A placeholder |
| `Activities` | The Activities tab. A placeholder |
| `Share` | The Share tab. A placeholder |
| `Family` | The Family tab, and `SettingsScreen` (the theme choice), pushed from it |
| `Gallery` | The Debug-only component gallery, opened with `-screen gallery`. Every file is wholly inside `#if DEBUG` (a script rule checks it) and may use literal sample text |

Later areas (FirstLaunch and others) get their own folder. Each screen opens with a `ScreenTitle` (from Shared), then `.lsStatusLine`.
