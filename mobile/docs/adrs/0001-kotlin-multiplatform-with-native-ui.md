# ADR 0001: Kotlin Multiplatform with native UI

## Status

Accepted (2026-12-26)

## Context

Upstream is a web app, so there is no native code to build on. We want an iPhone and iPad app that feels native, and we want to keep an Android app possible without writing the chess rules, game flow and progress twice. The [iOS app plan](../plans/ios-app.md) has the product side.

## Decision

- Business logic lives once, in Kotlin, in `mobile/sharedLogic`: rules, positions, game flow, the tablebase client, settings and progress.
- Each platform draws its own UI: SwiftUI now, Jetpack Compose if an Android app is started.
- Swift uses the shared code as one static framework, `EndgameCore`. [SKIE](https://skie.touchlab.co) turns flows into async sequences, and sealed classes and enums into types Swift can switch over exhaustively.
- Screens talk to shared stores: one `StateFlow` of state, one flow of events, and one `onAction` function.
- Work that Swift has to do for Kotlin, such as running Stockfish, crosses the boundary as a small callback interface rather than a suspend function. That way cancelling a coroutine reaches the Swift object doing the work.
- Metro wires the shared code together. Apps only see the `AppGraph` interface and the function that creates it.

The module targets iOS and the JVM. The JVM target runs the tests in seconds and keeps iOS assumptions out of the common code. There is no Android target yet.

## Consequences

- Rules, scoring and syncing are tested once, on both the JVM and the iOS simulator.
- An iOS build needs a JDK and Gradle, and links the framework before compiling Swift.
- Kotlin can only be upgraded once SKIE supports the new version.
- Kotlin types look slightly foreign in Swift: `Int32`, `KotlinInt?`, and `.shared` for actions without arguments.
- Everything public ends up in the framework's header, so code is `internal` unless an app needs it.

## Alternatives considered

- **Swift only.** The simplest route to iOS, and the first version of the logic was written this way. An Android app would then need all of it again.
- **Compose Multiplatform for the UI too.** One UI to write, but it would not feel at home on iOS, where the design relies on system materials and controls.
- **Wrapping the web app**, as upstream does on Android. The least work, but not the native app we want.
- **Kotlin without SKIE.** One tool fewer, but flows would need hand-written wrappers and Swift could not check that a `switch` covers every case.
