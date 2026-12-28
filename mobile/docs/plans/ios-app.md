# iOS app

## Goal

Release Chess Endgames Training on the App Store: a native app for practising endgames against best play, with its own look and progress that syncs between the player's Apple devices.

Version 1 covers 3,458 of upstream's 3,571 endgame positions, the mate-in-1-to-10 puzzles and 26 [lessons](lessons.md) on classic endgames, on iPhone and iPad, iOS 17 or later, in English. For 32 of the 132 groups of positions it also says [how to approach them](lessons.md#how-to-approach-it). The app is free.

## Current state

- Upstream is a web app (`code/`), and its Android app is a wrapper around that website. Neither gives us native code to build on.
- `mobile/sharedLogic` and `mobile/engine` are done and tested (stages 1 and 2).
- The screens are designed and approved (stage 3), and the practice screen is being built (stage 4).

## Approach

- `mobile/sharedLogic` holds the rules, positions, game flow, tablebase client, settings and progress in Kotlin.
- `mobile/engine` holds Stockfish behind a C interface, so an Android app can use the same source.
- `mobile/iosApp` holds the SwiftUI screens, sound, haptics and the adapter from Stockfish to the shared engine interface.
- The opponent plays from Lichess's online tablebase when seven or fewer pieces remain, and from Stockfish otherwise or when offline.

## Stages

1. Shared logic in Kotlin, with every Swift test ported.
2. Stockfish building and tested on iOS.
3. Visual direction chosen from mockups, then recorded as design tokens.
4. Practice screen: board, moves, hints, solving, variations, results.
5. Browsing: home, categories, position grid, mate puzzles, settings.
6. iCloud sync, credits, accessibility, iPad layout.
7. [Release](release.md): device testing, privacy details, screenshots, App Review.

Each stage ends in something that can be run and reviewed.

## Testing

- Shared logic: unit tests on the JVM and the iOS simulator, including published move counts and a check that every bundled position loads.
- Engine: tests on macOS and the iOS simulator, including cancellation.
- App: tests for view models and the engine adapter, plus a walkthrough of each screen in the simulator. iCloud and performance need a real device.
- CI: the shared logic, engine and app tests run on every pull request. While GitHub is short of Macs, they share one macOS job. See [CI](../architecture/ci.md).

## Tradeoffs

- A small Stockfish network (1.1 MB) keeps the app small. It is weaker than the full 75 MB network, which matters little in endgames.
- iCloud needs no accounts or server, but progress will not reach a future Android app.
- Upstream's position files are read in place, so their fixes reach us by merging.

## Decisions

