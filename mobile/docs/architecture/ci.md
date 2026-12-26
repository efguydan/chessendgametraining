# CI

`.github/workflows/ci.yml` runs on every pull request, on every push to `develop` and `master`, and by hand.

| Job | Runner | Checks |
| --- | --- | --- |
| Shared core (JVM) | Linux | Shared tests on the JVM |
| Shared core (iOS) | macOS | The same tests on the simulator, and the release framework links |
| Stockfish engine | macOS | Engine tests, and a device build |
| iOS app | macOS | The app builds, and its tests pass on an iPhone simulator with the SDK's iOS version |
| All checks | Linux | Passes only if the others did |

The macOS jobs are skipped when nothing they read has changed, for example in a merge of upstream's web app. **All checks** always reports, so make it the only required check.

When tests fail, the log says which and why, and the run has the reports as an artifact.

Xcode is pinned to the newest version Kotlin is tested with. Check [Kotlin's compatibility guide](https://kotlinlang.org/docs/multiplatform/multiplatform-compatibility-guide.html) before raising it. Actions are pinned to commits.

## Running it locally

```bash
cd mobile
./gradlew :sharedLogic:jvmTest
./gradlew :sharedLogic:iosSimulatorArm64Test :sharedLogic:linkReleaseFrameworkIosArm64

cd engine
swift test
xcodebuild build -scheme StockfishKit -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO

cd ../iosApp
xcodebuild test -project iosApp.xcodeproj -scheme iosApp \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO
```

Xcode builds the shared framework by itself, through Gradle. Simulator builds are for arm64 only.

### When `xcodebuild test` hangs

It can wait forever on a Mac where developer mode is off, which `DevToolsSecurity -status` tells. `sudo DevToolsSecurity -enable` turns it on. Without changing the Mac, build the tests and run them in a booted simulator, from `mobile/iosApp`:

```bash
xcodebuild build-for-testing -project iosApp.xcodeproj -scheme iosApp -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/endgames ARCHS=arm64 CODE_SIGNING_ALLOWED=NO

app=/tmp/endgames/Build/Products/Debug-iphonesimulator/Endgames.app
sdk="$(xcode-select -p)/Platforms/iPhoneSimulator.platform/Developer"
xcrun simctl boot 'iPhone 17 Pro'
SIMCTL_CHILD_DYLD_FRAMEWORK_PATH="$sdk/Library/Frameworks:$app/Frameworks" \
SIMCTL_CHILD_DYLD_LIBRARY_PATH="$app:$sdk/usr/lib" \
  xcrun simctl spawn 'iPhone 17 Pro' "$sdk/Library/Xcode/Agents/xctest" "$app/PlugIns/iosAppTests.xctest"
```

The app itself does not start this way, so `Bundle.main` is not the app's. Tests use `Bundle(for: AppServices.self)`.
