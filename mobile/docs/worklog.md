# Worklog

One short entry per merged pull request, newest first.

## iOS app (December 2026)

- **Landed:** the SwiftUI app (`mobile/iosApp`) with Home, categories, practice, settings, tips and credits, on iPhone and iPad from iOS 17. Four themes, Liquid Glass on iOS 26, and a CI job that builds and tests it.
- **Decisions in flight:** the origin of the endgame positions, and upstream's permission for the App Store. See the open questions in [the plan](plans/ios-app.md).
- **Deviations:** Hint, Solve and the step arrows are disabled while the opponent thinks. Premoves will let some of them interrupt.
- **Follow-ups:** premoves, the App Store ID for "Rate the app", and the checks on a real iPhone that the plan lists.
- **Review (Opus, xhigh):** four must-fix findings, all fixed: a touch that slid off a square still played a move, the tablebase request sent the player's languages, the Apache Harmony notice was missing, and so were these documents. Eleven smaller findings were fixed too, among them a tip that Apple could not confirm, "Save Image", the screen that never locked, and several windows on iPad. Along the way, the warning before a reset with sync off was corrected: the results in iCloud come back.
- **Verified:** app tests on iOS 26.5 and 18.6, core tests on the JVM and the iOS simulator, and an unsigned release build. A short game with real touches in the simulator. The headers that iOS sends, with a local server. On a real iPhone: dragging, swiping back, and that Settings sees iCloud. Not verified: sync between two devices, tips through the App Store, and VoiceOver on a device.

## Shared core, engine and CI (December 2026)

- **Landed:** the shared Kotlin core (`mobile/sharedLogic`), Stockfish 19 as an in-app engine (`mobile/engine`), agent guidance, the iOS app plan, ADRs 0001 to 0003, architecture docs, and CI.
- **Decisions in flight:** the source and licence of the 3,571 endgame positions, and upstream's permission for the App Store. See the open questions in [the plan](plans/ios-app.md).
- **Deviations:** our own chess rules instead of the ChessKit package, whose en passant handling does not reset its state.
- **Follow-ups:** the iOS app itself, and the CI job that builds and tests it.
- **Review (Opus, xhigh):** three must-fix findings, all fixed: a failed read at launch could wipe progress and settings, Stop did not end an automatic solve, and emptying the README had removed credits, now in `CREDITS.md`. Sync after a reset was also reworked (ADR 0003), and eight smaller findings were fixed. The chess rules matched python-chess on 85,779 positions.
- **Verified:** core tests on the JVM and the iOS simulator, including published move counts and every bundled position. Engine tests on macOS and the iOS 18.6 simulator. Not verified: real iCloud sync, and anything on a physical iPhone.