- Kotlin Multiplatform with native UI on each platform. iOS first, Android later if wanted.
- GPL-3.0 with public source, because the app builds on GPL-3.0 code and includes Stockfish.
- The app is called Chess Endgames Training. Code uses `me.efedaniel.chessendgames`, so the display name can change without touching it.
- Visual direction: a slate blue theme with a white main button by default, so the app does not look like chess.com. Players can switch to Green, Plum or Terracotta in Settings, which changes the app and the board together. Every theme has a dark and a light version, which follows the system setting unless the player picks one. The font is Figtree (OFL).
- Home's bar shows the app icon and "Endgames". The app icon is a single white king on slate blue, chosen over two kings in opposition. Its sources are in `mobile/iosApp/Artwork`.
- Every screen uses the standard iOS navigation bar, which brings swipe back, accessibility and Liquid Glass with it.
- Liquid Glass on iOS 26 and later also for our own controls that float above content: the move strip, action buttons and the result. The board, cards, tiles and settings rows stay solid. iOS 17 to 25 gets solid versions of the same controls.
- Premoves, approved on 26 December 2026 and on by default, with a switch in Settings. While the opponent thinks, the player can queue several moves. The first plays after the reply if it is legal, and otherwise all are cleared with a reason. While any are queued, the Hint button clears them. A premove may go to a square with a piece of the player's own, to recapture there. Stepping back and Solve interrupt the opponent and clear premoves.
- The result of a game, changed on 27 December 2026: on a phone held upright it is the system's sheet, at the height of its content and without dimming, so the board never moves. One line of text replaces the bars that compare the moves. Swiping it down leaves the final position on the board, and "Review moves" goes back to the start. Where the game is over, the main button then offers what the result offered, in the place of Hint. In landscape and on an iPad, the result keeps its place beside or below the board, with the bars. Since 28 December 2026 the row of moves, the status and the tools are hidden for as long as the sheet lies over a part of them, because half of them is no use.
- Four sets of sounds, chosen by the owner on 28 December 2026: Felt, Wood, Marimba and Plain, which has the sounds the app had until then. Felt is the default, also for people who have the app already. An update therefore changes their sounds unless they choose Plain. A tap in Settings plays a sample. See [Sounds](../architecture/ios.md#sounds).
- Moves to mate are hidden by default, because the number can give the answer away. A setting shows them.
- "Report a problem" opens the repository's GitHub issues page.
- Upstream's owner allows the app. We asked about the App Store and the name in [a public issue](https://github.com/supertorpe/chessendgametraining/issues/102). They answered that they have no problem with that, as long as the About page links to their project. The link is right under "Based on Chess Endgame Training".
- Many of the endgame positions come from the collection of M. Croitor. According to upstream's owner in the same issue, D. Kofránek collected positions there and sorted them for training. The published collection has 2,263 of the 3,571. The other 1,308 are not in it, whole groups among them, such as the basic mates, and we do not know where they come from.
- Composers are credited, decided on 27 December 2026. Where we know who composed a position of the catalogue, the line under its goal says so, with the year. The credits name all of them as a group, with M. Croitor and D. Kofránek. A missing name is better than a wrong one, so 1,478 positions say nothing. See [composers.json](../../content/README.md#composers).
- Positions that cannot be solved are hidden, decided on 27 December 2026. The tablebase found 44, for example draws that the opponent wins against any defence. Three draws that can be won are wins now. Larger positions are beyond the tablebase, and Stockfish judged them, also decided on 27 December 2026: 69 more are hidden, 8 draws are wins, and 2 got the en passant square that their study needs. 15 that it did not settle stay. Upstream's file stays as it is. See [corrections.json](../../content/README.md#corrections).
- Hints and solving do not depend on the opponent's strength, since 28 December 2026. They search until the score fits the goal, for up to 8 seconds, and twelve positions have a stored first move. The opponent searches with the same limits as before. See [how good the hints are](../../content/README.md#how-good-the-hints-are).
- No tips for now. They were built and removed again before the first release. If they come back, they need in-app purchase, because Apple does not generally accept external donation links from individual developers.

## After 0.0.2

- Done on 28 December 2026: the hints of all larger positions are measured with the app's own engine, and hints and solving are better for it. The two positions that were hidden because of a bad hint are back.
- Decided on 28 December 2026: in five larger positions a later hint can still give the goal away, even with a connection, and they stay in the app. The player can still solve them. They are [listed with the measurements](../../content/README.md#how-good-the-hints-are).

## Checks on a real iPhone

- Done on 26 December 2026: dragging is smooth, swipe back feels normal, and Settings sees iCloud.
- To do: listen to the four sets of sounds, also in silent mode, with music and with VoiceOver, and feel the vibrations, sync between two devices, play a game with VoiceOver, and time some hints on the oldest iPhone at hand without a connection. In `7N/7p/p3P3/8/1P5k/8/6K1/3b4 w - - 0 1` one should take about 2 seconds or less.

## iPhone Duo

The owner approved a design for it on 28 December 2026. Version 0.0.3 has its first part, and the half-folded phone comes after that version. It uses the layouts that iPads and phones on their side have already, with as few special cases as possible.

1. **The layouts for both displays** are built. [What the app does on each](../architecture/ios.md#iphone-duo).
2. **The fold** comes after version 0.0.3, as the owner decided on 28 December 2026. Half folded, the board stays on one side of it. Like a book, the board ends at the fold and the controls start after it. Like a laptop, the board stands above the fold, and the controls stay where they are below it. The board gets smaller for that, but it does not jump. iOS 27.1 tells where the fold is, only while the phone is half folded, as a `ReservedRegion`.

The layouts follow the space and not the device, so windows on an iPad change as well. In one that is up to 925 points wide and at least 500 high, the controls beside the board were too narrow. The board makes room for them: it has 352 points instead of 397 in a window 640 wide, 387 instead of 436 at 704, and 448 instead of 496 at 800.

Practice keeps a menu of its own behind the three dots. Apple asks for its `ToolbarOverflowMenu` there, but on other iPhones and iPads its button has black dots instead of the theme's colour, and VoiceOver says "More" instead of "More options".

We have not seen the app on an open or half-folded phone, because only Device Hub can open and fold a simulator with iOS 27.2. Xcode 27.3 also has `XCUIHinge` for UI tests, which that simulator does not support. Somebody should fold the app in Device Hub before the second part is released.

## Open questions

- M. Croitor's collection, where many of the endgame positions come from, has no licence text. On 27 December 2026 the user [asked](https://github.com/mcroitor/endgame.md/issues/23) whether the app may use them, and waits for an answer. The tags match those of Harold van der Heijden's study database, so part of the collection may come from there. The owner decided on 28 December 2026 that the positions stay in the app, also for the release. The mate puzzles are GPL-3.0 and fine.
- GPL-3.0 and the App Store's terms conflict on paper. Upstream has no objection, but Stockfish's authors cannot realistically all be asked. Lichess's GPL app also ships Stockfish on the App Store. Submit a custom GPL licence text instead of Apple's standard one.
- Read Lichess's terms of service for use of the tablebase by other apps. We could not load the page automatically.
- EU trader status in App Store Connect. Apple asks for it also when an app is free.
- The name is ours in App Store Connect since 27 December 2026. It is one letter away from upstream's, so have a suffix or alternative ready in case App Review objects. The limit is 30 characters, and the name uses 23.
