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

## First launch

On a fresh install the app shows the three consent cards, then "Your name", then Today with "Let's add your first goal.". Nothing is kept before "I agree", and the Family is created only when you continue from the name step. The name and the week start can be changed later in Settings. A Debug run with `-inMemoryStore` is a fresh install each time.

## Development aids (Debug builds only)

| Launch argument | Effect |
|---|---|
| `-inMemoryStore` | Keeps the data store in memory, so a run leaves nothing behind |
| `-screen gallery` | Opens the component gallery instead of the tabs: every component in every state, with switches for appearance and text size. Its Close returns to the tabs |
| `-demo-data` | Fills an in-memory store with an invented demo Family through the real Stores (a Child Profile, a two-member Care Team, three Goals, two Strategies and two Restrictions) and shows a "Demo data" label above every screen. The on-disk store is never opened, and the real `localCaregiverID` is neither read nor written (the Caregiver ID goes to a throwaway defaults suite). Nothing is kept after the run |
| `-screen data` | Opens the data screen instead of the tabs: the stored records, then the Guardrail result for every curated Activity (kept or dropped) in the Family scope and under each Goal, plus one sample prescribed item that is kept and flagged under the Joint attention Goal. Its Close returns to the tabs. Use it with `-demo-data`; without it the store is empty and the screen says so |

To try the demo Family in a Debug run on a simulator (the app is built by `xcodebuild`, then launched with the arguments):

```sh
xcodebuild build -project LittleSteps.xcodeproj -scheme LittleSteps -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath ../build/DerivedData CODE_SIGNING_ALLOWED=NO
xcrun simctl boot "iPhone 18 Pro"                  # if it is not running
xcrun simctl install booted ../build/DerivedData/Build/Products/Debug-iphonesimulator/LittleSteps.app
xcrun simctl launch booted app.littlesteps.LittleSteps -demo-data -screen data
```

To leave demo mode, launch without `-demo-data`; nothing is kept from a demo run. `-screen data` without `-demo-data` shows an empty store ("Nothing is stored.").

Or add `-demo-data` and `-screen data` under Product → Scheme → Edit Scheme → Run → Arguments in Xcode. `LittleStepsTour` launches this way to check the label, a dropped Activity and the flagged item.

Launch arguments are read only inside `#if DEBUG`. The gallery (`Features/Gallery/`) and the demo data code (`Features/DemoData/`: `DemoData`, the label and the data screen) are compiled only into Debug builds; a Release build contains none of them (`deploy/tests/ios-project.test.sh` checks the arguments and both folders, and the Release binary has no `DemoData` symbol). `-UIPreferredContentSizeCategoryName <category>` is a UIKit argument that works in every build; the tour uses it to run at AX5.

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
