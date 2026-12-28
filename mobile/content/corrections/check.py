#!/usr/bin/env python3
"""Checks ../corrections.json: up to seven pieces against the Lichess tablebase, and larger positions against what
Stockfish found. The README in the folder above says how to run it, and what that proves."""
import collections
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

try:
    import chess
except ImportError:
    chess = None

HERE = os.path.dirname(os.path.abspath(__file__))
CATALOGUE = os.path.join(HERE, "..", "..", "..", "code", "src", "static", "endgamedatabase.json")
CORRECTIONS = os.path.join(HERE, "..", "corrections.json")
TABLEBASE = os.path.join(HERE, "tablebase-answers.jsonl")
ENGINE = os.path.join(HERE, "engine-answers.jsonl")

# Why a goal is wrong, by the goal and the result for the side to move, which is the player.
# A cursed win takes more than fifty moves without a capture or a pawn move, so it ends in a draw.
WRONG = {
    ("win", "draw"): "The goal is a win, but best play is a draw.",
    ("win", "cursed-win"): "The goal is a win, but the fifty-move rule makes it a draw.",
    ("win", "blessed-loss"): "The goal is a win, but best play is a draw.",
    ("win", "loss"): "The goal is a win, but the opponent wins.",
    ("draw", "loss"): "The goal is a draw, but the opponent wins.",
    ("draw", "win"): "The goal is a draw, but the player can win.",
}
# Why a position that is right has a line. This was tried with the app's engine, and nothing here checks it.
HARD_START = "The app's engine does not find the first move in time."
RIGHT = {("win", "win"), ("draw", "draw"), ("draw", "cursed-win"), ("draw", "blessed-loss")}

# The same result for the other side.
FOR_THE_OTHER = {
    "win": "loss", "loss": "win", "draw": "draw", "cursed-win": "blessed-loss", "blessed-loss": "cursed-win",
}

# How a result is known. Only the first is a proof.
PROVEN, CERTAIN, LIKELY = "proven by the tablebase", "certain", "very likely"
# How deep the engine has to have searched before a level score counts.
LEVEL_DEPTH = 80

last_request = 0.0


class Mistake(Exception):
    """Something in one of the files that does not fit."""


def ask(fen):
    """Lichess wants one request at a time, and a minute of silence when it says that it is too many."""
    global last_request
    url = "https://tablebase.lichess.org/standard?fen=" + urllib.parse.quote(fen)
    for _ in range(5):
        time.sleep(max(0.0, last_request + 1.05 - time.monotonic()))
        last_request = time.monotonic()
        try:
            with urllib.request.urlopen(url, timeout=30) as response:
                answer = json.load(response)
            return {"fen": fen, "category": answer["category"], "dtm": answer["dtm"]}
        except urllib.error.HTTPError as error:
            if error.code != 429:
                raise
            time.sleep(65)
        except (urllib.error.URLError, TimeoutError):
            time.sleep(5)
    raise SystemExit("Lichess does not answer")


def upstream_goals():
    """The goal of each position in upstream's file, by FEN and in our words."""
    with open(CATALOGUE, encoding="utf-8") as file:
        categories = json.load(file)["categories"]
    games = [game for category in categories for sub in category["subcategories"] for game in sub["games"]]
    return {game["fen"]: {"checkmate": "win", "draw": "draw"}[game["target"]] for game in games}


def lines(path):
    with open(path, encoding="utf-8") as file:
        return {line["fen"]: line for line in map(json.loads, file)}


def is_small(fen):
    return sum(map(str.isalpha, fen.split()[0])) <= 7


def expected(found, tablebase):
    """What Stockfish expects, and how sure that is. Where its line ends with seven pieces or fewer, the tablebase has to
    agree, and tells a win from one that takes too long."""
    fen, mate, score, depth = found["fen"], found.get("mate"), found.get("cp"), found.get("depth")
    if (mate is None) == (score is None):
        raise Mistake("the engine's answer needs either mate or cp")
    if not isinstance(depth, int):
        raise Mistake("the engine's answer has no depth")
    if mate is not None:
        result = "win" if mate > 0 else "loss"
    elif abs(score) >= 500:
        result = "win" if score > 0 else "loss"
    elif abs(score) < 100:
        if depth < LEVEL_DEPTH:
            raise Mistake(f"a level score needs a depth of {LEVEL_DEPTH}, and this one has {depth}")
        result = "draw"
    else:
        raise Mistake(f"the engine's score of {score} is not clear")
    # From about 200 pawns on, the score stands for a position in the engine's own endgame tables.
    sure = CERTAIN if mate is not None or abs(score) >= 19000 else LIKELY
    if found.get("sure") != sure:
        raise Mistake(f"the engine's answer is {sure}")

    if not found.get("line"):
        raise Mistake("the engine's answer has no line")
    if chess:
        board = chess.Board(fen)
        for move in found["line"].split():
            try:
                board.push_san(move)
            except ValueError:
                raise Mistake(f"the engine's line has {move}, which is not possible there") from None
        end = " ".join(board.fen().split()[:4]) + " 0 1"
        if found.get("end", end) != end or "end" not in found and not board.is_checkmate():
            raise Mistake(f"the engine's line ends in {end}")
    if "end" not in found:
        if mate is None:
            raise Mistake("the engine's line does not come down to seven pieces")
        return result, sure
    category = tablebase(found["end"])["category"]
    if found["end"].split()[1] != fen.split()[1]:
        category = FOR_THE_OTHER.get(category, category)
    if {"cursed-win": "draw", "blessed-loss": "draw"}.get(category, category) != result:
        raise Mistake(f"the engine expects a {result}, and at the end of its line the tablebase says {category}")
    return category, sure


