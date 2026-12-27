# Content

Our own files that ship with the app:

- `lessons.json` holds the text and positions of the lessons. The [plan](../docs/plans/lessons.md) says what lessons are.
- `composers.json` says who composed the positions of the catalogue. See [Composers](#composers).

## Format of the lessons

- `groups`, in the order they are shown.
- `lessons`, in the order they are shown, group by group. `id` never changes. Names and places may.
  - `paragraphs`, two to four, and then `mistake`, which starts with "The typical mistake".
  - `positions`: whoever is to move in the `fen` is the player, and the `goal` is `win` or `draw`. `mateIn` is the number of moves to mate with best play. It is missing for draws, and where the tablebase has no value.
  - `line`: the main line from the first position, in standard notation. `note` can be empty.

## Checking the lessons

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

## Composers

`composers.json` has a line for each position of upstream's `endgamedatabase.json` whose composer we know, with the FEN as the key and the year if that is known too. The app refuses a FEN that is not in the catalogue.

**Where it comes from.** The positions were collected by D. Kofránek from the collection of M. Croitor, as [upstream's owner explains](https://github.com/supertorpe/chessendgametraining/issues/102). The names and years come from [that collection](https://github.com/mcroitor/endgame.md), which has no licence text. We take only these facts from it. To make the file again, download [the database](https://github.com/mcroitor/endgame.md/blob/main/database/endgame.20220115.sqlite) (20 MB) and give it to the script, which needs only Python 3:

```bash
python3 composers/make.py endgame.20220115.sqlite
```

The database also has tables about the users of its website. The script does not read them. Keep the file out of the repository.

**How positions are matched.** By the board and the side to move, also mirrored from left to right, and with the colours swapped. If several entries fit, the earliest counts. A missing name is better than a wrong one, so the script leaves out:

- a study that asks for something else than our position, such as a win where ours is a draw
- an entry that the collection marks as composed by somebody else before
- a year outside of the composer's life, and 1792, which stands for "unknown"
- a tournament, and a few names that are doubtful. `DOUBTFUL` in the script has the reasons.

Names are written as English readers know them. `SPELLING` in the script has every change.

**To correct a mistake,** change the line in `composers.json`. Then add the position to `BY_HAND` in `composers/make.py`, so that the script keeps the correction. The number of positions with a composer and with a year is in `PositionCatalogTest`.
