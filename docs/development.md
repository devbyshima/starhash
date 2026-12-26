# Development

Everything you need to build, test and change StarHash.

## Requirements

- macOS with [Xcode 27](https://developer.apple.com/xcode/) (the iOS 27 SDK)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- Python 3, only for the scripts that draw doodles and sign the shortcut

StarHash is an iPhone app (portrait only, iOS 18 and later), written in Swift 6 with strict concurrency, with no third-party packages.

## Set up

The Xcode project is generated from `project.yml` and is not committed.

1. Set your own `DEVELOPMENT_TEAM` and the StarHash target's `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` (and the widgets' `com.devbyshima.starhash.widgets` to match). Automatic signing with a free personal team is enough while `STARHASH_APP_GROUPS` is `NO`, as it is by default.

### Widgets and the App Group

The Buy widget (`StarHashWidgets/`) reads Buy's codes from the app through an App Group, which only a paid Apple Developer Program team can sign. With `STARHASH_APP_GROUPS: NO` in `project.yml` the build carries no entitlements and the widget shows StarHash's default codes. On a paid team, set it to `YES` (and `STARHASH_APP_GROUP` to a group your team owns): both targets are then signed with the group and the widget shows your own codes.

Push notifications for requests from anywhere need a paid team too: `STARHASH_PUSH: NO` (the default) leaves `aps-environment` out and the app never registers. With `YES`, the app is signed for push and sends its token to the server, which pushes only once it has an APNs key (`APNS_KEY`, `APNS_KEY_ID`, `APNS_TEAM_ID`, see `server/wrangler.toml`).
2. Generate the project and open it:
   ```bash
   xcodegen generate
   open StarHash.xcodeproj
   ```

Run `xcodegen generate` again after adding or renaming files. The build script does it for you.

> [!NOTE]
> The scripts also name the bundle id: `scripts/screenshot.sh` launches it, and `scripts/make_shortcut.py` signs the shortcut for it. Change them too if yours differs.

## Scripts

```bash
./scripts/build.sh                      # generate the project and build for the simulator
DERIVED=.build/mine ./scripts/build.sh  # use a build folder of your own
./scripts/test.sh                       # run StarHashKit's tests on the Mac
./scripts/bump_version.sh 1.2.0         # set the version (build 1), or `build` for the next upload
./scripts/check_release.sh              # the channel this branch or tag builds, and the release checks
swift -suppress-warnings scripts/make_whats_new_video.swift rec.mov WhatsNewName   # a What's New video
```

`build.sh` prints only errors, warnings from StarHash's own sources and the result. Set `DEST` to build for another destination, for example `DEST="generic/platform=iOS"` for a device, and `CONFIG=Release` for the release build. Anything after it goes to `xcodebuild`.

Builds and screenshots each take a lock in `.build/`, so runs started side by side wait their turn.

## Tests

The logic lives in `Packages/StarHashKit` (Foundation only) and is covered by Swift Testing: the SMS parser, the store and its message matching, Activity's totals and search, Nearby, recipients, the keypad, Buy's codes, the fee tables and the feature flags' rollouts. `./scripts/test.sh` runs them on the Mac, with no simulator. CI runs them on every pull request.

## Screenshots

```bash
./scripts/screenshot.sh pay -inMemory -skipOnboarding -tab pay -payAmount 5000
APPEARANCE=light ./scripts/screenshot.sh pay-light -inMemory -skipOnboarding -tab pay
NOBUILD=1 WAIT=10 ./scripts/screenshot.sh activity -inMemory -skipOnboarding -tab activity
```

The script builds, creates a simulator named "StarHash" (iPhone 17 Pro) if it is missing, sets the appearance (dark unless `APPEARANCE` says otherwise), launches with your arguments and saves `screenshots/<appearance>/<name>.png`. `NOBUILD=1` reuses the last build; raise `WAIT` if the launch screen shows up instead of your page.

## Debug launch arguments

Debug builds read these, in Xcode's scheme or after the screenshot script's name:

