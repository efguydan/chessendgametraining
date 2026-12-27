# Content

Our own files that ship with the app:

- `lessons.json` holds the text and positions of the lessons. The [plan](../docs/plans/lessons.md) says what lessons are.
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

## Checking the lessons

Run `check/check.py` after every change. It needs Python 3 and [python-chess](https://python-chess.readthedocs.io).

```bash
cd mobile/content/check
python3 -m venv .venv && .venv/bin/pip install -r ../requirements.txt
.venv/bin/python check.py --offline
```

It ends with "ALL CHECKS PASSED", or with a list of problems.

### What it proves

With the answers of the Lichess tablebase:

- The goal of every position and its `mateIn`. Two positions have eight pieces, too many for the tablebase. There a search proves the win down to seven.
- In the main lines, every move of the player keeps the result.
- Sentences quoted in `claims.json` with a check. The check proves a statement about positions and moves. That it says the same as the sentence was decided by hand.
- The moves that a hint points to keep the result. Which moves those are was decided by hand too.

Without the tablebase:

- The marks agree with the position at each of their steps. An area is the square of the pawn, what a rook holds of its rank or file, or whatever else the lesson speaks of. A piece can go where an arrow leads, and `spoken` or the note on that step names where it ends. In "The square of the pawn", the arrow shows exactly when the king can step in.
- The squares, ranks and files in `spoken` are the marked ones, and pieces stand where it puts them. An entry without `spoken` has a note at each of its steps.

`MARKED` in `check.py` says for each lesson what its area or squares must be. A lesson whose marks show something new needs a new rule there.

### What it does not prove

Most sentences explain, advise or tell history, and no check covers them. They were read by hand, and so were the titles, the wording of the hints and the rest of `spoken`. That an arrow is the one worth showing was decided by hand too. Claims of the kind `fact` or `advice` belong here: a `fact` names where a statement comes from, and an `advice` only says that somebody read it. `--manual` lists all of it but `spoken`. After changing a text, read what the list says about it.

### More

- Without `--offline` it asks Lichess for positions that are not in the cache yet, about one a second.
- `-v` shows every position with the moves that keep its result.
- `--manual` lists everything that no check covers: sentences, notes, titles and hints, each hint with the moves it is taken to mean.

| File | What it holds |
| --- | --- |
| `claims.json` | Quotes from the text, each with its check, and the moves each hint points to. A changed sentence needs a changed quote. It also has a line for each position where many moves keep the result, to show that careless play fails. |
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

`corrections.json` has a line for each position of upstream's `endgamedatabase.json` that is wrong, with its FEN there as the key. We never edit upstream's file. The app applies the corrections when it loads the catalogue, so every list, count and random pick has the corrected positions only.

A line has a short `reason`, and one of these:

- `"hide": true` leaves the position out, because its goal cannot be reached against best play. Only two are hidden [for another reason](#more-than-seven-pieces).
- `"goal"` replaces the goal, with `win` or `draw`.
- `"fen"` adds the square for en passant, where a study needs it and upstream's FEN leaves it out. Nothing else may change. From this square the app knows the step before, and shows it at the start.

`mateIn` can follow a new goal or FEN, and means the same as in the lessons. Upstream's own number is dropped.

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
- 8 draws can be won. 6 of them are wins now, and 2 are hidden, because the app can give a bad hint there.
- 2 wins need en passant: `8/8/p6p/PpkP3P/2Pp4/8/2K5/8 w - - 0 1` on b6, and `6nk/2p4p/3B1P1P/5KpP/8/8/8/8 w - - 0 1` on g6.

**The search.** In December 2026 Stockfish 19, with its standard network and not the small one of the app, searched each position for 12 million nodes. What was not clear then, or did not fit the goal, it searched again with endgame tables of up to five pieces, for up to 150 million nodes. What was still open or in doubt got up to 750 million. We followed the line it expects down to seven pieces, and asked the Lichess tablebase about the position there.

- **Certain** is a forced mate, or a score that stands for a position in the endgame tables. That is so for 21 of the 79.
- **Very likely** is a score of at least five pawns for one side, or a level one, which is less than a pawn, at a depth of 80 or more. That is so for the other 58.

**How far to trust a level score.** We gave the same search 204 studies with seven pieces that the tablebase says are won. It called none of them level. The lowest score was 1.5 pawns for the side that wins.

**What the app itself can miss.** Its engine is weaker than this search, and what it sees also depends on what it has searched before. In the ten larger positions that can be won and that upstream has as draws or without en passant, we tried the hint at every strength and Solve at Quick and Strong, without a connection. Seven are fine.

Two are **hidden for this reason,** because a player who takes the hint can lose the win. Both ask for a draw upstream. They can come back as wins once the app's hints are good enough:

- `8/2p3p1/5pp1/P1kP3P/8/5K2/P7/8 w - - 0 1`: White wins with h6, gxh6 and then a4. The app suggests a6 at every strength, and that only draws: the standard engine has it level at a depth of 104.
- `8/7r/R5p1/6p1/5pPk/5P1p/5P1K/8 w - - 0 1` is a mate in 5, starting with Ra8. An engine that has just started finds it at Strong and Deepest. After other positions, its hints can go back and forth without an end at any strength, Solve can end in a draw, and sometimes the hint is Rxg6, which only draws.

One stays as a win: in `7N/7p/p3P3/8/1P5k/8/6K1/3b4 w - - 0 1` only Quick goes wrong, with Nf7, which draws. Strong and Deepest find b5.

The other larger positions have not been tried like this. [The plan](../docs/plans/ios-app.md#after-002) has it for after version 0.0.2.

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

### Checking them

Run the script after every change, and after merging changes to upstream's file. It needs only Python 3:

```bash
python3 corrections/check.py --offline
```

- **Up to seven pieces** it proves each correction with the answers of the tablebase in `corrections/tablebase-answers.jsonl`: that the goal was wrong, that the new one is right, and that `mateIn` and the reason fit.
- **With more pieces** it can only compare a correction with what Stockfish found, in `corrections/engine-answers.jsonl`. That file has the score from the player's side, as `cp` in hundredths of a pawn or as moves to `mate`, the depth, how sure it is, and the line that Stockfish expects. Where the line comes down to seven pieces, the tablebase has to agree about the position at its `end`. That is a good sign, and no proof. The search itself is not in this repository.

At the end it says how many corrections are proven, and how many are not. With [python-chess](https://python-chess.readthedocs.io), it also plays through Stockfish's lines. CI runs it that way. That a hint of the app is bad was tried by hand, and no check covers it.

Without `--offline` the script asks Lichess again, about one position a second, and writes the answers of the tablebase. With `--all` it goes on to every other position of up to seven pieces, to find what is missing here. That takes about an hour. It also names the two positions with castling, which it cannot check.
