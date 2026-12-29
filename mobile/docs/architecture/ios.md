# iOS app

`mobile/iosApp` is a SwiftUI app for iPhone and iPad, iOS 17 or later. It draws the screens, plays sounds and haptics, and gives the shared code its chess engine. Rules, positions, game flow, settings and progress come from [the shared logic](shared-logic.md).

```txt
App/            start, services, navigation, the Stockfish adapter, launch arguments and the moves they play
DesignSystem/   Tokens, Components, Feedback (sounds and haptics), Fonts
Board/          the chess board: drawing, touches, VoiceOver, pieces that keep their identity
Home/           Home, a category and its grid of positions
Lessons/        the list of lessons, a lesson with its main line, text and positions, and how to approach a subcategory
Practice/       playing a position
Settings/       settings, About, credits and licences
```

## From the shared code to the screen

`AppServices` is made once, when the app starts. It holds the shared `AppGraph`, sounds and haptics, and the last opened positions.

```txt
Screen  ─owns─►  view model  ─►  shared stores and repositories
   │                 │
   └─► ContentView(state, onAction)
```

- A **screen** (`PracticeScreen`) owns its view model and runs `observe()` for as long as it shows.
- A **view model** (`PracticeViewModel`) is `@Observable`. It follows the shared flows and builds one `Equatable` state struct from them. It adds only what belongs to the screen, such as the chosen piece or whether the board is flipped. Everything the player does arrives as one action enum.
- A **content view** draws that state and knows nothing else.
- **Words** come from `PracticePresentation`, `BrowsePresentation`, `LessonPresentation` and `ApproachPresentation`, which keep no state, so tests can check every wording.

`PracticeViewModel` makes one shared `PracticeStore` for each position, and disposes of it when the player opens another one or leaves. While the store is busy, buttons that it would ignore are disabled.

When the store asks whether to finish an easy win, `StatusView` shows the question, and `PracticeTools` two answers in the place of the tools. VoiceOver reads the question out once, after the move that led to it.

Premoves have no view model of their own. While the store is replying, the board offers `possiblePremoves` instead of legal moves, and `PracticeViewModel` sends a `Premove` instead of a `Play`. It decides when the finger lifts, so a drag that the reply interrupts goes on as an ordinary move if it still can. `PremoveMarks` works out which squares, faded pieces and numbers the board draws for the queue. `HoldButton` clears it, and tells the store while a finger rests on it. The app also tells the store when it goes to the background and comes back, so that no premove is played unseen.

`StockfishAdapter` connects `StockfishKit` to the `PlatformEngine` that the shared code asks for moves.

### The line under the goal

It names the composer of a position from the catalogue, if known, and then the result so far: "E. Pogosyants, 1972. Not solved yet". On an iPad, and on an iPhone on its side, the whole line shows and takes a second one if it needs to.

A phone held upright has no room for that without moving the board. `PracticeProgress` therefore has the name in up to three lengths, and `GoalLabel` shows the longest that fits on one line. The year goes first and then the initials, except that "V. and M. Platov" stays. If even the shortest is too long, the name loses its last letters. Text larger than the default size goes through the same lengths, but instead of cutting a name it then shows the whole line on two. VoiceOver always reads the whole name and the year.

### The start of a position

The status under the board says "Your move". When the store has a `stepBeforeStart`, it says for example "Black has just played b7-b5" instead, and the board marks the two squares as after any move. VoiceOver reads the same words in the status, and at the end of the board's label. A hint takes the place of the words, but the squares stay marked.

### The result of a game

`PracticeArrangement` decides where the result goes. On a phone held upright, and in a narrow window on an iPad, it comes up in the system's sheet (`resultSheet`), which is as high as its content. Elsewhere it has a place of its own beside or below the board, and shows in `ResultPanel`. When the device turns, it changes from one to the other. Both draw `ResultContent`. The sheet has one line of text, which is `brief` or else `message`, and the panel has bars that compare the moves.

The sheet does not dim the board, so the screen behind it stays in use. The system does not expect that everywhere, so the app takes care of a few things:

