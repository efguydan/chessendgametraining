# Project assumptions

What the code takes for granted today. Update this list in the same change that adds or breaks an assumption. Decisions and their reasons belong in the [ADRs](../adrs).

## Product

- One player per device. There are no profiles.
- The app is in English. Kotlin code contains no text meant for the screen. Names, lessons and composers come from the bundled files.
- Positions from the catalogue and from lessons count towards progress. Mate puzzles do not. The app decides this with `recordsResult`.
- A lesson is finished when all of its positions are solved. Its hint sentences are no help, because they do not name the move. *Checked by `LessonViewModelTests`.*
- Only the rules of chess end a game, in lessons as in the catalogue. Repetition ends it unless the player turns that off. *Checked by `PracticeStoreTest` and `LessonViewModelTests`.*
- Continue and Random on Home are about the catalogue only. A lesson's position does not change what Continue offers. *Checked by `LessonViewModelTests`.*
- At the start, the player learns from the board and the status when they can take en passant. It reaches 2 positions of the catalogue, 15 mate puzzles and no lesson. *Checked by `PracticeStoreTest`, `PositionCatalogTest` and `PracticeViewModelTests`.*
- As in the original app, stepping back after a failed attempt and then winning counts as solved.
- Asking the opponent to reply is not help. Moving for the opponent is.
- A premove is an ordinary move, and not help. It is never played while the player is in another app, or while another screen covers the board. *Checked by `PracticeStorePremoveTest`. `PresenceTests` checks when a screen counts as covered, and by hand we checked that practice passes it on.*
- Every answer that is legal after some reply could have been queued before it. *Checked by `PremoveTest`.*
- Moves to mate are hidden unless the player turns them on. The shared code always reports them, and the app hides them.
- The theme sets the board colours too. There is no separate board setting.
- Every set of sounds has one for each moment that changes the board. Picking up a piece and a premove are silent in all of them. *Checked by `SoundSetTests`.*
- Whoever never chose a set of sounds hears Felt, and nothing is saved for them. *Checked by `FeedbackSettingsTests`.*
- The iOS app has one window. *Checked by `AppInfoTests`.*
- The website's privacy page has the same words as the policy in the app. *Checked by `mobile/website/test_site.py`.*
- The website describes what the app does: the lessons, the help that does not count, the devices, and that it is free. Nothing checks this.
- TestFlight handles testers' data as Apple described it on 27 December 2026: what it shares, how long it keeps it, and that testers who join with a public link stay without a name. The privacy policy says so. Nothing checks this.
- A build on TestFlight runs for up to 90 days. The beta page says so. Nothing checks this.
- The texts for the App Store describe what the app does, and `age_rating.json` is right about its content. Nothing checks this. Their lengths are *checked by `checks_test.rb`.*
- The screenshots for the App Store show the app as it is. They only change when `make_pictures` runs, so run it before each version that goes to the App Store, and look at them. Their positions are from lessons or mate puzzles, and the numbers in their headlines are right. *Those two are checked by `checks_test.rb`.*
- `AppInfo.appStoreID` is empty, so About has no row to rate the app. The ID exists since the app has its record in App Store Connect. Set it before the version that goes to the App Store.
- `develop` goes into `master` with a merge commit, so the tags of uploads are in `master` too. *Checked by the lane `submit`.*
- The app is free, and offered everywhere except China mainland and Vietnam. *Checked by the lanes `store_status` and `submit`.*

## Positions

