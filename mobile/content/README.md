# Lessons

`lessons.json` holds the text and positions of the lessons, and ships with the app. The [plan](../docs/plans/lessons.md) says what lessons are.

## Format

- `groups`, in the order they are shown.
- `lessons`, in the order they are shown, group by group. `id` never changes. Names and places may.
  - `paragraphs`, two to four, and then `mistake`, which starts with "The typical mistake".
  - `positions`: whoever is to move in the `fen` is the player, and the `goal` is `win` or `draw`. `mateIn` is the number of moves to mate with best play. It is missing for draws, and where the tablebase has no value.
  - `line`: the main line from the first position, in standard notation. `note` can be empty.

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

### What it does not prove

Most sentences explain, advise or tell history, and no check covers them. They were read by hand, and so were the titles and the wording of the hints. Claims of the kind `fact` or `advice` belong here: a `fact` names where a statement comes from, and an `advice` only says that somebody read it. `--manual` lists all of it. After changing a text, read what the list says about it.

### More

- Without `--offline` it asks Lichess for positions that are not in the cache yet, about one a second.
- `-v` shows every position with the moves that keep its result.
- `--manual` lists everything that no check covers: sentences, notes, titles and hints, each hint with the moves it is taken to mean.

| File | What it holds |
| --- | --- |
| `claims.json` | Quotes from the text, each with its check, and the moves each hint points to. A changed sentence needs a changed quote. It also has a line for each position where many moves keep the result, to show that careless play fails. |
| `longest.json` | The longest wins of three endings, from [syzygy-tables.info](https://syzygy-tables.info) |
| `tablebase-cache.jsonl` | The answers of the tablebase, one position on each line |