- **Closing.** Swiping the sheet down leaves the final position on the board, and the main button offers what the result offered. "Review moves" goes back to the start. When something else takes the result away, the sheet goes without either.
- **Waiting.** The system forgets a sheet that comes while something else is presented, such as the question before a restart. The result waits until that is gone. The other way round, the tools take no taps from the end of the game until the result is closed, so that the question before a restart cannot come in its way.
- **Leaving.** The sheet belongs to the window and not to the screen. It goes when the player leaves the screen, and does not come up while they are swiping back.
- **Sharing.** `ShareLink` cannot present anything while the sheet is up. The menu then shares through `UIApplication.share`, which presents from the sheet.
- **VoiceOver** reads only the sheet while it is up, and starts at its title.
- **What the sheet covers.** The row of moves, the status and the tools are each hidden for as long as the sheet lies over a part of them. On a phone held upright that is all three, also where a part would stick out beside or below the sheet. `ResultSheetPosition` follows the upper edge of the sheet, also under a finger, and `HiddenByResult` compares it with the lower edge of each. So they come back one by one while the sheet is pulled down, and all at once as soon as it is certain that the sheet goes. In a tall, narrow window on an iPad the sheet does not reach the row, which then stays.

After the result, `wayOn` in the state says where the main button leads. The tools show it in the place of Hint for as long as the shown position is over. The view model remembers how each line of the attempt ended, because the store forgets it when the player steps away. After a choice in the result or on that button, the tools ignore taps for a moment, because a double tap could ask for a hint. They do the same when the screen comes up, because the main button of a lesson is in the same place.

### Lessons

`LessonPage` has the board, the row of moves, the note on the shown step, the text and the main button, in one column or in two. `LessonLine` steps through the moves, which the shared code has already played out. It keeps a `PieceSprites` for the board and gives `MoveStrip` the same items as practice does. A lesson and a short lesson use both, and bring their own text. Without `onRemove` the strip is only for stepping. The space under it always fits the longest note of the lesson.

`LessonLine` also gives the board the marks of the shown step, as `lessonMarks` in `BoardContent`. Nothing else sets them, so no other board has any. `BoardSurface` draws them with the views in `LessonMarkViews`, in this order from below: the squares, the light veil of an area, the last move and a check, the dashed outline and the brackets, the coordinates, and the arrows. The pieces come on top. The shapes measure in squares and take their size from the board, and `BoardGeometry` turns them for Black. An outline is cut off at the edge of the board, and a bracket leaves its corner to a coordinate. VoiceOver reads the marks as the end of the board's label, and nothing announces them.

After the typical mistake, `AINote` tells the player that the moves are checked by the engine, and that the explanations are written with AI and may be wrong. Below that is a link to report a mistake. The view takes its words from outside, so that a page where something else is checked can have others. `LessonPresentation.aiNote` has those of the lessons, and [CI](ci.md) keeps them true. `TextBesideIcon` lays out both the note and the typical mistake, so their texts begin at the same place. At accessibility sizes, the icon goes above the text.

A lesson's position is played by `PracticeViewModel`, as `PracticeStart.lesson`. That adds three things:

- **The hint sentence.** Until a move is played, the first tap on Hint shows the lesson's sentence without telling the store, so the attempt stays clean. The next tap asks the store for a move. It is ignored right after the first, because a double tap would cost the clean result. Once a move was played, only Restart brings the sentence back.
- **Where the lesson goes on.** When an attempt begins, the view model remembers whether the lesson was finished. After a success it asks `LessonCatalog.next`, and the result has the answer in `lessonStep`.
- **Staying in the lesson.** Next and Previous in the menu go through the lesson's positions, which `LessonCatalog` knows, and Random is left out. `LastPositions` remembers only positions from the catalogue, so Continue on Home does not change.

### How to approach it

`ApproachPresentation` turns what the shared code has about a subcategory into the row above its positions, the entry in the menu of a game, and the page. The row and the entry lead to the same place:

| The subcategory has | Leads to |
| --- | --- |
| A short lesson | A `LessonPage` with the goal, the numbered steps and the typical mistake. A checklist has a row below each question, which opens in place to show its classic lessons |
| Classic lessons, and a sentence about them or more than one | A page with the sentence and the lessons, without a board. It has no note about AI, because it only says where to read on, and each lesson has the note |
| One classic lesson without a sentence | That lesson |
| Nothing | There is no row and no entry |

The main button plays the first position that is not solved. The rows of a checklist start closed, and stay as they are while a lesson covers the page.

**On top of a game.** The entry is last in the menu, only for positions from the catalogue, and dimmed while the app plays the moves itself. The game stays in the path below the page, with its view model, and the main button is "Back to position 6". Nobody watches the store meanwhile, so its events wait: the player hears the opponent's reply when they are back, and VoiceOver reads it. A result that was showing comes up again.

`onCover` tells `PracticeViewModel` when a screen covers the game, and the store then plays no premove and does not go on to finish an easy win. The game counts as covered from the start of the way to the other screen until the way back has ended. A player who only pulls the page aside to look does not set a premove off.

