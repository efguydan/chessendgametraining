# Content

Our own files that ship with the app:

- `lessons.json` holds the text and positions of the lessons. The [plan](../docs/plans/lessons.md) says what lessons are.
- `approaches.json` says how to approach the positions of a subcategory. See [Approaches](#approaches).
- `composers.json` says who composed the positions of the catalogue. See [Composers](#composers).
- `corrections.json` hides the positions of the catalogue that cannot be solved, and corrects some others. See [Corrections](#corrections).

## Format of the lessons

- `groups`, in the order they are shown.
- `lessons`, in the order they are shown, group by group. `id` never changes. Names and places may.
  - `paragraphs`, two to four, and then `mistake`, which starts with "The typical mistake".
  - `positions`: whoever is to move in the `fen` is the player, and the `goal` is `win` or `draw`. `mateIn` is the number of moves to mate with best play. It is missing for draws, and where the tablebase has no value.
  - `line`: the main line from the first position, in standard notation. `note` can be empty.
  - `marks`: what to draw on the board of the main line, one entry on each line of the file. Empty when the lesson needs none.

### Marks

```json
{"from": 3, "to": 8, "area": "a4 h4", "arrows": ["c7 b6 c6 b5"], "spoken": "The white rook holds the fourth rank. The king's way: c7, b6, c6, b5."}
```

- `from` and `to` are the first and the last step with these marks. Step 0 is the start, step 1 comes after the first move of `line`. After adding or removing a move, move them too.
- `area`: two opposite corners of a part of the board.
- `squares`: single squares.
- `arrows`: each is a way from square to square, with at least two of them.
- `spoken`: what VoiceOver adds to the board. Leave it out when the note on that step says the same.

An entry has one or two of `area`, `squares` and `arrows`, never all three. Entries follow the line and do not overlap.

## Approaches

`approaches.json` has something to say about 32 of the catalogue's 132 subcategories. The app shows nothing for the others. It is a file of its own because it needs both the catalogue and the lessons, and they do not need it.

- `shortLessons`, texts of our own. One text can serve several subcategories.
  - `id` is for the check. No classic lesson may have the same.
  - `goal`, a `plan` of three steps, and `mistake`, which starts with "The typical mistake is". Not counting "The typical mistake", they have at most 100 words together.
  - `questions` take the place of `plan` when the text is a checklist. Each has a `text`, and the classic `lessons` that answer it.
  - `example`: whoever is to move in the `fen` has the `goal`. `line` and `marks` are written as in the lessons, and there is nothing to say at the start, so marks on step 0 always need `spoken`. A line has at most 11 half-moves. The position is not one that the app has already, not even mirrored or turned.
  - `classicLessons`: `lessons` to read on, with a `note` on what they help with. Most have none.
- `classicLessons`: the subcategories that need no text, because classic `lessons` cover them. A `note` says where they help only in part.

**Subcategories** go by the names in upstream's file, which has no ids, below the name of their category: `{"Queen": ["Queen vs Bishop", "Queen vs Knight"]}`. None is there twice. When an upstream merge renames or removes one, the shared tests and the check fail, and an app built from it would not start. Then change the name here.

## Checking the lessons

Run `check/check.py` after every change to the lessons or the approaches, and after merging changes to upstream's files. It needs Python 3 and [python-chess](https://python-chess.readthedocs.io).

```bash
cd mobile/content/check
python3 -m venv .venv && .venv/bin/pip install -r ../requirements.txt
.venv/bin/python check.py --offline
```

It ends with "ALL CHECKS PASSED", or with a list of problems. With `--offline` it stops at the first position that is not in the cache yet, and prints only that one. After adding positions, run it once without `--offline` and commit the cache.

CI runs it on every pull request that changes something it reads. A note in each lesson, classic or short, tells the player that the moves are checked by the engine, and that the explanations are written with AI and may be wrong. This check keeps the first part true.

### What it proves

With the answers of the Lichess tablebase:

- The goal of every position and its `mateIn`. Two positions have eight pieces, too many for the tablebase. There a search proves the win down to seven.
- In the main lines, every move of the player keeps the result. With eight pieces, the same search proves it.
- Sentences quoted in `claims.json` with a check. The check proves a statement about positions and moves. That it says the same as the sentence was decided by hand.
- The moves that a hint points to keep the result. Which moves those are was decided by hand too.
- In the examples of the short lessons, the goal, the player's moves and the quoted sentences, as above. Every sentence of a note there that names a move or a square needs a check.

Without the tablebase:

- The marks agree with the position at each of their steps. An area is the square of the pawn, what a rook holds of its rank or file, or whatever else the lesson speaks of. A piece can go where an arrow leads, and `spoken` or the note on that step names where it ends. In a short lesson a move in the note is enough, such as Qf2 for f2. In "The square of the pawn", the arrow shows exactly when the king can step in.
- The squares, ranks and files in `spoken` are the marked ones, and pieces stand where it puts them. An entry without `spoken` has a note at each of its steps.
- Every subcategory in `approaches.json` is in upstream's file, and every lesson in `lessons.json`. The texts keep to their form and length, and no example is in the catalogue, among the mate puzzles or in a lesson. For this it compares all their forms: with the colours swapped, mirrored, and without pawns also turned.

`MARKED` in `check.py` says for each lesson what its area or squares must be. A lesson whose marks show something new needs a new rule there.

### What the engine says

Players know Stockfish as the engine of the app, so the note needs its judgement too, and not only the tablebase's. The script wants one for every good move: the player's moves in the main lines and the examples, the moves behind the hints, and the moves in the claims that keep a win or a draw. Moves that end the game need none.

**The rule:** after the move, a win is still a mate or a score of at least five pawns, and a draw is a level score, less than one pawn. A move without an answer fails the check, and so do an answer that does not fit and one that no lesson needs.

**The answers** are in `engine-answers.jsonl`, with the score for the side that plays the move, as `cp` in hundredths of a pawn or as moves to `mate`, and the depth. In December 2026 Stockfish 19 judged 379 moves, with its standard network and without endgame tables. It searched 20 million positions for each, ten times as many for five wins that were not clear yet, and a hundred times as many for one of these.

**The wrong bishop** is the exception. Stockfish does not see that this bishop cannot win, and gives the attacker 1.2 to 1.5 pawns in five of these draws, also after 2 billion positions. There a draw may have a score of up to two pawns. The tablebase proves all five.

**To ask again** after adding or changing a move, give the script a Stockfish. It asks only about moves without an answer, and adds the answers to the file. Delete the lines that no lesson needs any more.

```bash
.venv/bin/python check.py --offline --stockfish /path/to/stockfish
```

### What it does not prove

Most sentences explain, advise or tell history, and no check covers them. They were read by hand, and so were the titles, the wording of the hints and the rest of `spoken`. That an arrow is the one worth showing was decided by hand too. Claims of the kind `fact` or `advice` belong here: a `fact` names where a statement comes from, and an `advice` only says that somebody read it. `--manual` lists all of it but `spoken`. After changing a text, read what the list says about it.

A claim about a note is not tied to the step of that note. When a note moves to another step, or its claim has the position of another one, nothing complains.

For the short lessons that is most of the plans: whether they are good advice, and whether a mistake is typical. Some of their sentences say "usually" or "mostly". Their `fact` has the numbers, which programs counted in December 2026 that are not in this repository.

### More

- Without `--offline` it asks Lichess for positions that are not in the cache yet, about one a second.
- `-v` shows every position with the moves that keep its result.
- `--manual` lists everything that no check covers: sentences, notes, titles and hints, each hint with the moves it is taken to mean.

| File | What it holds |
| --- | --- |
| `claims.json` | Quotes from the text, each with its check, and the moves each hint points to. A changed sentence needs a changed quote. It also has a line for each position where many moves keep the result, to show that careless play fails. |
| `engine-answers.jsonl` | What Stockfish says about each good move, one on each line |
| `longest.json` | The longest wins of three endings, from [syzygy-tables.info](https://syzygy-tables.info) |
| `tablebase-cache.jsonl` | The answers of the tablebase, one position on each line |

## Composers

`composers.json` has a line for each position of upstream's `endgamedatabase.json` whose composer we know, with the FEN as the key and the year if that is known too. The app refuses a FEN that is not in that file.

**Where it comes from.** Many of the catalogue's positions come from [the collection of M. Croitor](https://github.com/mcroitor/endgame.md). According to [upstream's owner](https://github.com/supertorpe/chessendgametraining/issues/102), D. Kofránek collected positions there and sorted them for training. The names and years come from the collection as it is published today. It has 2,263 of our 3,571 positions, and no licence text. We take only these facts from it. To make the file again, download [the database](https://github.com/mcroitor/endgame.md/blob/main/database/endgame.20220115.sqlite) (20 MB) and give it to the script, which needs only Python 3:

```bash
python3 composers/make.py endgame.20220115.sqlite
```

The database also has tables about the users of its website. The script does not read them, and Git ignores the file in this folder. Delete it afterwards.

**How positions are matched.** By the board and the side to move, also mirrored from left to right, and with the colours swapped. If several entries fit, the earliest counts. A missing name is better than a wrong one, so the script leaves out:

- a study that asks for something else than our position, such as a win where ours is a draw. What counts is the goal after the [corrections](#corrections).
- an entry that the collection marks as composed by somebody else before
- theory: entries that the collection marks as such, and examples from textbooks
- positions with three pieces or fewer, a rook against a knight, and the win of a knight against a rook's pawn, which were known long before
- a year outside of the composer's life or marked as posthumous, and 1792, which stands for "unknown"
- a tournament, and a few names that are doubtful. `DOUBTFUL` and `BY_HAND` in the script have the reasons.

An independent review compared 752 of the names with a second public source. What turned out to be wrong is corrected in `BY_HAND` and `SPELLING`.

Names are written as English readers know them, and two of one name as "V. and M. Platov". `SPELLING` in the script has every change.

**To correct a mistake,** change the line in `composers.json`. Then add the position to `BY_HAND` in `composers/make.py`, so that the script keeps the correction. The number of positions with a composer and with a year is in `PositionCatalogTest`.

## Corrections

`corrections.json` has a line for each position of upstream's `endgamedatabase.json` that is wrong, or that needs a stored first move, with its FEN there as the key. We never edit upstream's file. The app applies the corrections when it loads the catalogue, so every list, count and random pick has the corrected positions only.

A line has a short `reason`, and one of these:

- `"hide": true` leaves the position out, because its goal cannot be reached against best play.
- `"goal"` replaces the goal, with `win` or `draw`.
- `"fen"` adds the square for en passant, where a study needs it and upstream's FEN leaves it out. Nothing else may change. From this square the app knows the step before, and shows it at the start.

`mateIn` can follow a new goal or FEN, and means the same as in the lessons. Upstream's own number is dropped.

`"firstMove"` is the move that a hint and solving start with, in standard notation, because the app's engine [does not find it in time](#how-good-the-hints-are). It can stand alone, or follow a new goal or FEN.

The app refuses a FEN that is not in upstream's file, and a goal that upstream has already. It also refuses an en passant square that no pawn can have come past: the two squares behind the pawn have to be empty, and before its step the player's king cannot have been in check. When upstream corrects a position, delete its line here.

A position names a composer only if their study asks for the corrected goal. `composers/make.py` sees to that, so run it after changing a goal, or change `composers.json` by hand.

**Once players have the app,** a change of a goal needs more than a line here. Results are kept by FEN and do not say what the goal was, so a draw from before counts as a win. [Persistence](../docs/architecture/persistence.md#progress) says what to do first.

### Up to seven pieces

The player always has the side to move, and the opponent plays perfectly. In December 2026 we compared all 2,904 positions of up to seven pieces with the Lichess tablebase:

- 34 wins cannot be won. In 23 best play is a draw, in 5 the opponent wins, and in 6 the win takes so long that the fifty-move rule makes it a draw.
- 10 draws cannot be held.
- 3 draws can be won, so they are wins now.

One of the 34, `8/8/4k2K/6pP/5Pp1/8/8/8 w - - 0 1`, would be a win if White could take en passant on g6. But g7-g5 cannot have been the last move: on g7 the pawn would have given check, with Black to move.

The tablebase does not cover castling, so it says nothing about two positions. White wins both: `4k2r/5R1p/4K3/7p/8/8/8/8 w k - 0 1` with Re7+, and `1N2k2r/8/3R1Kb1/8/8/8/8/8 w k - 0 1` with Nc6. We played both on until Black could no longer castle, and then asked the tablebase.

### More than seven pieces

The tablebase does not cover the other 667 positions. **What we corrected there is Stockfish's judgement, and not proven:**

- 48 wins cannot be won. In 33 best play is a draw, in 5 the opponent wins, and in 10 the fifty-move rule makes it a draw.
- 21 draws cannot be held.
- 8 draws can be won, so they are wins now.
- 2 wins need en passant: `8/8/p6p/PpkP3P/2Pp4/8/2K5/8 w - - 0 1` on b6, and `6nk/2p4p/3B1P1P/5KpP/8/8/8/8 w - - 0 1` on g6.

**The search.** In December 2026 Stockfish 19, with its standard network and not the small one of the app, searched each position for 12 million nodes. What was not clear then, or did not fit the goal, it searched again with endgame tables of up to five pieces, for up to 150 million nodes. What was still open or in doubt got up to 750 million. We followed the line it expects down to seven pieces, and asked the Lichess tablebase about the position there.

- **Certain** is a forced mate, or a score that stands for a position in the endgame tables. That is so for 21 of the 79.
- **Very likely** is a score of at least five pawns for one side, or a level one, which is less than a pawn, at a depth of 80 or more. That is so for the other 58.

**How far to trust a level score.** We gave the same search 204 studies with seven pieces that the tablebase says are won. It called none of them level. The lowest score was 1.5 pawns for the side that wins.

**What stays.** The search did not settle 15 positions, so they are as upstream has them. The other 573 fit their goal. A draw that looked level at once was not searched to a depth of 80.

Eight wins are probably draws. Their score is level, but the line that Stockfish expects does not come down to seven pieces:

- `7k/2p1p3/4p3/1P2P3/4P2p/7P/1K6/8 w - - 0 1`
- `8/3pB1p1/6Pk/5P1P/1p6/2b5/P2pK3/8 w - - 0 1`
- `2nk4/8/2P3p1/1P6/6K1/7p/7B/8 w - - 0 1`
- `4k3/p1Kp2p1/P2R4/2P3P1/8/r3p3/P7/8 w - - 0 1`
- `1R6/8/3r2p1/P5Pk/2pr4/5RPK/8/8 w - - 0 1`
- `1B6/8/P3N3/3K4/k1p5/r1p5/8/8 w - - 0 1`
- `8/8/3K1p2/r2P1p2/4k3/B7/B7/8 w - - 0 1`
- `q7/7R/k7/1p6/1p6/1P2B3/7K/8 w - - 0 1`

Two draws may be lost:

- `2k5/1p6/p7/P1PP1K2/3b4/2p5/8/4B3 w - - 0 1`, at -2.77 pawns
- `7k/3p4/5p1q/5P2/Q7/3P4/p1K5/8 w - - 0 1`, at -3.76

Five are probably right, but their score is neither level nor five pawns:

- `8/8/pBk2p2/P3b3/4K3/8/1P2B3/1n6 w - - 0 1`, a win at +4.50
- `8/8/5B1p/3r1p2/5k2/P7/5P2/3B3K w - - 0 1`, a win at +4.49
- `8/1N6/P7/4p3/b5k1/5p2/2P2K1b/5B2 w - - 0 1`, a win at +3.64
- `2N5/1p6/4b3/1k4n1/8/8/1P1B4/5K2 b - - 0 1`, a draw at +1.38
- `2R5/7k/8/P7/p7/1p6/6KP/1r6 w - - 0 1`, a draw at -1.75

### How good the hints are

With seven pieces or fewer and a connection, hints come from the tablebase. Otherwise the app's own engine finds them, with its small network and little time. In December 2026 we measured how often it goes wrong, and changed [how long it searches](../docs/architecture/shared-logic.md#how-long-the-engine-searches).

**First hints.** For each position we asked for a hint at the start, with an engine that had not searched anything yet. Moves of larger positions were judged by the full Stockfish, with 15 to 60 million nodes, or by the search above. The 15 positions that it did not settle are left out.

| First hints that give the goal away | Quick | Strong | Deepest | Now, at any strength |
| --- | --- | --- | --- | --- |
| 583 positions with more than seven pieces | 111 | 45 | 17 | 0 |
| 2,856 smaller ones, without a connection | 228 | 55 | not measured | 23 |
| 320 mate puzzles in 3 to 10 moves, drawn at random, without a connection | 95 | 51 | 17 | 6 |
| All 660 mate puzzles in 3 to 10 moves with six or seven pieces, with a connection | 135 | 70 | 22 | 2 |

- **Larger positions:** the 0 counts the 12 stored first moves. Without them, 9 hints would still be wrong, and 1 is not clear.
- **Mate puzzles:** a hint is wrong when the mate comes too late after it. The tablebase does not prevent that. It says which moves win, but with six or seven pieces often not how soon.

An engine that had searched other positions before was wrong about as often, but in other positions. At Strong, 6 to 10 hints were wrong only then, and 7 to 9 only without. Now the engine forgets other positions first.

**Whole games.** The player takes every hint until the game is over, and the opponent replies at the strength in Settings. Before the change, solving was the same game.

| Games in larger positions that miss the goal | Before | Now |
| --- | --- | --- |
| Quick, 583 positions, without a connection | 175 | 7 |
| Strong, 583 positions, without a connection | 66 | 7 |
| Deepest, 62 positions, without a connection | 19 | 4 |
| Quick, with the tablebase from seven pieces on | 162 | 4 |
| Strong, with the tablebase from seven pieces on | 61 | 5 |

At Deepest a game takes long, so we tried only the 17 positions with a bad first hint, 5 that still go wrong at another strength, and 40 at random. All 40 were right before and after.

**What is left.** In these positions the first hint is right, but a later one can give the goal away, because the way to it is long:

- also with a connection. These five stay in the app, because the player can still solve them:
  - `3b3k/1B4p1/1P1p2P1/4P3/8/3p4/8/2K5 w - - 0 1`
  - `8/p7/k7/1pP2B2/1P1B4/8/8/2n1K2b w - - 0 1`
  - `8/6K1/8/4B2B/8/p4P2/rp6/k7 w - - 0 1`
  - `8/5K2/8/4B2B/8/p5P1/rp6/k7 w - - 0 1`
  - `8/p7/1P1nk3/5n2/b7/3Q4/K1p5/8 w - - 0 1`
- only without one, because the tablebase takes over in time:
  - `b7/K1k5/2P5/1B4p1/1P5p/5p1p/5P1P/8 w - - 0 1`, a draw that is still not over after 200 moves
  - `8/8/8/1p2k2r/5R2/pP6/3K3P/8 w - - 0 1`
  - `8/2R5/K2RP3/8/k7/1r2P3/1p6/1r6 w - - 0 1`
  - `7N/1N5p/2P2p2/8/3k2P1/4r3/K7/8 w - - 0 1`

Searching for up to 8 seconds at every move, also when the goal seems out of reach, helped in only one of the nine.

**Why it works.** Most of the bad hints came with a score that did not fit: level in a position that is won. More time helped in nearly all of them. When a search ends with a score that fits, its move can be trusted: 1 of 559 was wrong in larger positions, and 3 of 2,670 in smaller ones.

**First moves.** `corrections.json` has the first move of 12 positions. In 10 the engine did not find it in 8 seconds on the slowest iPhone, and in 2 it needed most of that time. One more needs 7 seconds there, and has no stored move because Stockfish's line never comes down to seven pieces: `2k4r/Kp5P/1R1R3P/8/8/7r/1p6/8 w - - 0 1`.

**Time.** On the slowest iPhone that runs the app, half of the first hints in larger positions should take less than 0.6 seconds, 9 of 10 less than 3, and one in 30 nearly the whole 8. Over whole games, 97 of 100 take at most 2 seconds. New iPhones are about three times as fast. This is worked out from the number of positions searched, on a Mac with an M5 Pro, and nobody has timed it on a phone.

The program that measured this is not in the repository. It uses the app's engine and network with the same limits, and counts nodes instead of time, so that the result does not depend on how busy the Mac is.

### Checking them

Run the script after every change, and after merging changes to upstream's file. It needs only Python 3:

```bash
python3 corrections/check.py --offline
```

- **A first move** has to be the one that Stockfish starts with.
- **Up to seven pieces** it proves each correction with the answers of the tablebase in `corrections/tablebase-answers.jsonl`: that the goal was wrong, that the new one is right, and that `mateIn` and the reason fit.
- **With more pieces** it can only compare a correction with what Stockfish found, in `corrections/engine-answers.jsonl`. That file has the score from the player's side, as `cp` in hundredths of a pawn or as moves to `mate`, the depth, how sure it is, and the line that Stockfish expects. Where the line comes down to seven pieces, the tablebase has to agree about the position at its `end`. That is a good sign, and no proof. The search itself is not in this repository.

At the end it says how many corrections are proven, and how many are not. With [python-chess](https://python-chess.readthedocs.io), it also plays through Stockfish's lines. CI runs it that way. That the app's engine needs a first move was measured outside this repository, and no check covers it.

Without `--offline` the script asks Lichess again, about one position a second, and writes the answers of the tablebase. With `--all` it goes on to every other position of up to seven pieces, to find what is missing here. That takes about an hour. It also names the two positions with castling, which it cannot check.
