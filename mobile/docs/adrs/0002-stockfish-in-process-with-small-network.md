# ADR 0002: Stockfish in-process with a small network

## Status

Accepted (2026-12-26)

## Context

The opponent, hints and solving need strong play when the tablebase does not cover a position or cannot be reached. That has to work offline and on every device the app supports. iOS does not let an app start other programs, so Stockfish cannot run as a separate process that we talk to over UCI, which is how it is normally used.

Stockfish evaluates positions with a neural network. Its standard network is about 75 MB, far more than the rest of the app.

## Decision

- Stockfish 19 is compiled into the app from source, in `mobile/engine`. The [engine's README](../../engine/README.md) lists the exact version and our changes.
- `bridge.cpp` replaces Stockfish's command line with a small C interface: create an engine, search, cancel. The interface has no Apple-only code, so an Android app can use the same source.
- `StockfishKit` wraps it for Swift. Searches queue up and run one at a time. Each has its own token, so it can be cancelled before it starts as well as while it runs.
- We use a 1.1 MB network. Support for it comes from a patch in Lichess's browser build of Stockfish.
- The engine is always compiled with full optimisation, even in debug builds, because an unoptimised one is too slow to play against.
- The engine does not know the shared Kotlin code. The app connects the two by implementing `PlatformEngine`.

## Consequences

- The app plays offline and needs no server.
- The small network is weaker than the standard one. This matters little in endgames, where search depth and the tablebase do most of the work. Where it did matter, a longer search and a few stored first moves make up for it. [How good the hints are](../../content/README.md#how-good-the-hints-are) has the numbers.
- A crash in Stockfish is a crash of the app. The interface reports a missing network or a bad position as an error, where Stockfish itself would end the process.
- Only arm64 is supported, so there are no builds for Intel simulators.
- Updating Stockfish means applying the patch and our changes again.
- Stockfish is GPL-3.0, and so is the app. The [plan](../plans/ios-app.md) covers what that means for the App Store.

## Alternatives considered

- **The standard network.** Stronger, but it would make the app many times larger for little gain in endgames.
- **Stockfish compiled for the browser, in a hidden web view.** Close to what the web app does, but slower and harder to cancel reliably.
- **A server that runs the engine.** It would need hosting and money, and the app would stop working offline.
- **Only the tablebase.** Perfect play, but only up to seven pieces and only online.