## Navigation

`RootView` has one `NavigationStack` with a path of `Route` values: a category, the lessons, a lesson, how to approach a subcategory, a position to practise, or the settings. Screens ask for a route and do not navigate themselves. Pages below Settings are the exception, because nothing else leads there.

A lesson takes the place of the first lesson in the path and of everything above it, so after "Next lesson" the way back does not lead through every lesson before. The list of lessons takes the place of a list or a lesson in the same way. What is below them stays. From the list, the way back leads to the list. A lesson that was opened from a category or on top of a game leads back there, and the game goes on. Such a lesson can open a game of its own, so two can be alive. The engine then answers one after the other.

The system has no transition for one lesson replacing another on the same level. `RootView` fades it in, tells VoiceOver that the screen changed, and ignores taps for a moment, so a double tap does not reach the new lesson.

Every screen uses the system's navigation bar. `barTitle` gives it the app's font and colours. On the board, `SwipeBackRules` lets a touch on a piece drag it, and keeps swiping back from the edge of the screen everywhere else.

The app has one window. Two would share the engine, the screen lock and the last position.

## Design system

Screens use tokens and components from `DesignSystem`, never raw colours, fonts or curves.

- **Tokens:** `Palette`, `TextStyle` (Figtree, growing with the player's text size), `Spacing`, `Radius`, `ControlSize` and `Motion`. [Animations](animations.md) explains the last one. Anything to tap is at least 44 points high. Only a `TextLink` between paragraphs can be a little lower: it can be hit up to 12 points from its words, because another link may be close. The one in `AINote` reaches further.
- **Themes:** Slate, Green, Plum and Terracotta, each with a dark and a light palette in `ThemePalettes.swift`. A theme colours the app and the board together. `RootView` puts the palette and the piece style in the environment. Tests check that text is readable in every theme, and that the marks of a lesson show on every square.
- **Layouts** follow the space there is, not the device: `PracticeArrangement`, `HomeArrangement` and `LessonArrangement` choose one from the size. A lesson uses the sides of practice where its board is then no smaller. Elsewhere the board is above the text, and leaves room for the move strip and the note. The list of lessons has as many columns as fit. The names of a `SegmentedChoice` stand side by side in equal widths. Where one would get much smaller than the others, the long ones get more of the width. Very large text puts them in a column.

### iPhone Duo

The system puts its bar, with Back and the menu, at one side of the display, except when the phone is open and upright. That leaves unusual spaces, in points:

| | Display | For a screen | What the app does there |
| --- | --- | --- | --- |
| Closed, upright | 466 x 678 | 382 x 562 | Too low for a board from edge to edge. In practice everything is as wide as the board |
| Closed, on its side | 678 x 466 | 594 x 350 | The board is beside the controls or the text, with a margin at the edge that has no bar |
| Open, upright | 669 x 951 | 669 x 849 | As on an iPad that is upright |
| Open, on its side | 951 x 669 | 867 x 575 | Practice and lessons keep 280 for what is beside the board. Home has two columns with small cards |

The last two are measured in a window of that size, with the bar where Apple says it is, and not on the open phone. The rules hold if a little more is kept above and below.

- **The fold** of the open phone is in the middle of the display, and with the sizes above it is close to an edge between two squares. On its side it lies 1 point from the edge between the last two files, because [the bar is always at the right there](https://developer.apple.com/documentation/technologyoverviews/adjusting-bar-behavior-on-iphone-duo). Upright it lies 3.4 points from an edge between two ranks in practice, and 6.5 in a lesson, whose board is larger.
- **The controls beside a board** keep 280 points as long as the board has 0.55 of the width. That also holds in windows on an iPad that are at least 500 high. The board has 352 points in one that is 640 wide, 387 at 704 and 448 at 800, and the controls 216, 245 and 280. From 925 on, the board has up to 0.62 of the width. A lower window has a margin of 12 points on both sides.
- **The row of tools** gives its main button at least 124 points where it can. Restart and Solve get narrower for that, down to 64. Many iPhones are 320 points wide with Display Zoom, and have such a row too: upright, Restart and Solve have 74 points there instead of the usual 92, and the main button has 124. In a very small window all three are the same.
- **The words of the main button** shrink to 0.7 of their size to stay on one line. Where that would still cut them off, they take two lines, without the icon. The row does not get higher for it, so the board stays where it is.
- **Seeing it:** `simctl` shows the closed display. For the open one, `xcrun devicectl device appResize start --device <id> --preferred-size 951x669` puts the running app into a window of that size, on an iPhone simulator with iOS 27.2, and `simctl io <id> screenshot --display=Resizable` takes the picture. Its bar stays at the top. Only Device Hub, which comes with Xcode 27, opens and folds the phone itself.

### Sounds

Felt, Wood, Marimba and Plain are the four sets in `SoundSet`. The player chooses one in Settings, under "Sounds". `FeedbackSettings` keeps the choice on the device, next to the switches for sounds and haptics. It keeps nothing until the player chooses, so a new default would reach everybody who never did.

- **Files:** `DesignSystem/Feedback/Sounds` has one for each set and `FeedbackCue`, such as `felt-capture.caf`. A cue without a file is silent. The folder stays flat, because Xcode copies all its files into one place. They are uncompressed, mono, 44.1 kHz and 16 bit, so they start at once.
- **`SoundPlayer`** holds one set. It gets it ready when the app starts and when the choice changes, away from the main thread. What it is asked goes through one stream, so it happens in that order and does not wait for the screen. After a change, the new set sounds first, and the rest of it is made ready then.
- **The sample** after a choice is a move, a capture and a solved position, which begin within a second. It stops at the next choice, when a sound comes from the board, when sounds are switched off, and when the player starts to leave Settings or the app. `PresenceWatcher` tells when they start, because `onDisappear` only comes at the end of the transition.
- **The audio session** is `.ambient`: silent when the device is, and mixed with the player's music.

**Where they come from.** Everything is CC0 1.0, and the app's credits name it. We read the licences on 28 December 2026.

| Set | Move, capture, check | Solved, missed |
| --- | --- | --- |
| Felt | [chess pieces.wav](https://freesound.org/people/simone_ds/sounds/366065/) by simone_ds, softened | Vibraphone |
| Wood | The same recording | Wood block |
| Marimba | Marimba | Marimba |
| Plain | Interface Sounds by [Kenney](https://www.kenney.nl) | The same |

The instruments are from the [Versilian Community Sample Library](https://github.com/sgossner/VCSL) by Versilian Studios. `mobile/iosApp/Artwork/Sounds/make.py` makes the first three sets from the recordings, and has every source, cut and level. It gives each sound the loudness of the one in Plain.

### Liquid Glass

Only controls that float above content are glass: the move strip, the tool buttons and the result. Except for the sheet on a phone, they call `floatingSurface(_:in:)`, which decides in one place:

| | iOS 26 and later | iOS 17 to 25, or Reduce Transparency |
| --- | --- | --- |
| Control, result panel | Glass, tinted with the theme | Solid, with an edge and a shadow |
| Main action | Solid | Solid |

Since iOS 27 glass is lighter by itself, so controls take only a quarter of their tint there. They then look much like on iOS 26, and secondary text keeps a contrast of 4.5 to 1. Tests check a simple model of that glass, not the real one, so measure screenshots again when a tint, a secondary ink or the system's glass changes.

The sheet on a phone brings the system's glass, which takes no tint. `sheetOverGlass` lays the colour of the theme over it. Before iOS 26, and with Reduce Transparency, the sheet is solid.

What scrolls under the navigation bar fades out softly. iOS 26 does that by itself, but iOS 27 ends it with a hard line. `RootView` therefore asks for the fade once, with `softScrollEdges` on the navigation stack, which covers every screen in it. An app built with Xcode 26 asks for it only from iOS 27.2, because the request would leave its bar without a background on 27.0.

Glass that comes and goes inside a `FloatingGroup` grows out of its neighbour, unless it `appearsInPlace`. That and `FloatingGroup` do nothing before iOS 26. Cards, rows and the board are always solid.

## On the device

- The screen stays on while the player thinks. After ten minutes without a touch or a move, the device locks as usual.
- The tablebase request says nothing about the player. `PrivacyPolicy` describes what the app sends and keeps, so change the two together.
- Debug builds take launch arguments, such as `-position 0.0.3 -storage temporary -sound off`, `-lesson lucena` or `-approach 6.0`. `LaunchOptions` lists them. They can also play moves, ask for a hint and queue premoves: `Rehearsal` does that on the first practice screen as if the player had made them, and answers in the place of the engine as the arguments say. Such a run keeps nothing unless it is given a folder. So [the screenshots](release.md#the-screenshots) come out the same each time.

## Tests

`iosAppTests` covers view models, wording, layouts, palettes, sounds, the engine adapter and the bundled licences. It uses the real shared code, with storage of its own and a scripted engine. The tests of `SoundPlayer` have a silent stand-in for the files and the clock. [CI](ci.md) shows how to run it.
