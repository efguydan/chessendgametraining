# Shared logic

`mobile/sharedLogic`, package `me.efedaniel.chessendgames`, reaches Swift as the framework `EndgameCore`. Everything is `internal` unless an app needs it.

```txt
domain/model/         Board, Game, MoveTree, Premove, PositionCatalog, LessonCatalog, PlayerProgress, Challenge, settings
domain/usecase/       MoveAdvisor, and the ChessEngine it asks
data/repository/      progress, settings and tablebase
data/local/           PlatformEngine, parsers for the bundled files, storage and cloud interfaces
persistence/          DataStore files; iCloud in iosMain
presentation/state/   PracticeUiState, PracticeUiAction, PracticeUiEvent
presentation/store/   PracticeStore and its factory
di/                   AppGraph, bindings, dispatchers; createIosAppGraph in iosMain
```

## Rules

`Board` is one position. It is immutable, checks every move for legality, and reads and writes FEN. `Game` adds the history, which repetition and PGN need. `MoveTree` holds every line the player has tried, with a cursor on the shown move. The move generator is checked against published move counts, and a test loads every bundled position.

## The catalogue

`PositionCatalog` holds upstream's categories with their positions, and the mate puzzles. `parsePositionCatalog` reads them from upstream's two files, and adds what our own files say about them. An `EndgamePosition` has a `composer` where `composers.json` names one. `corrections.json` hides positions and changes the goal or the FEN of others. That happens before the catalogue exists, so nothing else in the app knows the wrong positions, and a subcategory with none left is not there. Both files name a position by the FEN it has upstream, so a corrected one keeps its composer. Fields that upstream adds are ignored, but our files are refused when they have anything unexpected, name a position that upstream does not have, or correct nothing. The positions of lessons and the mate puzzles never have a composer.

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
- **Questions.** The store asks two: whether to finish an easy win, and in lessons whether to accept a draw. Each comes with one `Asked` event, after the event of the move before it. Nothing else can be done until the player answers.
- **State before events.** When an event arrives, the state already shows its result. Events wait until they are collected, and each goes to one collector.
- **Activity.** The store is idle, replying, finding a hint or solving. Moving needs it to be idle.
- **Interrupting.** Going to another move and solving also work while the opponent thinks. Both stop the search. After going to another move, the opponent waits to be asked, except at the start of the game. After a solve that was stopped, the opponent replies without being asked.
- **Pace.** A reply takes at least 450 ms to appear, so it can be followed by eye. Hints appear at once.
- **Waiting for a reply.** After stepping back or a failed search it can be the opponent's turn with nothing coming. `canRequestReply` says so. The player can ask with `RequestReply`, or move for the opponent.
- **Assisted.** A hint, solving, or moving for the opponent marks the attempt, and its result is not recorded. Help counts when it arrives, so stopping in time leaves the attempt clean, also when the solver has only made the opponent's reply. Finishing a trivially won position automatically does not count as help.
- **Stop.** Stopping an automatic finish holds until the position is restarted. Stopping a hint changes nothing else.
- **Tablebase failures.** The first one switches the tablebase off until the position is restarted, so an offline player does not wait for it at every move.

Changes to settings apply to the game in progress.

### Premoves

While the opponent is replying, `Premove` queues a move for the player. `premoves` has the queue, and `possiblePremoves` has what can join it.

- **What fits.** `Board.premoves` goes only by how a piece moves, whatever stands in the way now. That includes pawn captures, castling while the right exists, and squares of the player's own pieces, to recapture there. Only the player's own king is left out, because it is never captured.
- **The plan.** `PremovePlan` plays the queue on the board without replies. A premove from where the plan leaves a piece joins the end of the queue. One from where the piece really stands replaces its plan, and drops what was queued after it.
- **Playing.** The reply shows for 560 ms, which is 280 ms to arrive and as long to be seen. Then the first premove is played, exactly as if the player had made the move at that moment, so the result, the question about an easy win and the pace are the same. The others wait for the next reply. The store counts as replying until then.
- **Not possible.** If the first premove is not legal, the whole queue goes, and the notice `PremoveNotPossible` says which move it was.
- **Holding.** `HoldPremoves` keeps the next premove back while the player decides whether to clear the queue. The hold ends with the queue.
- **Being away.** After `SetAway`, for example because another app is in front, no premove is played. When the player is back, the reply shows for its whole time again.
- **Resting hint.** For 600 ms after the queue has emptied, `canRequestHint` is false, because Hint takes the place of the button that clears.
- **Clearing.** Interrupting the opponent, restarting, moving both sides, a failed search, the end of the game and turning the setting off clear the queue.
- **Easy wins.** The question comes at the same moment as without premoves, and they wait behind it. Playing on continues with them, and finishing the win clears them.

