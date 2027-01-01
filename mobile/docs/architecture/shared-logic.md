# Shared logic

`mobile/sharedLogic`, package `me.efedaniel.chessendgames`, reaches Swift as the framework `EndgameCore`. Everything is `internal` unless an app needs it.

```txt
domain/model/         Board, Game, MoveTree, Premove, PositionCatalog, LessonCatalog, ApproachCatalog, PlayerProgress, Challenge, settings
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

`PositionCatalog` holds upstream's categories with their positions, and the mate puzzles. `parsePositionCatalog` reads them from upstream's two files, and adds what our own files say about them. An `EndgamePosition` has a `composer` where `composers.json` names one. `corrections.json` hides positions, changes the goal of some, and adds an en passant square to two. The square is refused when no pawn can have come past it. That happens before the catalogue exists, so nothing else in the app knows the wrong positions, and a subcategory with none left is not there. The file also has a `firstMove` for a few positions where the engine would not find it, and the move has to be legal. Both files name a position by the FEN it has upstream, so one with a new FEN keeps its composer. Fields that upstream adds are ignored, but our files are refused when they have anything unexpected, name a position that upstream does not have, or correct nothing. The positions of lessons and the mate puzzles never have a composer.

## Choosing a move

`MoveAdvisor` asks the tablebase when it is switched on and seven or fewer pieces remain, and the engine otherwise.

- If the tablebase knows the distance to mate for every winning move, its first move is best.
- If one move keeps the result, that is the move.
- If several do, the engine picks among them. Should it pick a move that spoils the result, the shortest known win is played instead, or the tablebase's first draw.
- A win that the fifty-move rule prevents counts as a draw, for the position and for every move.
- If the tablebase does not know the result, the engine answers as if it had not been asked.
- If the tablebase cannot be reached, the engine answers and the advice says so.

### How long the engine searches

`SearchLimit` says when a search ends. There are two kinds, besides a short one for easy wins that the app finishes by itself:

- **The opponent's reply** ends at the depth or the time of the strength in Settings, whichever comes first.
- **Help for the player**, which is a hint or the player's moves when solving, does not depend on that strength. It ends at a depth of 20, but only once the score is `enough` for the goal: 2 pawns ahead for a win, and no more than 1 behind for a draw. Until then it goes on, for at most 8 seconds. A win with a level score is the usual sign that the engine has missed something, and a little more time mostly finds it. A mate puzzle asks for a mate within the moves that are left.

If the time is up before the score fits, `Advice` is `isDoubtful`, and the goal is probably out of reach. `PracticeStore` then allows only 2 seconds for each further search, until a score fits again, or the player goes somewhere else in the line or restarts. Otherwise solving a lost position would keep the phone busy for minutes.

When the tablebase knows the result, the engine only chooses among moves that keep it, so the search ends at the depth whatever the score. A mate puzzle is the exception. With six or seven pieces the tablebase often does not say how far the mate is, so the engine still goes on until it sees one in time.

At the start of a position with a `firstMove`, a hint and solving use that move and ask nobody. It is the only move that is stored.

The engine remembers what it has searched. That helps within a game, and it means that a hint can change what the opponent finds next, although the opponent's limits stay the same. After other positions it could suggest a worse move, so it forgets everything when a search begins from another starting position.

[How good the hints are](../../content/README.md#how-good-the-hints-are) has the measurements behind these numbers.

### The tablebase and the engine

`LichessTablebase` sends one request at a time for the whole app, and nothing in it describes the player. After a "too many requests" answer it stays silent for a minute, during which the engine answers and nothing counts as a failure.

`PlatformEngine` is the engine as the app implements it: plain values in, a callback out, and a handle to cancel with.

## Practice

`PracticeStore` plays one challenge. An app makes one per visit, and calls `dispose()` when leaving.

- **Main thread only.** An action has taken effect in `state` when `onAction` returns, so a dropped piece never jumps back. Searches wait in the background.
- **The question.** The store asks whether to finish an easy win. It comes with one `Asked` event, after the event of the move before it. Nothing can be played or stepped through until the player answers.
- **State before events.** When an event arrives, the state already shows its result. Events wait until they are collected, and each goes to one collector.
- **Activity.** The store is idle, replying, finding a hint or solving. Moving needs it to be idle, and the player's turn unless they move both sides.
- **Before the start.** Some positions begin right after a pawn's double step, which the player can answer by taking en passant. The pieces alone do not show that, so `stepBeforeStart` has the step at the start of the line, and `lastMove` marks it on the board. It comes from the FEN, for every kind of challenge, and only when the capture is legal and a pawn can have made the step. It is no move of the game: `line` and the PGN do not have it, and nothing steps back before the start.
- **Interrupting.** Going to another move and solving also work while the opponent thinks. Both stop the search. After going to another move, the opponent waits to be asked, except at the start of the game. After a solve that was stopped, the opponent replies without being asked.
- **Pace.** A reply takes at least 450 ms to appear, so it can be followed by eye. A hint appears as soon as it is found.
- **Waiting for a reply.** After stepping back or a failed search it can be the opponent's turn with nothing coming. `canRequestReply` says so. The player can ask with `RequestReply`, step to another move or solve. They cannot move the opponent's pieces or ask for a hint then. Only `SetManual` lets them move both sides.
- **A hint takes its time.** Most take well under a second, and a few up to 8. The activity shows that it is searching, and `Stop` ends it at once.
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
- **Being covered.** `SetCovered` does the same while another screen of the app is on top of the game. The two are apart, because the player can leave the app and come back while the board is still covered. A premove waits until both are over. The automatic finish of an easy win waits only for the board, and makes no move while it is covered. Nothing else changes: the opponent replies, and the attempt stays clean.
- **Resting hint.** For 600 ms after the queue has emptied, `canRequestHint` is false, because Hint takes the place of the button that clears.
- **Clearing.** Interrupting the opponent, restarting, moving both sides, a failed search, the end of the game and turning the setting off clear the queue.
- **Easy wins.** The question comes at the same moment as without premoves, and they wait behind it. Playing on continues with them, and finishing the win clears them.

## Lessons

`LessonCatalog` holds the groups, their lessons and the positions of each. Its parser refuses a file with anything unexpected, such as an unknown group, a repeated id, a FEN that cannot be played, or a move that is not legal or not written exactly as `Board.san` writes it. A lesson's main line is already played out: each step has the `PlayedMove`, with the board after it, and a note.

A step, and the start of the line, can have `LessonMarks`: what to draw on the board to explain it. They are an area given by two opposite corners, single squares, and arrows, each a way from square to square. `spoken` says the same in words, unless the note does. How the marks look is up to each platform. The file gives them for a range of steps, and the parser hands them out to each one. It refuses squares that do not exist, arrows that lead nowhere, marks with nothing in them or with all three kinds, and steps that are missing or have marks already. Whether the marks are true is a matter for [the content check](../../content/README.md).

A lesson's position is an `EndgamePosition` with a title and a hint. It is played like one from the catalogue, with the same `PracticeStore`, and ends by the same rules. The hint is only text for the app to show.

`PlayerProgress` counts solved positions and finished lessons, and knows where to carry on. `LessonCatalog.next` decides what to offer after the player has reached the goal:

| Progress after the attempt | Next |
| --- | --- |
| Another position of the lesson is not solved | The first such position after this one, then the ones before it |
| Only this one is not solved, because of help | The same position again |
| All are solved | The lesson is finished. Next is the first unfinished lesson after it, then the ones before it, or none |
| All are solved, and were before the attempt | The following position. After the last one, the lesson is finished as above |

The app says whether the lesson was finished before the attempt, because the progress no longer shows it afterwards.

Outside an attempt, `positionAfter` and `positionBefore` give the neighbours of a position within its lesson, and `unfinishedLessonAfter` the lesson that a finished one leads to.

## Approaches

`ApproachCatalog` says how to approach the positions of a subcategory. `approach(to:)` takes a `SubcategoryId`, which a `PositionId` has too, and gives one of these:

- `Approach.ShortLesson`: a goal, three steps, the typical mistake and an example. The example has the start, the line and the marks of a lesson, and its own goal. A step of a checklist has a question, and the classic lessons that answer it. `classicLessons` are lessons to read on, with a sentence, and most have none.
- `Approach.ClassicLessons`: no text, but one or more classic lessons, with a sentence where they help only in part.
- `null`, for most subcategories.

`parseApproachCatalog` reads `approaches.json` after the catalogue and the lessons, because it names both. It is as strict as the parser of the lessons, and shares `MainLine` with it, which plays a line out and hands out its marks. It refuses a subcategory or a lesson that does not exist, and a subcategory that is there twice. Subcategories go by the names that upstream gives them. One that has lost all its positions to the corrections does not exist here either.

A short lesson has no positions and no progress of its own. `PositionCatalog.positionToPlay` gives the position to go on with: the first in the subcategory that is not solved, or the first of all when none is left.

## Settings

`AppSettings` has three parts: `practice` (tablebase, repetition, search limits, trivial positions, premoves, whether to show moves to mate), `appearance`, and whether progress syncs. Each has its own setter in `SettingsRepository`.

`appearance` holds only names: a theme (slate, green, plum or terracotta), a mode (system, light or dark) and a piece style (soft or classic). The theme colours both the app and the board. What the names look like is up to each platform's design system.

## Tests

Tests live in `commonTest` and run on the JVM and the iOS simulator. `iosTest` covers the graph and iCloud notifications. The build script tells the tests where upstream's position files and our own content are. Time, pace, dispatchers and storage are injected, so no common test waits for a clock or uses the network.

For Swift tests, `createIosAppGraph` has a version that takes a `storageDirectory`. It keeps everything in that folder and stays off iCloud. It still uses the real tablebase unless the settings turn that off.
