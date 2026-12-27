# Lessons

`lessons.json` holds the text and positions of the lessons, and ships with the app. The [plan](../docs/plans/lessons.md) says what lessons are.

## Format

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

## Checking

Run `check/check.py` after every change. It needs Python 3 and [python-chess](https://python-chess.readthedocs.io).

```bash
cd mobile/content/check
python3 -m venv .venv && .venv/bin/pip install chess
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
