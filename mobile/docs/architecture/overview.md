# Architecture overview

Chess Endgames Training is a Kotlin Multiplatform app with a native UI on each platform. The [iOS app plan](../plans/ios-app.md) and the [lessons plan](../plans/lessons.md) have the product decisions and what comes next. This page describes how the parts fit together.

## Modules

| Folder | What it holds | Language |
| --- | --- | --- |
| `mobile/sharedLogic` | Chess rules, positions, lessons, game flow, tablebase client, settings, progress | Kotlin |
| `mobile/engine` | Stockfish behind a C interface, and `StockfishKit`, its Swift wrapper | C++, C, Swift |
| `mobile/iosApp` | [The iOS app](ios.md): screens, sound, haptics, and the adapter that connects the other two | Swift |
| `mobile/content` | The lessons, with a check of them against the tablebase and Stockfish, and the composers and corrections of the positions. See [the README](../../content/README.md) | JSON, Python |
| `mobile/website` | [The public website](website.md): its pages and its settings for Cloudflare | HTML, CSS |
| `code/src/static` | Upstream's position files, read in place and never copied | JSON |

`sharedLogic` and `engine` do not know each other. The app connects them. The website shares no code with the rest, and a test compares its privacy page with the policy in the app.

## Flow

```txt
SwiftUI view
   │  actions                      ▲  state, events
   ▼                               │
Swift view model  ─────────────────┘
   │
   ▼
AppGraph (EndgameCore.framework)
   ├─ PracticeStoreFactory ─► PracticeStore        one per visit to a position
   │                             ├─ MoveTree, Board      rules and explored lines
   │                             ├─ MoveAdvisor ─┬─► LichessTablebase ─► Lichess
   │                             │               └─► PlatformEngine   ─► app ─► StockfishKit
   │                             └─ ResultRecorder ─► progress
   ├─ PositionCatalog                              from the two position files, the composers file and the corrections file
   ├─ LessonCatalog                                from the lessons file
   ├─ ApproachCatalog                              from the approaches file, and names what is in the other two
   ├─ ProgressRepository ─► file on the device, iCloud
   └─ SettingsRepository ─► file on the device
```

- The app creates the graph once with `createIosAppGraph(...)`. It passes in the engine, the contents of the two position files, the composers file, the corrections file, the lessons file and the approaches file, and the name it uses towards Lichess. This reads the player's files and starts syncing.
- Views talk to Swift view models, and view models talk to stores and repositories. Views never do.
- Business rules stay in Kotlin. Swift decides how things look, sound and move.

## Building

Xcode runs `./gradlew :sharedLogic:embedAndSignAppleFrameworkForXcode` from `mobile/` before it compiles the app's Swift. The framework is static, so nothing is embedded in the app bundle.

```bash
cd mobile
./gradlew :sharedLogic:jvmTest                  # fast
./gradlew :sharedLogic:iosSimulatorArm64Test    # the same tests, and the iOS-only ones
```

## More

- [iOS app](ios.md), [animations](animations.md), [shared logic](shared-logic.md), [persistence](persistence.md), [website](website.md), [release](release.md), [CI](ci.md), [project assumptions](project-assumptions.md)
- Decisions: [Kotlin with native UI](../adrs/0001-kotlin-multiplatform-with-native-ui.md), [Stockfish in-process](../adrs/0002-stockfish-in-process-with-small-network.md), [progress sync](../adrs/0003-progress-sync-by-merging-through-icloud.md), [website hosting](../adrs/0004-website-on-cloudflare-workers.md), [releases](../adrs/0005-releases-with-fastlane-from-the-owners-mac.md)
