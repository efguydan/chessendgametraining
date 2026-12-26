# Worklog

One short entry per merged pull request, newest first.

## Shared core, engine and CI (December 2026)

- **Landed:** the shared Kotlin core (`mobile/sharedLogic`), Stockfish 19 as an in-app engine (`mobile/engine`), agent guidance, the iOS app plan, ADRs 0001 to 0003, architecture docs, and CI.
- **Decisions in flight:** the source and licence of the 3,571 endgame positions, and upstream's permission for the App Store. See the open questions in [the plan](plans/ios-app.md).
- **Deviations:** our own chess rules instead of the ChessKit package, whose en passant handling does not reset its state.
- **Follow-ups:** the iOS app itself, and the CI job that builds and tests it.
- **Review (Opus, xhigh):** three must-fix findings, all fixed: a failed read at launch could wipe progress and settings, Stop did not end an automatic solve, and emptying the README had removed credits, now in `CREDITS.md`. Sync after a reset was also reworked (ADR 0003), and eight smaller findings were fixed. The chess rules matched python-chess on 85,779 positions.
- **Verified:** core tests on the JVM and the iOS simulator, including published move counts and every bundled position. Engine tests on macOS and the iOS 18.6 simulator. Not verified: real iCloud sync, and anything on a physical iPhone.