def check(fen, goal, correction, result):
    """How the correction is known. `result` gives the result of a FEN, how that is known, and the moves to mate."""
    kinds = set(correction) - {"mateIn", "firstMove", "reason"}
    if "reason" not in correction or kinds not in ({"hide"}, {"goal"}, {"fen"}, set()) or (
        "hide" in kinds and len(correction) > 2 or not kinds and set(correction) != {"firstMove", "reason"}
    ):
        raise Mistake(f"it has the fields {', '.join(correction)}")
    found, known, mate_in = result(fen)
    if not kinds:
        if (goal, found) not in RIGHT:
            raise Mistake(f"the goal is a {goal}, and the result is {found}")
        if correction["reason"] != HARD_START:
            raise Mistake(f"the reason should be: {HARD_START}")
        return known
    if (goal, found) not in WRONG:
        raise Mistake(f"the goal is a {goal}, and the result is {found}")
    reason = WRONG[goal, found]
    if "hide" in correction:
        if correction["hide"] is not True:
            raise Mistake("hide can only be true")
        if (goal, found) == ("draw", "win"):
            raise Mistake("the player can win, so there is no need to hide it")
    else:
        if "fen" in correction:
            # The app checks that only the square is new, and that a pawn can have come past it.
            square, side = correction["fen"].split()[3], fen.split()[1]
            player, step = ("White", "75") if side == "w" else ("Black", "24")
            reason = (
                f"{player} {goal}s only by taking en passant, right after "
                f"{square[0]}{step[0]}-{square[0]}{step[1]}."
            )
            found, known_now, mate_in = result(correction["fen"])
            known = max(known, known_now, key=[PROVEN, CERTAIN, LIKELY].index)
        goal = correction.get("goal", goal)
        if (goal, found) not in RIGHT:
            raise Mistake(f"the corrected goal is a {goal}, and the result is {found}")
        if correction.get("mateIn") != (mate_in if goal == "win" else None):
            raise Mistake(f"mateIn should be {mate_in if goal == 'win' else None}")
    if correction["reason"] != reason:
        raise Mistake(f"the reason should be: {reason}")
    return known


def check_first_move(correction, found):
    """The line that Stockfish expects has to begin with the stored move."""
    if found is None:
        raise Mistake("a first move needs an answer of the engine")
    if found["line"].split()[0] != correction["firstMove"]:
        raise Mistake(f"the engine starts with {found['line'].split()[0]}, and not with {correction['firstMove']}")


def search(goals, corrections):
    """Asks about every other position that the tablebase covers."""
    fens = [fen for fen in goals if fen not in corrections and is_small(fen)]
    print(f"Asking about {len(fens)} more positions, about one a second")
    missing = []
    for number, fen in enumerate(fens, 1):
        pair = goals[fen], ask(fen)["category"]
        if pair not in RIGHT:
            missing.append(fen)
            print(f"{fen}: {WRONG.get(pair, 'the tablebase does not know, look at it by hand')}", flush=True)
        if number % 100 == 0:
            print(f"{number} done", flush=True)
    return missing


def main():
    offline, everything = "--offline" in sys.argv, "--all" in sys.argv
    goals, engine, used = upstream_goals(), lines(ENGINE), {}
    stored = lines(TABLEBASE) if offline else {}
    with open(CORRECTIONS, encoding="utf-8") as file:
        corrections = json.load(file)["corrections"]

    def tablebase(fen):
        if fen not in used:
            if offline and fen not in stored:
                raise SystemExit(f"No stored answer for {fen}. Run it without --offline.")
            used[fen] = stored[fen] if offline else ask(fen)
        return used[fen]

    def result(fen):
        if is_small(fen):
            answer = tablebase(fen)
            # The tablebase counts half-moves, and only where it knows the distance.
            return answer["category"], PROVEN, (answer["dtm"] + 1) // 2 if answer["dtm"] else None
        if fen not in engine:
            raise Mistake("more than seven pieces, and no answer of the engine")
        return *expected(engine[fen], tablebase), None

    problems, known, first_moves = [], collections.Counter(), 0
    for fen, correction in corrections.items():
        try:
            if fen not in goals:
                raise Mistake("not in the catalogue")
            how = check(fen, goals[fen], correction, result)
            if "firstMove" in correction:
                check_first_move(correction, engine.get(correction.get("fen", fen)))
                first_moves += 1
            if set(correction) != {"firstMove", "reason"}:
                known[how] += 1
        except Mistake as mistake:
            problems.append(f"{fen}: {mistake}")
    needed = {fen for entry in corrections.items() for fen in (entry[0], entry[1].get("fen")) if fen}
    problems += [f"{fen}: an answer of the engine that no correction needs" for fen in engine.keys() - needed]
    if problems:
        raise SystemExit("\n".join(problems))
    if not offline:
        with open(TABLEBASE, "w", encoding="utf-8") as file:
            file.writelines(json.dumps(line) + "\n" for line in used.values())

    kinds = collections.Counter(kind for c in corrections.values() for kind in ("hide", "goal", "fen") if kind in c)
    print(f"{sum(kinds.values())} corrections: {kinds['hide']} hidden, {kinds['goal']} with another goal, "
          f"{kinds['fen']} with an en passant square")
    print(f"{known[PROVEN]} are proven by the tablebase")
    print(f"{known[CERTAIN] + known[LIKELY]} are Stockfish's judgement: {known[CERTAIN]} certain, {known[LIKELY]} very likely")
    print(f"{first_moves} positions have a first move, which Stockfish starts with too")
    if not chess:
        print("Stockfish's lines were not played through, because python-chess is missing")
    if everything and search(goals, corrections):
        sys.exit(1)


if __name__ == "__main__":
    main()
