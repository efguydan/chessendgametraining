# CI

`.github/workflows/ci.yml` runs on every pull request, on every push to `develop` and `master`, and by hand.

| Job | Runner | Checks |
| --- | --- | --- |
| Website | Linux | [The website's test](website.md#test), which also compares its privacy page with the app's policy |
| Release tools | Linux | The checks before a release, the texts for the App Store, the list of its screenshots, and the lanes `store_status` and `submit` with a stand-in for Apple. See [Release](release.md#tests) |
| Shared core (JVM) | Linux | Shared tests on the JVM. [The moves and many statements in the lessons](../../content/README.md#checking-the-lessons), and [the corrections of the positions](../../content/README.md#corrections), against the stored answers of the tablebase and of Stockfish |
| macOS checks | macOS | See below |
| All checks | Linux | Passes only if the others did |

**macOS checks** runs these in order. One failure does not stop the others:

1. **Engine:** its tests, and a device build.
2. **Core:** the shared tests on the simulator, and the release framework links.
3. **App:** it builds, and its tests pass on an iPhone simulator with the newest iOS that GitHub's image has.

A job is skipped when nothing it reads has changed. A change to the website alone starts only the website job, and one to `mobile/iosApp/fastlane` only the release tools, which also run when something changes that the [screenshots](release.md#the-screenshots) are made from. A change to upstream's web app or to these documents starts none. The core and macOS jobs share one list of what they read. The lists are in the job "Find what changed". **All checks** always reports, so make it the only required check.

When tests fail, the log says which and why. The run has the reports as an artifact, named after the check that failed: `core-jvm-reports`, `engine-reports`, `core-ios-reports` or `app-reports`.

Actions are pinned to commits.

## Xcode

[Releases](release.md) are built with Xcode 27, but CI still uses 26.6, on the image `macos-26`. The code therefore has to build with both. Before an upload, `fastlane dry_run` builds it with the iOS 27 SDK.

GitHub's image for Xcode 27, `xcode-27`, is not ready for us. In its version 20261216.0451, about 4 of 10 test jobs with a simulator [hang or lose their machine](https://github.com/actions/runner-images/issues/15374). A fix is merged, but not in an image yet. Its Xcode 27.3 is the release candidate, which [may be removed](https://github.com/actions/runner-images/pull/15551).

**When to move:** once there is a newer image than 20261216.0451 and it still has Xcode 27.3. Its [list of software](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md) tells. Then set `runs-on: xcode-27`, and `DEVELOPER_DIR` to the path in that list. The step that picks a simulator works on both images. After that, nothing has to build with Xcode 26 any more, and the `#else` in `FloatingSurface.swift` can go.

[Kotlin's compatibility guide](https://kotlinlang.org/docs/multiplatform/multiplatform-compatibility-guide.html) says up to which Xcode a version of Kotlin is tested. For 2.5.0 that is 27.0. Look there before raising either of them. SKIE and Metro are plugins of the compiler, so a new Kotlin also needs versions of them that support it.

When Gradle links the shared tests for the simulator, it can print hundreds of warnings that a file in `klib/cache` could not be opened. They are only about debug information for Kotlin's own libraries. The tests still run.

## When GitHub has no Mac

GitHub has been short of arm64 Macs since November 2026: [actions/runner-images#15291](https://github.com/actions/runner-images/issues/15291). A job that waits 15 minutes for one is cancelled, and the run fails though nothing in it broke. Two things help:

- The macOS checks share one job, so a run needs one Mac instead of three.
- `.github/workflows/rerun-without-machine.yml` starts such a run again, only the jobs that did not pass, up to attempt 8. That covers about two hours. It leaves a run alone when any job failed by itself, when the branch has a newer commit, or when the pull request is closed. The log of its own run says why. After a cancelled CI run it is skipped, and there is no log.

After attempt 8, rerun the failed jobs by hand.

GitHub runs that second workflow from the default branch only, so it works, and changes to it take effect, once merged into `develop`.

**When the shortage is over:** delete `rerun-without-machine.yml`, this section, and the mentions of both in `ci.yml`. Splitting the macOS job into three again is optional. It gives faster results, because they run at the same time. `git log -- .github/workflows/ci.yml` has the old version.

## Running it locally

```bash
python3 mobile/website/test_site.py
(cd mobile/iosApp && ruby fastlane/tests/checks_test.rb && ruby fastlane/tests/submit_test.rb)   # the second one needs the gems
python3 mobile/content/check/check.py --offline         # needs python-chess from mobile/content/requirements.txt
python3 mobile/content/corrections/check.py --offline   # plays through the engine's lines too if python-chess is there

export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer   # if xcode-select points to an older Xcode

cd mobile
./gradlew :sharedLogic:jvmTest
./gradlew :sharedLogic:iosSimulatorArm64Test :sharedLogic:linkReleaseFrameworkIosArm64

cd engine
swift test
xcodebuild build -scheme StockfishKit -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO

cd ../iosApp
xcodebuild test -project iosApp.xcodeproj -scheme iosApp \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' CODE_SIGNING_ALLOWED=NO
```

Xcode builds the shared framework by itself, through Gradle. Simulator builds are for arm64 only.

### When `xcodebuild test` hangs

It can wait forever on a Mac where developer mode is off, which `DevToolsSecurity -status` tells. `sudo DevToolsSecurity -enable` turns it on. Without changing the Mac, build the tests and run them in a booted simulator, from `mobile/iosApp`:

```bash
xcodebuild build-for-testing -project iosApp.xcodeproj -scheme iosApp -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/endgames ARCHS=arm64 CODE_SIGNING_ALLOWED=NO

app=/tmp/endgames/Build/Products/Debug-iphonesimulator/Endgames.app
sdk="$(xcode-select -p)/Platforms/iPhoneSimulator.platform/Developer"
xcrun simctl boot 'iPhone 18 Pro'
SIMCTL_CHILD_DYLD_FRAMEWORK_PATH="$sdk/Library/Frameworks:$app/Frameworks" \
SIMCTL_CHILD_DYLD_LIBRARY_PATH="$app:$sdk/usr/lib" \
  xcrun simctl spawn 'iPhone 18 Pro' "$sdk/Library/Xcode/Agents/xctest" "$app/PlugIns/iosAppTests.xctest"
```

The app itself does not start this way, so `Bundle.main` is not the app's. Tests use `Bundle(for: AppServices.self)`. Without a running app, windows also behave a little differently: SwiftUI tells a window without a scene of a change at once, and on GitHub a moment later. A test that looks too early then passes here and fails there.
