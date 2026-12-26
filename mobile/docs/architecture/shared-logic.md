# Shared logic

`mobile/sharedLogic`, package `me.efedaniel.chessendgames`, reaches Swift as the framework `EndgameCore`. Everything is `internal` unless an app needs it.

```txt
domain/model/         Board, Game, MoveTree, PositionCatalog, PlayerProgress, Challenge, settings
domain/usecase/       MoveAdvisor, and the ChessEngine it asks
data/repository/      progress, settings and tablebase
data/local/           PlatformEngine, position file parser, storage and cloud interfaces
persistence/          DataStore files; iCloud in iosMain
presentation/state/   PracticeUiState, PracticeUiAction, PracticeUiEvent
presentation/store/   PracticeStore and its factory
di/                   AppGraph, bindings, dispatchers; createIosAppGraph in iosMain
```

## Rules

`Board` is one position. It is immutable, checks every move for legality, and reads and writes FEN. `Game` adds the history, which repetition and PGN need. `MoveTree` holds every line the player has tried, with a cursor on the shown move. The move generator is checked against published move counts, and a test loads every bundled position.

## Choosing a move

`MoveAdvisor` asks the tablebase when it is switched on and seven or fewer pieces remain, and the engine otherwise.

- If the tablebase knows the distance to mate for every winning move, its first move is best.
- If one move keeps the result, that is the move.
- If several do, the engine picks among them. Should it pick a move that spoils the result, the shortest known win is played instead, or the tablebase's first draw.
- A win that the fifty-move rule prevents counts as a draw, for the position and for every move.
- If the tablebase cannot be reached, the engine answers and the advice says so.

`LichessTablebase` sends one request at a time for the whole app, and nothing in it describes the player. After a "too many requests" answer it stays silent for a minute, during which the engine answers and nothing counts as a failure.

`PlatformEngine` is the engine as the app implements it: plain values in, a callback out, and a handle to cancel with.

## Practice

`PracticeStore` plays one challenge. An app makes one per visit, and calls `dispose()` when leaving.

- **Main thread only.** An action has taken effect in `state` when `onAction` returns, so a dropped piece never jumps back. Searches wait in the background.
- **State before events.** When an event arrives, the state already shows its result. Events wait until they are collected, and each goes to one collector.
- **Activity.** The store is idle, replying, finding a hint or solving. Moving and stepping through the line need it to be idle.
- **Pace.** A reply takes at least 450 ms to appear, so it can be followed by eye. Hints appear at once.
- **Waiting for a reply.** After stepping back or a failed search it can be the opponent's turn with nothing coming. `canRequestReply` says so. The player can ask with `RequestReply`, or move for the opponent.
- **Assisted.** A hint, solving, or moving for the opponent marks the attempt, and its result is not recorded. Help counts when it arrives, so stopping in time leaves the attempt clean. Finishing a trivially won position automatically does not count as help.
- **Stop.** Stopping an automatic finish holds until the position is restarted. Stopping a hint changes nothing else.
- **Tablebase failures.** The first one switches the tablebase off until the position is restarted, so an offline player does not wait for it at every move.

Changes to settings apply to the game in progress.

## Settings

`AppSettings` has three parts: `practice` (tablebase, repetition, search limits, trivial positions, whether to show moves to mate), `appearance`, and whether progress syncs. Each has its own setter in `SettingsRepository`.

`appearance` holds only names: a theme (slate, green, plum or terracotta), a mode (system, light or dark) and a piece style (soft or classic). The theme colours both the app and the board. What the names look like is up to each platform's design system.

## Tests

Tests live in `commonTest` and run on the JVM and the iOS simulator. `iosTest` covers the graph and iCloud notifications. The build script tells the tests where upstream's position files are. Time, pace, dispatchers and storage are injected, so no common test waits for a clock or uses the network.

For Swift tests, `createIosAppGraph` has a version that takes a `storageDirectory`. It keeps everything in that folder and stays off iCloud. It still uses the real tablebase unless the settings turn that off.