### Draw offers

Against the best play a draw can take 50 to 85 moves, long after the player has understood it. In lessons the opponent therefore offers a draw. `Challenge.offersDraw` says so, and only a `Challenge` made from a `LessonPosition` with a draw as its goal sets it.

- **When.** Right after a reply, once the player has made 15 moves in the current line and the tablebase says that the position after the reply is a draw. The engine's opinion is not enough, so there is no offer offline or with the tablebase switched off. The game then goes on to its real end.
- **The question.** `drawOffer` is set until the player answers. Premoves wait behind it, as behind the question about an easy win, which goes first if both are due. Moving both sides withdraws the offer.
- **Resting.** For 600 ms after the offer has come, `canAccept` is false and accepting does nothing, because its button takes the place of Hint and of the button that clears the premoves. Declining works at once.
- **Accepting** ends the game with `GameEnd.AGREEMENT`, which is recorded like any other draw. The end belongs to that place in the move tree, so it is still there after stepping back and forward again, and the PGN ends with `1/2-1/2`. Coming to that place again by playing, and not by stepping, takes the end back, and the offer comes again.
- **Declining.** The next offer comes after 15 more moves by the player, whatever line they are in. Moves by the solver do not count.

## Lessons

`LessonCatalog` holds the groups, their lessons and the positions of each. Its parser refuses a file with anything unexpected, such as an unknown group, a repeated id, a FEN that cannot be played, or a move that is not legal or not written exactly as `Board.san` writes it. A lesson's main line is already played out: each step has the `PlayedMove`, with the board after it, and a note.

A lesson's position is an `EndgamePosition` with a title and a hint. It is played like one from the catalogue, with the same `PracticeStore`, except that [a draw can be agreed](#draw-offers). The hint is only text for the app to show.

`PlayerProgress` counts solved positions and finished lessons, and knows where to carry on. `LessonCatalog.next` decides what to offer after the player has reached the goal:

| Progress after the attempt | Next |
| --- | --- |
| Another position of the lesson is not solved | The first such position after this one, then the ones before it |
| Only this one is not solved, because of help | The same position again |
| All are solved | The lesson is finished. Next is the first unfinished lesson after it, then the ones before it, or none |
| All are solved, and were before the attempt | The following position. After the last one, the lesson is finished as above |

The app says whether the lesson was finished before the attempt, because the progress no longer shows it afterwards.

Outside an attempt, `positionAfter` and `positionBefore` give the neighbours of a position within its lesson, and `unfinishedLessonAfter` the lesson that a finished one leads to.

## Settings

`AppSettings` has three parts: `practice` (tablebase, repetition, search limits, trivial positions, premoves, whether to show moves to mate), `appearance`, and whether progress syncs. Each has its own setter in `SettingsRepository`.

`appearance` holds only names: a theme (slate, green, plum or terracotta), a mode (system, light or dark) and a piece style (soft or classic). The theme colours both the app and the board. What the names look like is up to each platform's design system.

## Tests

Tests live in `commonTest` and run on the JVM and the iOS simulator. `iosTest` covers the graph and iCloud notifications. The build script tells the tests where upstream's position files and our own content are. Time, pace, dispatchers and storage are injected, so no common test waits for a clock or uses the network.

For Swift tests, `createIosAppGraph` has a version that takes a `storageDirectory`. It keeps everything in that folder and stays off iCloud. It still uses the real tablebase unless the settings turn that off.
