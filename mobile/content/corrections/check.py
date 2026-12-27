#!/usr/bin/env python3
"""Checks ../corrections.json against the Lichess tablebase. The README in the folder above says how to run it."""
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
CATALOGUE = os.path.join(HERE, "..", "..", "..", "code", "src", "static", "endgamedatabase.json")
CORRECTIONS = os.path.join(HERE, "..", "corrections.json")
ANSWERS = os.path.join(HERE, "tablebase-answers.jsonl")

# Why a goal is wrong, by the goal and the tablebase's result for the side to move, which is the player.
# A cursed win takes more than fifty moves without a capture or a pawn move, so it ends in a draw.
WRONG = {
    ("win", "draw"): "The goal is a win, but best play is a draw.",
    ("win", "cursed-win"): "The goal is a win, but the fifty-move rule makes it a draw.",
    ("win", "blessed-loss"): "The goal is a win, but best play is a draw.",
    ("win", "loss"): "The goal is a win, but the opponent wins.",
    ("draw", "loss"): "The goal is a draw, but the opponent wins.",
    ("draw", "win"): "The goal is a draw, but the player can win.",
}
RIGHT = {("win", "win"), ("draw", "draw"), ("draw", "cursed-win"), ("draw", "blessed-loss")}

last_request = 0.0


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


def problem(fen, goal, correction, answer):
    """What is wrong with a correction, or None. `answer` gives what the tablebase says about a FEN."""
    result = answer(fen)["category"]
    if (goal, result) not in WRONG:
        return f"the goal is a {goal}, and the tablebase says {result}"
    if "fen" not in correction and correction["reason"] != WRONG[goal, result]:
        return f"the reason should be: {WRONG[goal, result]}"
    if correction.get("hide"):
        return None

    # Only who may castle and what can be taken en passant may change, not the board or the side to move.
    corrected = correction.get("fen", fen)
    if corrected.split()[:2] != fen.split()[:2]:
        return "the new FEN is another position"
    now, goal = answer(corrected), correction.get("goal", goal)
    if (goal, now["category"]) not in RIGHT:
        return f"the corrected goal is a {goal}, and the tablebase says {now['category']}"
    # The tablebase counts half-moves, and only where it knows the distance.
    mate_in = (now["dtm"] + 1) // 2 if goal == "win" and now["dtm"] else None
    if correction.get("mateIn") != mate_in:
        return f"mateIn should be {mate_in}"
    return None


def search(goals, corrections):
    """Asks about every other position that the tablebase covers."""
    fens = [fen for fen in goals if fen not in corrections and sum(map(str.isalpha, fen.split()[0])) <= 7]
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
    goals = upstream_goals()
    with open(CORRECTIONS, encoding="utf-8") as file:
        corrections = json.load(file)["corrections"]
    stored, used = {}, {}
    if offline:
        with open(ANSWERS, encoding="utf-8") as file:
            stored = {line["fen"]: line for line in map(json.loads, file)}

    def answer(fen):
        if fen not in used:
            if offline and fen not in stored:
                raise SystemExit(f"No stored answer for {fen}. Run it without --offline.")
            used[fen] = stored[fen] if offline else ask(fen)
        return used[fen]

    problems = []
    for fen, correction in corrections.items():
        found = problem(fen, goals[fen], correction, answer) if fen in goals else "not in the catalogue"
        if found:
            problems.append(f"{fen}: {found}")
    if problems:
        raise SystemExit("\n".join(problems))
    if not offline:
        with open(ANSWERS, "w", encoding="utf-8") as file:
            file.writelines(json.dumps(line) + "\n" for line in used.values())

    hidden = sum("hide" in correction for correction in corrections.values())
    print(f"All {len(corrections)} corrections are right: {hidden} hidden, {len(corrections) - hidden} changed")
    if everything and search(goals, corrections):
        sys.exit(1)


if __name__ == "__main__":
    main()