| Argument | Effect |
| --- | --- |
| `-inMemory` | A fresh store with sample payments (made-up numbers and amounts) |
| `-emptyStore` | With `-inMemory`: no payments, for the empty states |
| `-skipOnboarding`, `-resetOnboarding` | Start on the tabs, or on onboarding |
| `-onboardingPage 0...8` | With `-resetOnboarding`: the onboarding screen to open on (2 is the number step, 8 auto-verify's setup) |
| `-onboardingStory menus\|reason\|pay\|more\|0...4` | With `-onboardingPage 0`: the first screen past its splash, at the menus, at the reason, at Pay, at everything else, or at one piece of it (payments, the Report, the scanner, codes, requests) |
| `-tab pay\|buy\|activity\|settings` | The page to start on |
| `-wallet mtn\|airtel\|none` | The main wallet |
| `-appAppearance system\|dark\|light` | The Appearance setting |
| `-payAmount <n>` | An amount on the keypad |
| `-payPicker`, `-payQuery <text>` | Open the recipient screen, optionally with a search |
| `-payScan`, `-scanCode <text>` | Open the QR scanner, and read this code as if the camera saw it (no camera needed) |
| `-profile` | A sample name and number in Profile, for the QR code's screens |
| `-qrTree`, `-qrTap <seconds>` | With `-profile`: the QR code already stood up as the tree, or tapped after that long |
| `-nearbyHere` | Turn Nearby on and place the phone where two sample payments were made |
| `-activityPeriod today\|week\|month\|year\|all` | Activity's period |
| `-activitySearch <text>` | Activity's search |
| `-openFirstTransaction`, `-openPendingTransaction` | Open a payment's details |
| `-buyPinned [n]`, `-buyEmpty`, `-buyNew` | Buy with pinned codes or with none (both with `-inMemory`), or with the new-code sheet open |
| `-settingsPage <page>` | Open a Settings page: `profile`, `whatsNew`, `terms`, `privacy`, `about`, `guide` and more |
| `-AppleLanguages "(rw)"` | Run in Kinyarwanda |
| `-locked`, `-splash`, `-note`, `-reviewNote` | The lock screen, the launch splash, the developer's note or the rating note |
| `-featureFlag.<key> YES\|NO` | Switch a feature flag on or off for the run (the dev build) |
| `-whatsNew`, `-whatsNewPage <n>` | The What's New sheet over the app (the newest release's, or a sample), on page n. `starhash://whatsnew?page=<n>` opens it in a Debug build that is already running |

Each screen reads its own arguments where it uses them, so to find one not listed here (such as `-buyArrange`, `-payChooser` or `-confirmDelete`), search the sources for its name. The shared ones are in `StarHash/App/DebugLaunch.swift` and the keypad's in `StarHash/Features/Pay/PayDebug.swift`.

## Run on an iPhone

Dialling needs a real iPhone: on the simulator Pay shows the code in an alert. From Xcode, pick your iPhone and run. From the command line:

```bash
DEST="generic/platform=iOS" DERIVED="$PWD/.build/device" ./scripts/build.sh
xcrun devicectl list devices
xcrun devicectl device install app --device <device-id> .build/device/Build/Products/Debug-iphoneos/StarHash.app
```

To test Auto-verify on your own build, see [Auto-verify with your own build](auto-verify.md#with-your-own-build).

## Project layout

```text
project.yml               XcodeGen spec: targets, settings, Info.plist keys
Packages/StarHashKit/     models, store, USSD codes, SMS parser, totals, fees (Foundation only)
StarHash/App/             app entry, tab bar, routing, lock, debug launch, sample data
StarHash/Design/          palette, fonts, Liquid Glass helpers, sheets, shared components, shaders
StarHash/Features/        Pay (with the QR scanner), Buy, Activity, Profile, Safety, Settings and Onboarding
StarHash/Intents/         App Intents for Shortcuts and Siri
StarHash/Resources/       asset catalog, app icon, Space Grotesk, Localizable.xcstrings (English and Kinyarwanda)
StarHashWidgets/          the Buy and Scan to Pay widgets (their views in Views/, shared with the app's -widgetGallery) and the Scan to Pay control
scripts/                  build, test, screenshot, doodles and shortcut scripts
docs/                     this documentation
```

Anything that can be tested without the UI belongs in StarHashKit.

## Releases

Branches, channels, versions, tags and every release step are in [RELEASING.md](../RELEASING.md), and the branch rules for pull requests in [CONTRIBUTING.md](../CONTRIBUTING.md). In short:

- **Builds**: two, both from the **StarHash** scheme: the dev build (Debug, the dev channel) from `main` or any branch, and the release build (Release, the production channel) from `release/X.Y`, which goes to TestFlight and then the App Store. The configuration sets `STARHASH_CHANNEL`, which Info.plist passes to the app.
- **Version**: `MARKETING_VERSION` in `project.yml`, set with `./scripts/bump_version.sh`.
- **Build number**: `CURRENT_PROJECT_VERSION` counts App Store uploads of one version: 1 for its first, and one more before archiving each one after it (`./scripts/bump_version.sh build`). App Store Connect refuses a number it already has for the same version. Settings shows it after the version, as in `1.0.0 (1)`, with "Dev" after it in the dev build.
- **What's New**: add a release at the top of `ReleaseHistory.releases` in StarHashKit before the release candidate. **Changelog**: [CHANGELOG.md](../CHANGELOG.md).
- **Feature flags**: unfinished work merges on `main` behind a flag in `StarHash/App/FeatureFlags.swift`. See [Feature flags](../RELEASING.md#feature-flags).
- **App Store id**: once the App Store record exists, set `DeveloperNoteLinks.appStoreID` so Rate on the App Store opens the review page.

## Doodles

The empty-state drawings are generated, a light and a dark SVG each, into the asset catalog:

```bash
python3 scripts/make_doodles.py
```
