# CI

`.github/workflows/ci.yml` runs on every pull request, on every push to `develop` and `master`, and by hand.

| Job | Runner | Checks |
| --- | --- | --- |
| Shared core (JVM) | Linux | Shared tests on the JVM |
| Shared core (iOS) | macOS | The same tests on the simulator, and the release framework links |
| Stockfish engine | macOS | Engine tests, and a device build |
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
```
