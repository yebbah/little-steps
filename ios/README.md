# LittleSteps (iPhone)

The LittleSteps app: SwiftUI and SwiftData on iOS 27, iPhone only. Everything is stored on the phone. There is no server, account or AI key. The architecture rules are in the [iPhone spine](../.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md); project policies are in [CONTRIBUTING](../docs/CONTRIBUTING.md).

## You need

- A Mac with Xcode 27 (it includes the iOS 27 SDK and simulators).
- XcodeGen: `brew install xcodegen`.
- To install on an iPhone: a free Apple account signed in under Xcode → Settings → Accounts. The paid Developer Program is not needed.

## Generate and test

```sh
cd ios
export DEVELOPMENT_TEAM=<your team id>   # Xcode → Settings → Accounts → your team; never commit it
xcodegen generate                         # again after adding or removing files
xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -resultBundlePath ../build/test-reports/LittleSteps.xcresult CODE_SIGNING_ALLOWED=NO
```

`DEVELOPMENT_TEAM` is only needed for a device build; the simulator tests run without it. Use any iPhone simulator from `xcrun simctl list devices available`. The result bundle is what `deploy/release-notes.sh` reads; delete it before a new run (`rm -rf ../build/test-reports/LittleSteps.xcresult`), because `xcodebuild` refuses to overwrite it.

The `LittleStepsTour` scheme is a scripted walk through the app (UI tests). It is slower and not part of the unit tests:

```sh
xcodebuild test -project LittleSteps.xcodeproj -scheme LittleStepsTour \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' CODE_SIGNING_ALLOWED=NO
```

## Install on your iPhone

1. Connect the iPhone, unlock it and tap **Trust** for this Mac. Turn on **Developer Mode** (Settings → Privacy & Security) if the phone asks.
2. Build and install:

   ```sh
   cd ios
   export DEVELOPMENT_TEAM=<your team id>
   xcodegen generate
   xcodebuild build -project LittleSteps.xcodeproj -scheme LittleSteps -configuration Release \
     -destination 'generic/platform=iOS' -derivedDataPath ../build/DerivedData -allowProvisioningUpdates
   xcrun devicectl list devices                     # find your device id
   xcrun devicectl device install app --device <device id> \
     ../build/DerivedData/Build/Products/Release-iphoneos/LittleSteps.app
   ```

3. The first time, the phone may refuse to open the app: Settings → General → VPN & Device Management → your Apple account → **Trust**.

With a free Apple account the app stops opening after 7 days. Run step 2 again to install over it. Data on the phone is kept across reinstalls; deleting the app deletes its data.

## Development aids (Debug builds only)

| Launch argument | Effect |
|---|---|
| `-inMemoryStore` | Keeps the data store in memory, so a run leaves nothing behind |
| `-screen gallery` | Opens the component gallery instead of the tabs: every component in every state, with switches for appearance and text size. Its Close returns to the tabs |

Launch arguments are read only inside `#if DEBUG`, and the gallery (`Features/Gallery/`) is compiled only into Debug builds; a Release build contains neither (`deploy/tests/ios-project.test.sh` checks both). A later story adds `-demo-data`. `-UIPreferredContentSizeCategoryName <category>` is a UIKit argument that works in every build; the tour uses it to run at AX5.

## Layout

| Folder | What goes there |
|---|---|
| `project.yml` | The XcodeGen spec. The generated `LittleSteps.xcodeproj` is git-ignored |
| `LittleSteps/App` | Entry point, root view, the tab shell (`AppShell`), launch options, `Prefs` (stored preferences such as the appearance) |
| `LittleSteps/Domain` | Pure logic, Foundation only (checked by `ArchitectureTests`) |
| `LittleSteps/Models` | SwiftData models and the versioned schema (`LittleStepsSchemaV1`) |
| `LittleSteps/Services` | The write path (`StoreContext`, Stores, revisions), logging, backup, on-device AI, reminders; see [Services/README.md](LittleSteps/Services/README.md) |
| `LittleSteps/Features/<Area>` | One folder per area; never names another area's types (checked by `ArchitectureTests`) |
| `LittleSteps/Shared` | Components and theme every feature uses; the theme is described in [Shared/README.md](LittleSteps/Shared/README.md) |
| `LittleSteps/Resources` | Assets, the String Catalog, curated content (`Content/`); how to add copy is in [Resources/README.md](LittleSteps/Resources/README.md) |
| `LittleStepsTests` | Swift Testing unit tests; `Guardrails/` holds the Guardrail cases (JSON, run by `GuardrailCaseTests`) |
| `LittleStepsTour` | The scripted UI walk |
| `Support/Info.plist` | Keys the generated Info.plist cannot hold (launch screen) |