- Upstream keeps `endgamedatabase.json` and `checkmate.json` in `code/src/static`, in their current format. Fields we do not know are ignored. *Checked by `PositionCatalogTest`.*
- Upstream has 3,571 endgame positions, and 1,000 mate puzzles for each of 1 to 10 moves. An upstream merge that changes this fails the tests, so that we notice. *Checked by `PositionCatalogTest`.*
- `mobile/content/corrections.json` hides 113 of them, changes the goal of 11, adds an en passant square to 2 and has a first move for 12, so the app has 3,458. Each FEN in it is in upstream's file, each changed goal differs from the one there, a pawn can have come past each new square, and each first move is legal. Otherwise the tests fail, and an app built from it would not start. *Checked by `PositionCatalogTest`.*
- Every goal in a position of up to seven pieces can be reached against best play, after the corrections. We compared all of them with the tablebase in December 2026. *`mobile/content/corrections/check.py` proves the corrections, and is run by CI and by hand.*
- The goal of a position does not change once the app is in the App Store. A result does not say which goal it was for. See [Persistence](persistence.md#progress). *Not checked by a test.*
- The goals of the 667 positions with more pieces can be reached as far as Stockfish can tell, after the corrections. It did not settle 15 of them, which stay as upstream has them. See [Corrections](../../content/README.md#more-than-seven-pieces). *Not proven. `check.py` only compares the corrections with what Stockfish found.*
- Every bundled position is legal and not already over. *Checked by `PositionCatalogTest`.*
- `mobile/content/composers.json` names the composers of 2,079 of upstream's positions, 2,009 of them with a year. The app hides 99 of them. Each FEN in it is in upstream's file, so an upstream merge that changes one of them fails the tests, and an app built from it would not start. *Checked by `PositionCatalogTest`.*
- The names and years are right as far as M. Croitor's collection is. We checked the years against the composers' lives, and an independent review compared 752 of the names with a second source. *Not checked by a test.*
- A FEN identifies a position. If upstream or a correction changes one, progress on it is lost.
- The side to move in a position is the side the player has, unless the app says otherwise.

## Lessons

- `mobile/content/lessons.json` has 26 lessons with 103 positions. Every position is legal and not already over, and every main line is legal. *Checked by `LessonCatalogTest`.*
- The goals, the moves to mate, the player's moves in the main lines and the moves the hints point to agree with the tablebase. So do the statements in the text that have a check. *Checked by `mobile/content/check`, which is run by CI.*
- The note in each lesson, classic or short, tells the player that the moves are checked by the engine. Stockfish agrees with every move that a lesson calls good, except that it does not see five draws with the wrong bishop. *Its answers are stored, and `mobile/content/check` compares them, which is run by CI.* Which moves a hint or a sentence means was decided by hand.
- The rest of the text is right: explanations, advice, history, titles, and what a hint is taken to mean. The note in each lesson says that the explanations may be wrong. *Only read by hand. `check.py --manual` lists it.*
- A position that is also in the main catalogue has the same FEN and the same goal there, so sharing its result is right. No lesson has a position twice. *Checked by `LessonCatalogTest`.*
- The marks on the board of a main line agree with the position, and so do the squares, lines and pieces in their words. *Checked by `mobile/content/check`, which is run by CI.* The rest of their words is right, and each arrow is the one worth showing. *Only read by hand.*
- Only the board at the top of a lesson or a short lesson has marks. *Checked by `LessonViewModelTests` and `LessonPresentationTests`.*
- The id of a lesson never changes.
- The text on the typical mistake starts with "The typical mistake" or "The typical mistakes", which the iOS app sets in bold. *Checked by `LessonPresentationTests`.*

## Approaches

- `mobile/content/approaches.json` covers 32 of the 132 subcategories: 19 with one of 11 short lessons, and 13 with classic lessons. Upstream's names for them stay. A name that is gone fails the tests, and an app built from it would not start. *Checked by `ApproachCatalogTest`.* When upstream adds a subcategory, that test fails too, because it counts them. Then decide whether the new one needs an approach.
- The goals of the examples, the player's moves in them and the sentences that have a check agree with the tablebase. No example is a position that the app has. *Checked by `mobile/content/check`, which is run by CI.*
- The plans are good advice, and the mistakes are typical. *Only read by hand.*
- A short lesson is not one of the lessons that Home counts. It has no positions of its own, so reading it changes no progress.
- Every checklist has three questions, as the row in the category says. *Checked by `ApproachTests`.*
- Reading how to approach a position during a game is no help, and what Continue on Home offers stays the same. *Checked by `ApproachTests`.*

## Tablebase

- `tablebase.lichess.org` stays free to use, covers seven pieces, and keeps its answer format.
- Its answers never change, so the system's cache may serve them without asking again.
- Lichess wants one request at a time, a minute of silence after "too many requests", and an app name in the User-Agent. *Checked by `LichessTablebaseTest`.*
- Three seconds without data means it is unreachable.
- A request tells Lichess nothing about the player apart from their IP address, as the app's privacy policy says. *The language is checked by `LichessTablebaseTest`.*

## Engine

- The app answers every search exactly once, unless it was cancelled. A second answer is ignored.
- Cancelling is safe at any moment, including just after a search has finished.
- Scores are from the side to move's point of view. Mate distances are in moves, not half-moves, and count the move the engine chose. *Checked by `MoveAdvisorTest`.*
- The app creates one engine. Creating two at the same time is not safe.
- Below 15 centipawns the engine does not consider a side to be winning.
- For a hint, 2 pawns ahead is enough to believe in a win, and 1 behind is still a draw. Of 3,229 first hints whose score was good enough, 4 were wrong. *Measured in December 2026, see [How good the hints are](../../content/README.md#how-good-the-hints-are). No test covers it.*
- The slowest iPhone that runs the app searches about 1.5 million positions a second, a third of what a Mac with an M5 Pro does. The limits of hints were chosen for that. *Taken from general benchmarks, and not measured on a phone.*
- The engine remembers only the game it is in. A search from another starting position begins with nothing. *Checked by `StockfishEngineTests`.*

## Storage

- One graph per process uses the player's files.
- A device that has synced has the lineage that is in iCloud. Any other lineage belongs to a device that has not synced yet, or to another iCloud account. *Checked by `ProgressRepositoryTest`.*
- Progress for the whole catalogue fits in iCloud's key-value store, which allows 1 MB. *Checked by `PlayerProgressTest`.*
- Released versions of the app will read what we store today. A new format must be one that they refuse to read, for example because it has an extra field. *Checked by `ProgressRepositoryTest`.*

## Threads

- Stores are used from the main thread only, and their dispatcher never runs a new coroutine before the current code returns.
- Repositories can be used from any thread.
