#!/usr/bin/env python3
"""Checks ../lessons.json and ../approaches.json against the Lichess tablebase, and their good moves against what Stockfish
says. The README next to them says how to run it."""
import functools, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
import chess, chess.engine

ROOT = os.path.dirname(os.path.abspath(__file__))
LESSONS = os.path.join(ROOT, "..", "lessons.json")
APPROACHES = os.path.join(ROOT, "..", "approaches.json")
UPSTREAM = os.path.join(ROOT, "..", "..", "..", "code", "src", "static")
CACHE = os.path.join(ROOT, "tablebase-cache.jsonl")
ANSWERS = os.path.join(ROOT, "engine-answers.jsonl")
OFFLINE = "--offline" in sys.argv
VERBOSE = "-v" in sys.argv
problems, notes = [], []


def bad(where, msg):
    problems.append(f"{where}: {msg}")


# ------------------------------------------------------------------ tablebase client (one request at a time, about one a second)
_mem, _last, asked, used = {}, 0.0, 0, set()
if os.path.exists(CACHE):
    for _line in open(CACHE):
        _o = json.loads(_line)
        _mem[_o["fen"]] = _o


def key(fen):
    return " ".join(fen.split()[:4])


def norm(short):
    """'8/8/... w' -> full FEN"""
    p = short.split()
    return short if len(p) == 6 else f"{p[0]} {p[1]} - - 0 1"


def query(board):
    global _last, asked
    k = key(board.fen())
    used.add(k)
    if k in _mem:
        return _mem[k]
    if OFFLINE:
        raise SystemExit("\n".join(problems + [f"not in the cache: {k} (run without --offline)"]))
    if chess.popcount(board.occupied) > 7:
        raise ValueError("more than seven pieces: " + k)
    url = "https://tablebase.lichess.org/standard?fen=" + urllib.parse.quote(k + " 0 1")
    request = urllib.request.Request(url, headers={"User-Agent": "endgame-lesson-check"})
    while True:
        time.sleep(max(0, 1.05 - (time.time() - _last)))
        _last = time.time()
        try:
            with urllib.request.urlopen(request, timeout=30) as r:
                d = json.load(r)
            break
        except urllib.error.HTTPError as e:
            if e.code != 429:
                raise
            time.sleep(65)
        except (urllib.error.URLError, TimeoutError):
            time.sleep(5)
    asked += 1
    o = {"fen": k, "category": d["category"], "dtz": d.get("dtz"), "dtm": d.get("dtm"),
         "over": bool(d["checkmate"] or d["stalemate"] or d["insufficient_material"]),
         "moves": [[m["uci"], m["san"], m["category"], m.get("dtz"), m.get("dtm")] for m in d["moves"]]}
    _mem[k] = o
    with open(CACHE, "a") as f:
        f.write(json.dumps(o, separators=(",", ":")) + "\n")
    return o


# "cursed" results (a win that the fifty-move rule turns into a draw) get their own names, so they never pass as a win
FLIP = {"win": "loss", "loss": "win", "draw": "draw", "cursed-win": "blessed-loss", "blessed-loss": "cursed-win"}


def result(board):
    """win, draw or loss for the side to move"""
    if board.is_checkmate():
        return "loss"
    if board.is_stalemate() or board.is_insufficient_material():
        return "draw"
    return query(board)["category"]


def moves(board):
    """{san: result for the side that plays it}"""
    return {board.san(chess.Move.from_uci(m[0])): FLIP[m[2]] for m in query(board)["moves"]}


def keepers(board):
    r = result(board)
    return [s for s, x in moves(board).items() if x == r]


def dtm(board):
    """plies to mate with best play, or None"""
    d = query(board)["dtm"]
    return abs(d) if d is not None else None


def board_of(f):
    return chess.Board(norm(f))


def after(f, line):
    b = board_of(f)
    for s in line.split():
        b.push_san(s)
    return b


# ------------------------------------------------------------------ what Stockfish thinks of the good moves
STOCKFISH = sys.argv[sys.argv.index("--stockfish") + 1] if "--stockfish" in sys.argv else None
answers = {(a["fen"], a["move"]): a for a in map(json.loads, open(ANSWERS))} if os.path.exists(ANSWERS) else {}
judged = set()

# A level score is less than one pawn. But Stockfish does not see that the wrong bishop cannot win: it says up to 1.5 pawns
# however long it searches. The tablebase proves those draws.
LEVEL = {"wrong-bishop": 200}


def agrees(answer, goal, lesson):
    """The score is for the side that plays the move. A win needs a mate or five pawns, and a draw a level score."""
    mate, cp = answer.get("mate"), answer.get("cp")
    if goal == "win":
        return mate > 0 if mate is not None else cp >= 500
    return mate is None and abs(cp) < LEVEL.get(lesson, 100)


def judge(where, b, san, goal):
    """A lesson calls this move good. Stockfish has to agree that it keeps the goal, unless the move ends the game."""
    m, over, lesson = b.parse_san(san), b.copy(), re.split("[ :]", where)[0]
    over.push(m)
    if over.is_game_over():
        return
    k = key(b.fen()), b.san(m)
    judged.add(k)
    if k not in answers and STOCKFISH:
        answers[k] = {"fen": k[0], "move": k[1], **ask_stockfish(chess.Board(k[0] + " 0 1"), m, goal, lesson)}
        with open(ANSWERS, "a") as f:
            f.write(json.dumps(answers[k]) + "\n")
    if k not in answers:
        bad(where, f"no answer of Stockfish for {k[1]} in {k[0]} (run with --stockfish)")
    elif not agrees(answers[k], goal, lesson):
        bad(where, f"Stockfish does not agree that {k[1]} in {k[0]} keeps the {goal}: {answers[k]}")


def ask_stockfish(b, m, goal, lesson):
    """Searches 20 million positions, and ten and a hundred times as many while the score does not fit."""
    with chess.engine.SimpleEngine.popen_uci([STOCKFISH], timeout=60) as engine:
        engine.configure({"Threads": 1, "Hash": 1024})
        for nodes in (20_000_000, 200_000_000, 2_000_000_000):
            with engine.analysis(b, chess.engine.Limit(nodes=nodes), root_moves=[m], game=object()) as search:
                found = [dict(i) for i in search if "score" in i and not i.get("lowerbound") and not i.get("upperbound")][-1]
            score = found["score"].pov(b.turn)
            answer = {"mate": score.mate()} if score.is_mate() else {"cp": score.score()}
            answer["depth"] = found["depth"]
            print(f"{b.fen()} {b.san(m)}: {answer}", flush=True)
            if agrees(answer, goal, lesson):
                break
    return answer


# ------------------------------------------------------------------ king and pawn against king, solved here from scratch
class KPK:
    """White: king and pawn. win[(turn, wk, bk, pawn)] is True when White wins."""

    def __init__(self):
        att = [int(chess.BB_KING_ATTACKS[s]) for s in range(64)]
        self.adj = [[t for t in range(64) if att[s] >> t & 1] for s in range(64)]
        touch = [[bool(att[s] >> t & 1) or s == t for t in range(64)] for s in range(64)]
        self.win = {}
        for file in range(8):
            for rank in range(6, 0, -1):          # pawns further up the board are solved first
                self._solve(rank * 8 + file, touch)

    def _solve(self, p, touch):
        W = self.win
        ctrl = [p + d for d in (7, 9) if abs((p + d) % 8 - p % 8) == 1]
        nodes = [(wk, bk) for wk in range(64) for bk in range(64) if not touch[wk][bk] and p not in (wk, bk)]
        wt, bt = {}, {}
        push = {}
        for wk, bk in nodes:
            if bk in ctrl:                        # black is in check: only possible with Black to move
                push[wk, bk] = None
                continue
            ok = False
            q = p + 8
            if q not in (wk, bk):
                if q >= 56:                       # promotes: wins if the new queen (or rook) survives
                    ok = not touch[bk][q] or touch[wk][q]
                else:
                    ok = W.get(("b", wk, bk, q), False)
                    if p < 16 and p + 16 not in (wk, bk):
                        ok = ok or W.get(("b", wk, bk, p + 16), False)
            push[wk, bk] = ok
        # retrograde: a lost black node makes its white predecessors won, a won white node counts down black's replies
        won_w = {n for n, v in push.items() if v}
        won_b, left, queue = set(), {}, []
        for wk, bk in nodes:
            replies, capture = 0, False
            for t in self.adj[bk]:
                if touch[wk][t] or t in ctrl:
                    continue
                if t == p:
                    capture = True
                else:
                    replies += 1
            left[wk, bk] = 99 if capture else replies
            if not capture and not replies and bk in ctrl:
                won_b.add((wk, bk))                # checkmate
                queue.append(("b", wk, bk))
        queue += [("w",) + n for n in won_w]
        while queue:
            t, wk, bk = queue.pop()
            if t == "b":
                for a in self.adj[wk]:
                    n = (a, bk)
                    if n not in won_w and push.get(n) is not None:
                        won_w.add(n)
                        queue.append(("w",) + n)
            elif bk not in ctrl:
                for a in self.adj[bk]:
                    n = (wk, a)
                    if n in left and left[n] < 99:
                        left[n] -= 1
                        if left[n] == 0 and n not in won_b:
                            won_b.add(n)
                            queue.append(("b",) + n)
        for n in nodes:
            if push[n] is not None:
                W["w", n[0], n[1], p] = n in won_w
            W["b", n[0], n[1], p] = n in won_b


_kpk = None


def kpk():
    global _kpk
    if _kpk is None:
        _kpk = KPK()
        n = wrong = 0                             # compare with every king-and-pawn answer Lichess gave us
        for k, o in _mem.items():
            b = chess.Board(k + " 0 1")
            if chess.popcount(b.occupied) == 3 and b.pawns:
                if b.occupied_co[chess.BLACK] & b.pawns:
                    b = b.mirror()
                got = _kpk.win["w" if b.turn else "b", b.king(True), b.king(False), chess.msb(b.pawns)]
                n += 1
                wrong += got != (o["category"] in ("win", "loss"))
        if wrong or n < 40:
            bad("own king-and-pawn solver", f"{wrong} of {n} answers differ from Lichess")
        notes.append(f"own king-and-pawn solver agrees with Lichess on all {n} cached positions")
    return _kpk.win


F, R = chess.square_file, chess.square_rank
dist = chess.square_distance


def general(name):
    """Rules of thumb, tested on every position they speak about. Returns a complaint or None."""
    W = kpk()
    fails, n = [], 0
    if name == "kpk_square":                       # a race: the pawn only runs, the black king only chases
        @functools.lru_cache(maxsize=None)
        def caught(p, bk, black):
            if black:
                near = [t for t in range(64) if dist(bk, t) <= 1 and t != bk]
                if p >= 56:
                    return dist(bk, p) == 1        # takes the new queen
                return any(t == p or (not (R(t) == R(p) + 1 and abs(F(t) - F(p)) == 1) and caught(p, t, False)) for t in near)
            steps = [p + 8] if R(p) != 1 or bk == p + 16 else [p + 8, p + 16]
            return bk == p + 8 or all(caught(q, bk, True) for q in steps)
        for p in range(8, 56):
            start = p + 8 if R(p) == 1 else p
            size = 7 - R(start)
            for bk in range(64):
                if bk == p or (R(bk) == R(p) + 1 and abs(F(bk) - F(p)) == 1) or dist(bk, p) == 1:
                    continue
                n += 1
                inside = abs(F(bk) - F(p)) <= size and R(bk) >= R(start)
                if caught(p, bk, False) != inside:  # pawn to move: caught exactly if the king already stands inside
                    fails.append((bk, p))
    elif name == "kpk_key_squares":                # ranks 2 to 4, every file but the rook's files
        for p in range(8, 32):
            if F(p) in (0, 7):
                continue
            for df in (-1, 0, 1):
                wk = p + 16 + df
                for bk in range(64):
                    for t in "wb":
                        if (t, wk, bk, p) not in W or (dist(bk, p) == 1 and t == "b" and dist(wk, p) > 1):
                            continue               # the pawn is not safe
                        if t == "w" and dist(bk, p) == 1:
                            continue
                        n += 1
                        if not W[t, wk, bk, p]:
                            fails.append((t, wk, bk, p))
    elif name == "kpk_straight_back":              # pawn on the sixth, king in front of it on the seventh, White's king behind
        for f in range(1, 7):
            p, bk = 40 + f, 48 + f
            for wk in (p - 9, p - 7):
                m = [t for t in kpk_moves(wk, bk, p) if not W["w", wk, t, p]]
                n += 1
                if m != [bk + 8]:
                    fails.append((wk, bk, p, m))
    elif name == "kpk_corner":                     # defending king on a8 or b8, pawn not yet on the seventh
        for p in range(8, 48, 8):
            for wk in range(64):
                for t in "wb":
                    if (t, wk, 56, p) in W:
                        n += 1
                        if W[t, wk, 56, p]:
                            fails.append((t, wk, 56, p))
    elif name == "kpk_lock":                       # king in front of its a-pawn, faced from the c-file, White to move
        for p in range(8, 48, 8):
            for r in range(R(p) + 1, 8):
                n += 1
                if W["w", r * 8, r * 8 + 2, p]:
                    fails.append((r * 8, r * 8 + 2, p))
    elif name == "kpk_b7":                         # king on b7, pawn out of reach
        for p in range(8, 48, 8):
            for bk in range(64):
                for t in "wb":
                    if (t, 49, bk, p) in W and not (t == "b" and dist(bk, p) == 1) and not (t == "w" and dist(bk, p) == 1):
                        n += 1
                        # a king that is nearer to the pawn than White's own king is outside the rule
                        if dist(bk, p) <= dist(49, p) and dist(bk, p) <= 4:
                            continue
                        if not W[t, 49, bk, p]:
                            fails.append((t, 49, bk, p))
    else:
        return "unknown rule " + name
    notes.append(f"rule {name}: tested on {n} positions, {len(fails)} exceptions")
    return f"{len(fails)} of {n} positions disagree, e.g. {[tuple(chess.square_name(x) if isinstance(x, int) else x for x in f[:4]) for f in fails[:6]]}" if fails or not n else None


def kpk_moves(wk, bk, p):
    return [t for t in range(64) if dist(bk, t) == 1 and dist(wk, t) > 1 and t != p and not (R(t) == R(p) + 1 and abs(F(t) - F(p)) == 1)]


# ------------------------------------------------------------------ eight pieces: search until a capture brings us into the tablebase
def proven(board, attacker, depth):
    """True if the attacker is proven to win. False only means: not proven within this depth."""
    if chess.popcount(board.occupied) <= 7:
        r = result(board)
        return r == ("win" if board.turn == attacker else "loss")
    if board.is_game_over() or depth == 0:
        return False
    order = sorted(board.legal_moves, key=lambda m: (not board.is_capture(m), board.piece_type_at(m.from_square) != chess.PAWN))
    if board.turn == attacker:
        for m in order:
            if board.piece_type_at(m.from_square) != chess.PAWN:
                continue
            board.push(m)
            ok = proven(board, attacker, depth - 1)
            board.pop()
            if ok:
                return True
        return False
    for m in order:
        board.push(m)
        ok = proven(board, attacker, depth - 1)
        board.pop()
        if not ok:
            return False
    return True


def play(board, line, where):
    """Plays a line; every move of the side that starts must keep the result it has."""
    side = board.turn
    for s in line.split():
        try:
            m = board.parse_san(s)
        except ValueError as e:
            bad(where, f"illegal move {s}: {e}")
            return None
        if board.turn == side and chess.popcount(board.occupied) <= 7 and s.rstrip("+#") not in [k.rstrip("+#") for k in keepers(board)]:
            bad(where, f"{s} throws away the {result(board)}")
        board.push(m)
    return board


def final(board, side):
    r = result(board)
    return r if board.turn == side else FLIP[r]


# ------------------------------------------------------------------ claims that need a little program of their own
def each(fens, want):
    out = [(f, r) for f in fens for r in [result(board_of(f))] if r != want]
    return f"expected {want}: {out[:4]}" if out else None


@functools.lru_cache(maxsize=None)
def custom(name):
    if name == "a7_guard":
        b = after("8/3k4/1K6/P7/8/8/8/8 b", "Kc8 a6 Kb8 a7+ Ka8")
        for m in list(b.legal_moves):
            b.push(m)
            fine = b.is_stalemate() or chess.Move.from_uci("a8a7") in b.legal_moves
            b.pop()
            if not fine:
                return f"{b.san(m)} neither stalemates nor loses the pawn"
    elif name == "shoulder_same_length":
        if dist(chess.F7, chess.A7) - 1 != dist(chess.E7, chess.A7) or dist(chess.E6, chess.A7) != dist(chess.E7, chess.A7):
            return "routes differ in length"
    elif name == "trebuchet_every_move":
        b = board_of("8/8/8/4pK2/3kP3/8/8/8 b")
        for m in list(b.legal_moves):
            b.push(m)
            ok = chess.Move.from_uci("f5e5") in b.legal_moves
            b.pop()
            if not ok:
                return b.san(m) + " keeps the pawn"
    elif name == "triang_c7":
        if dtm(after("2k5/8/p1P5/P2K4/8/8/8/8 w", "Kc5 Kc7")) < dtm(board_of("2k5/8/p1P5/P2K4/8/8/8/8 w")):
            return "Kc5 makes progress after all"
    elif name == "triang_same":
        a, b = board_of("2k5/8/p1P5/P2K4/8/8/8/8 w"), after("2k5/8/p1P5/P2K4/8/8/8/8 w", "Kc4 Kd8 Kd4 Kc8 Kd5")
        if a.board_fen() != b.board_fen() or a.turn == b.turn:
            return "not the same position"
    elif name == "triang_a6":
        b = after("2k5/8/p1P5/P2K4/8/8/8/8 w", "Kc4 Kd8 Kd4 Kc8 Kd5 Kc7 Kc5 Kc8 Kb6")
        for m in list(b.legal_moves):
            b.push(m)
            s = chess.Move.from_uci("b6a6")
            ok = s in b.legal_moves and result(b) == "win"
            b.pop()
            if not ok:
                return b.san(m)
    elif name == "philidor_wait":
        b = after("4k3/R7/8/4KP2/8/8/1r6/8 b", "Rb6")
        for m in list(b.legal_moves):
            if b.piece_type_at(m.from_square) == chess.PAWN:
                continue
            b.push(m)
            hold = [s for s in keepers(b) if s[0] == "R" and re.search(r"6\+?$", s) or "x" in s] or b.is_check()
            r = result(b)
            b.pop()
            if r == "loss" or not hold:
                return f"after {b.san(m)} the third rank does not hold"
    elif name == "philidor_checks":
        b = after("4k3/R7/8/4KP2/8/8/1r6/8 b", "Rb6 f6 Rb1 Ke6 Re1+ Kf5 Rf1+ Kg6 Rg1+")
        for m in list(b.legal_moves):
            b.push(m)
            hit = False
            for s in keepers(b):
                b.push_san(s)
                pawns = b.pawns & b.occupied_co[chess.WHITE]
                rook = b.pieces(chess.ROOK, chess.BLACK)
                hit |= b.is_check() or not pawns or any(b.attacks_mask(r) & pawns for r in rook)
                b.pop()
            r = result(b)
            b.pop()
            if r != "draw" or not hit:
                return b.san(m) + " escapes"
    elif name == "passive_files":
        out = {}
        for f in "abcdefgh":
            i = ord(f) - 97
            for wr in ("a7", "h7"):
                for br in ("a8", "b8", "g8", "h8"):
                    if abs(ord(br[0]) - ord(f)) < 2 or wr[0] in (f, br[0]):   # rooks may not attack each other
                        continue
                    b = chess.Board(None)
                    for s, p in ((f + "6", "K"), (f + "5", "P"), (wr, "R"), (f + "8", "k"), (br, "r")):
                        b.set_piece_at(chess.parse_square(s), chess.Piece.from_symbol(p))
                    b.turn = chess.WHITE
                    if b.is_valid():
                        out.setdefault(f, []).append(result(b))
        for f, r in out.items():
            want = "win" if f in "cdef" else "draw"
            if set(r) != {want}:
                return f"{f}-pawn: {r}"
    elif name == "saavedra_stalemate":
        b = after("8/8/1KP5/3r4/8/8/8/k7 w", "c7 Rd6+ Kb5 Rd5+ Kb4 Rd4+ Kb3 Rd3+ Kc2 Rd4 c8=Q Rc4+")
        if result(b) != "draw":
            return "no draw"
        b.push_san("Qxc4")
        return None if b.is_stalemate() else "no stalemate"
    elif name == "fence_distance":
        r = [result(board_of(f)) for f in ("3r4/8/5k2/8/2KP4/8/8/4R3 b", "3r4/8/6k1/8/2KP4/8/8/5R2 b", "3r4/8/7k/8/2KP4/8/8/6R1 b", "2r5/8/4k3/8/1KP5/8/8/3R4 b", "2r5/8/5k2/8/1KP5/8/8/4R3 b")]
        return None if r == ["draw", "loss", "loss", "draw", "loss"] else str(r)
    elif name == "frontal":
        return each(["2r5/8/4k3/8/1KP5/8/8/3R4 b", "1r6/8/3k4/8/KP6/8/8/2R5 b", "3r4/8/5k2/8/2KP4/8/8/4R3 b"], "draw")
    elif name == "qp_centre":
        fens = []
        for p, bk in (("d2", "e2"), ("b2", "c2"), ("e2", "d2"), ("g2", "f2")):
            for wk in ("h8", "a8", "h5", "a6", "e7"):
                b = chess.Board(None)
                for s, c in ((wk, "K"), ("g8", "Q"), (bk, "k"), (p, "p")):
                    b.set_piece_at(chess.parse_square(s), chess.Piece.from_symbol(c))
                fens.append(b.fen())
        return each(fens, "win")
    elif name == "qp_rook_stalemate":
        return None if board_of("8/8/7K/8/8/1Q6/p7/k7 b").is_stalemate() else "no stalemate"
    elif name == "qr_fifty":
        for p in LESSON["queen-against-rook"]["positions"]:
            q = query(chess.Board(p["fen"]))
            if q["category"] != "win" or abs(q["dtz"]) > 100:
                return p["fen"]
        ply = LONGEST["KQvKR"][0]["ply"]
        return None if 40 < ply <= 100 else f"longest win {ply} plies"
    elif name == "qr_every_rook_move":
        b = board_of("1k6/1r6/2K5/Q7/8/8/8/8 b")
        slow = [m[1] for m in query(b)["moves"] if m[2] != "win" or m[4] > 14]
        return f"slow or not winning: {slow}" if slow else None
    elif name == "qr_same":
        a, b = board_of("1k6/1r6/2K5/Q7/8/8/8/8 w"), after("1k6/1r6/2K5/Q7/8/8/8/8 w", "Qe5+ Ka8 Qa1+ Kb8 Qa5")
        return None if a.board_fen() == b.board_fen() and a.turn != b.turn else "not the same position"
    elif name == "wrong_bishop_corner":
        fens = [f"k7/8/{k}/{p}/{b}/8/8 {t}" for k in ("2K5", "1K6", "3K4") for p, b in (("8/P7", "4B3"), ("P7/8", "2B5"), ("P7/3B4", "8")) for t in "wb"]
        fens = [f for f in fens if board_of(f).is_valid() and not board_of(f).is_stalemate()]
        fens = [f for f in fens if len(f.split()[0].split("/")) == 8]
        if len(fens) < 8:
            return "too few samples"
        for f in fens:
            b = board_of(f)
            if any(chess.BB_LIGHT_SQUARES & chess.BB_SQUARES[s] for s in b.pieces(chess.BISHOP, chess.WHITE)):
                return "sample has the right bishop: " + f
        return each(fens, "draw")
    elif name == "wrong_bishop_end":
        b = after("8/8/3k4/PK6/8/2B5/8/8 b", "Kc7 Ka6 Kb8 Kb6 Ka8 a6 Kb8 a7+ Ka8")
        for m in list(b.legal_moves):
            b.push(m)
            fine = b.is_stalemate() or chess.Move.from_uci("a8a7") in b.legal_moves
            b.pop()
            if not fine:
                return b.san(m)
    elif name == "corner_colours":
        light = lambda s: bool(chess.BB_LIGHT_SQUARES & chess.BB_SQUARES[s])
        if not light(chess.A8) or light(chess.H8):
            return "corner colours"
        for i, p in enumerate(LESSON["wrong-bishop"]["positions"]):
            b = chess.Board(p["fen"])
            pawn = chess.msb(b.pawns)
            corner = chess.square(F(pawn), 7)
            if light(chess.msb(b.bishops)) == light(corner):
                return f"position {i + 1} has the right bishop"
        if light(chess.msb(chess.Board(LESSON["wrong-bishop"]["positions"][0]["fen"]).bishops)):
            return "bishop of position 1 is not dark"
    elif name == "knight_two_steps":
        return each([p["fen"] for p in LESSON["knight-against-rook-pawn"]["positions"][:2]], "draw")
    elif name == "knight_seventh":
        lost = n = 0
        for s in ("a8", "h1", "g3", "f6", "h5", "e8", "c8", "g1", "f8", "h3", "a6", "d8"):
            b = chess.Board(None)
            for q, c in (("h8", "K"), (s, "N"), ("b3", "k"), ("a2", "p")):
                b.set_piece_at(chess.parse_square(q), chess.Piece.from_symbol(c))
            b.turn = chess.WHITE
            n += 1
            lost += result(b) == "loss"
        notes.append(f"knight against a pawn one step from queening: lost in {lost} of {n} samples")
        return None if lost * 4 >= n * 3 else f"only {lost} of {n} lost"
    elif name == "two_bishops_max":
        ply = LONGEST["KBBvK"][0]["ply"]
        return None if ply <= 40 else f"{ply} plies"
    elif name == "two_bishops_corners":
        b = after("1k6/8/2K5/8/2B5/2B5/8/8 w", "Bf6 Ka7 Be5 Ka8 Kc7 Ka7 Bd4+ Ka8 Bd5#")
        for g in (b, b.transform(chess.flip_horizontal), b.transform(chess.flip_vertical), b.transform(chess.rotate_180)):
            if not g.is_checkmate():
                return "a corner without mate"
    elif name == "two_bishops_stalemate":
        return None if board_of("k7/2K5/8/8/3B4/3B4/8/8 b").is_stalemate() else "no stalemate"
    elif name == "two_bishops_lock":
        b = after("1k6/8/2K5/8/2B5/2B5/8/8 w", "Bf6 Ka7 Be5")
        return None if [b.san(m) for m in b.legal_moves] == ["Ka8"] else "Black has more moves"
    elif name == "ocb_gap":
        return each(["8/3k4/8/1P2KP2/8/3B4/3b4/8 w", "8/2k5/8/P3KP2/8/3B4/3b4/8 w"], "win") or each(["8/3k4/1b6/3P1P2/4K3/3B4/8/8 b", "8/3kb3/8/3P1P2/4K3/3B4/8/8 w"], "draw")
    elif name in ("centurini_long", "centurini_short"):
        # in the last four shapes the shorter diagonal has exactly four squares
        shapes = (("d7", "e6", "d5", ("a3", "b4", "f8", "h4", "g5"), ("c3", "h2", "a7", "f4")),
                  ("e7", "d6", "e5", ("a5", "b6", "g4", "h3"), ("e2", "b3", "h5", "a8")),
                  ("d7", "c6", "d5", ("e5", "g3", "h2", "b6", "d8"), ("e3", "f2")),
                  ("e8", "d7", "e6", ("g5", "h4", "f6", "b6", "c7"), ("c3", "e1")),
                  ("c8", "d7", "c6", ("g5", "h4", "f6", "b6", "a5"), ("e3", "f2")),
                  ("c6", "b5", "c4", ("e3", "f2", "c5", "d8", "c7"), ("g3", "f4"))) if name.endswith("long") else \
                 (("c8", "b7", "c6", ("h2", "g3", "e5", "d6"), ("h4", "c3", "a3", "c1", "f2")),)
        tally = {}
        for wk, p, bk, bbs, wbs in shapes:
            for bb in bbs:
                for wb in wbs:
                    b = chess.Board(None)
                    if len({wk, p, bk, bb, wb}) < 5:
                        continue
                    for q, c in ((wk, "K"), (p, "P"), (bk, "k"), (bb, "b"), (wb, "B")):
                        b.set_piece_at(chess.parse_square(q), chess.Piece.from_symbol(c))
                    b.turn = chess.BLACK
                    col = {bool(chess.BB_LIGHT_SQUARES & chess.BB_SQUARES[chess.parse_square(s)]) for s in (bb, wb, p[0] + str(int(p[1]) + 1))}
                    if not b.is_valid() or len(col) > 1:
                        continue
                    r = result(b)
                    tally[r] = tally.get(r, 0) + 1
        notes.append(f"{name}: defender to move, {tally}")
        if name.endswith("long"):
            return None if set(tally) == {"draw"} and tally["draw"] >= 60 else str(tally)
        return None if tally.get("loss", 0) >= 2 * tally.get("draw", 0) and tally.get("loss", 0) >= 8 else str(tally)
    elif name == "centurini_last":
        b = after("2K5/1P6/2k5/8/7B/8/7b/8 w", "Bf2 Bf4 Ba7 Be5 Bb8 Bd4 Bh2")
        hold = []
        for m in list(b.legal_moves):
            s = b.san(m)
            b.push(m)
            q = [x for x in b.legal_moves if x.uci() == "b7b8q"]
            quick = False
            if q:
                b.push(q[0]); quick = result(b) == "loss"; b.pop()
            for x in list(b.legal_moves):          # or Black simply loses the bishop
                if b.piece_type_at(x.to_square) == chess.BISHOP:
                    b.push(x); quick |= result(b) == "loss"; b.pop()
            b.pop()
            if not quick:
                hold.append(s)
        return None if hold == ["Ba7"] else str(hold)
    elif name == "bn_max":
        ply = LONGEST["KBNvK"][0]["ply"]
        return None if (ply + 1) // 2 == 33 else f"{ply} plies"
    elif name == "queen_shadow":                    # a queen a knight's move from the king, with White's king anywhere
        n = 0
        for k, q in ((k, q) for k in range(64) for q in chess.SquareSet(chess.BB_KNIGHT_ATTACKS[k])):
            if q in chess.SquareSet(chess.BB_KING_ATTACKS[k]):
                return f"the king on {names([k])} attacks the queen on {names([q])}"
            for b in with_king({k: "k", q: "Q"}, chess.BLACK) if k in (chess.A1, chess.A8, chess.H1, chess.H8) else ():
                n += 1
                if not b.is_stalemate():
                    return "no stalemate: " + b.fen()
        notes.append(f"queen a knight's move from a king in the corner: stalemate in all {n} positions")
    elif name == "queen_shuts_in":                  # queen on the seventh rank, king on the eighth, and White's king not in between
        for k, q in ((k, q) for k in range(56, 64) for q in range(48, 56) if dist(k, q) > 1):
            for b in with_king({k: "k", q: "Q"}, chess.BLACK):
                if R(b.king(chess.WHITE)) != 6 and any(R(m.to_square) != 7 for m in b.legal_moves):
                    return "the king leaves the edge: " + b.fen()
    elif name == "side_check":                      # the kings face each other, and the rook checks from the side
        return pushed_back([{k: "k", r: "R", k - 16: "K"} for k in range(16, 56) for r in range(64) if R(r) == R(k) and dist(r, k) > 1])
    elif name == "rook_ladder":                     # one rook holds the rank below the king, the other one checks, and White's king is far away
        return pushed_back([{k: "k", h: "R", r: "R", chess.A1 if F(k) > 3 else chess.H1: "K"} for k in range(16, 56) for h in range(64) for r in range(64)
                            if R(h) == R(k) - 1 and R(r) == R(k) and min(dist(h, k), dist(r, k)) > 1])
    elif name == "bishop_corner":                   # kings on g6 and h8, Black to move, the rook on the first rank
        tally = {True: [], False: []}
        for r, q in ((r, q) for r in ("a1", "c1", "e1") for q in ("b4", "d2", "c3", "f4", "a5", "e7", "b5", "d3", "c4", "f3")):
            b = placed({chess.G6: "K", chess.H8: "k", chess.parse_square(r): "R", chess.parse_square(q): "b"}, chess.BLACK)
            if b.is_valid() and not b.attackers(chess.BLACK, chess.parse_square(r)) and not b.attackers(chess.WHITE, chess.parse_square(q)):
                tally[is_light(chess.parse_square(q))].append(result(b))
        dark, light = tally[False], tally[True]
        notes.append(f"rook against bishop with the king on h8: lost in {dark.count('loss')} of {len(dark)} samples with a dark-squared bishop, in {light.count('loss')} of {len(light)} with a light-squared one")
        return None if min(len(dark), len(light)) >= 6 and dark.count("loss") == len(dark) and light.count("loss") * 4 <= len(light) else str(tally)
    elif name == "knight_on_the_edge":
        jumps = {s: len(chess.SquareSet(chess.BB_KNIGHT_ATTACKS[s])) for s in range(64)}
        edge = [jumps[s] for s in range(64) if F(s) in (0, 7) or R(s) in (0, 7)]
        if max(edge) != 4 or {jumps[s] for s in (chess.A1, chess.A8, chess.H1, chess.H8)} != {2}:
            return str(jumps)
    elif name == "three_jumps":                     # to attack a king two steps away on a diagonal, on an empty board
        for n, k in ((n, k) for n in range(64) for k in range(64) if abs(F(n) - F(k)) == 2 == abs(R(n) - R(k))):
            if jumps_to_check(n, k) != 3:
                return f"knight on {names([n])}, king on {names([k])}: {jumps_to_check(n, k)} jumps"
    elif name in ("jump_from_b3", "same_colour"):   # kings on c2 and a1 or a2, pawn on a3, Black to move, the knight anywhere
        won = {}
        for k, n in ((k, n) for k in ((chess.A1,) if name == "jump_from_b3" else (chess.A1, chess.A2)) for n in range(64) if n not in (k, chess.C2, chess.A3)):
            if name == "same_colour" and is_light(k) == is_light(n):
                continue
            b = placed({chess.C2: "K", k: "k", chess.A3: "p", n: "N"}, chess.BLACK)
            if b.is_valid() and not (name == "same_colour" and b.is_check()):      # a move of White's king gives no check here
                won[k, n] = result(b) == "loss"
        if name == "same_colour":
            return None if len(won) >= 50 and not any(won.values()) else str(won)
        good = {n for (_, n), x in won.items() if x}
        return None if good == set(chess.SquareSet(chess.BB_KNIGHT_ATTACKS[chess.B3])) - {chess.A1} else f"won with the knight on {names(good)}"
    elif name == "several_checks":
        b = board_of(SHORT["queen-against-queen"]["example"]["fen"])
        checks = [b.san(m) for m in b.legal_moves if b.gives_check(m)]
        return None if len(checks) > 3 else f"checks {checks}"
    else:
        return "unknown check " + name
    return None


def placed(pieces, turn):
    b = chess.Board(None)
    b.set_piece_map({s: chess.Piece.from_symbol(c) for s, c in pieces.items()})
    b.turn = turn
    return b


def with_king(pieces, turn):
    """The position with White's king on every square where that is possible."""
    return [b for s in range(64) if s not in pieces for b in [placed({**pieces, s: "K"}, turn)] if b.is_valid()]


def pushed_back(cases):
    """In every case Black's king is in check, and can only step on to the next rank up."""
    for pieces in cases:
        b = placed(pieces, chess.BLACK)
        if not b.is_valid() or not b.is_check() or {R(m.to_square) for m in b.legal_moves} != {R(b.king(chess.BLACK)) + 1}:
            return "the king is not pushed back: " + b.fen()


def jumps_to_check(knight, king):
    reach, n = {knight}, 0
    while not reach & set(chess.SquareSet(chess.BB_KNIGHT_ATTACKS[king])):
        reach, n = {t for s in reach for t in chess.SquareSet(chess.BB_KNIGHT_ATTACKS[s])} - {king}, n + 1
    return n


def is_light(s):
    return bool(chess.BB_LIGHT_SQUARES & chess.BB_SQUARES[s])


def escape(b, square, n):
    """What saves the piece on the square, or every piece: a move after which the other side cannot win by taking it within n moves."""
    if not any(b.legal_moves):
        return "the end of the game"
    for m in list(b.legal_moves):
        b.push(m)
        good = [b.parse_san(s) for s in keepers(b)] if result(b) == "win" else []
        falls = any(b.is_capture(x) and square in (None, x.to_square) for x in good)
        for x in good if n > 1 and not falls else []:
            b.push(x)
            falls = falls or not b.is_checkmate() and not escape(b, square, n - 1)
            b.pop()
        b.pop()
        if not falls:
            return b.san(m)


def free_squares(b, s):
    """Where the piece on a square can go without being taken."""
    side, out = b.color_at(s), []
    for t in b.attacks(s) - chess.SquareSet(b.occupied_co[side]):
        after_it = b.copy()
        after_it.set_piece_at(t, after_it.remove_piece_at(s))
        out += [] if after_it.is_attacked_by(not side, t) else [t]
    return out


# ------------------------------------------------------------------ run a claim
UNPROVEN = ("fact", "advice")                      # say where a sentence comes from or that it was read, and prove nothing


def good_moves(where, c):
    """The moves that a claim names and that keep a win or a draw. The others are the mistakes that a text warns of."""
    if c[0] not in ("keep", "move", "best", "slower", "prove", "line") or c[-1] in ("loss", "notwin"):
        return
    b = board_of(c[1])
    side, goal = b.turn, "win" if c[0] == "prove" else result(b)
    if goal not in ("win", "draw"):
        return
    if c[0] == "line":
        for s in c[2].split():
            if b.turn == side:
                judge(where, b, s, goal)
            b.push_san(s)
    elif c[0] != "move" or c[3] == goal:
        for s in (c[3] if c[0] == "slower" else c[2]).split():
            judge(where, b, s, goal)


def claim(where, c):
    good_moves(where, c)
    kind = c[0]
    if kind == "general":
        e = general_cached(c[1])
        if e:
            bad(where, f"{c[1]}: {e}")
    elif kind == "custom":
        e = custom(c[1])
        if e:
            bad(where, f"{c[1]}: {e}")
    elif kind == "is":
        r = result(board_of(c[1]))
        if r != c[2]:
            bad(where, f"{c[1]} is {r}, not {c[2]}")
    elif kind == "keep":
        b = board_of(c[1])
        got = sorted(s.rstrip("+#") for s in keepers(b))
        if got != sorted(s.rstrip("+#") for s in c[2].split()):
            bad(where, f"{c[1]}: result kept by {got}, not {c[2]}")
    elif kind == "move":
        b = board_of(c[1])
        r = {s.rstrip("+#"): x for s, x in moves(b).items()}[c[2].rstrip("+#")]
        if r != c[3]:
            bad(where, f"{c[1]} {c[2]} gives {r}, not {c[3]}")
    elif kind == "best":
        b = board_of(c[1])
        good = [m for m in query(b)["moves"] if FLIP[m[2]] == "win"]
        low = min(abs(m[4]) for m in good)
        got = sorted(m[1].rstrip("+#") for m in good if abs(m[4]) == low)
        if got != sorted(s.rstrip("+#") for s in c[2].split()):
            bad(where, f"{c[1]}: quickest wins are {got}, not {c[2]}")
    elif kind == "line":
        b = board_of(c[1])
        side = b.turn
        strict = not (c[3] == "loss" or c[3] == "notwin")
        if strict:
            b = play(b, c[2], where)
        else:
            for s in c[2].split():
                b.push_san(s)
        if b is None:
            return
        if c[3] == "stalemate":
            ok = b.is_stalemate()
        elif c[3] == "mate":
            ok = b.is_checkmate()
        else:
            ok = final(b, side) == c[3]
        if not ok:
            bad(where, f"line {c[2]} from {c[1]} does not end in {c[3]} ({final(b, side)})")
    elif kind == "line8":
        b = after(c[1], c[2])
        if result(b) == ("win" if b.turn == board_of(c[1]).turn else "loss"):
            bad(where, f"{c[2]} still wins")
    elif kind == "prove":
        b = board_of(c[1])
        side = b.turn
        b.push_san(c[2])
        if not proven(b, side, 4):
            bad(where, f"{c[2]} is not proven to win")
    elif kind == "faster_if_black":
        b = board_of(c[1])
        o = b.copy()
        o.turn = not b.turn
        if not (result(b) == "win" and result(o) == "loss" and dtm(o) < dtm(b)):
            bad(where, "the other side to move is not better for the attacker")
    elif kind == "legal":                          # exactly these moves are possible
        b = board_of(c[1])
        got = sorted(b.san(m) for m in b.legal_moves)
        if got != sorted(c[2].split()):
            bad(where, f"{c[1]}: possible are {got}, not {c[2]}")
    elif kind == "slower":                         # both moves win, and the first one takes longer
        after_it = [abs(m[4]) for s in c[2:4] for m in query(board_of(c[1]))["moves"] if m[1] == s and FLIP[m[2]] == "win"]
        if len(after_it) != 2 or after_it[0] <= after_it[1]:
            bad(where, f"{c[1]}: half-moves to mate after {c[2]} and {c[3]}: {after_it}")
    elif kind == "falls":                          # whatever the other side does, the piece on the square, or "any" one, can be taken within so many moves
        saved = escape(board_of(c[1]), None if c[2] == "any" else chess.parse_square(c[2]), c[3] if len(c) > 3 else 1)
        if saved:
            bad(where, f"{c[1]}: what should fall ({c[2]}) is saved by {saved}")
    elif kind == "queens":                         # whatever the other side does, a pawn queens and wins
        b = board_of(c[1])
        if not any(b.legal_moves):
            bad(where, f"{c[1]}: no pawn queens, because the game is over")
        for m in list(b.legal_moves):
            b.push(m)
            if result(b) != "win" or not any("=Q" in s for s in keepers(b)):
                bad(where, f"{c[1]}: no queen after {chess.square_name(m.from_square)}{chess.square_name(m.to_square)}")
            b.pop()
    elif kind == "free":                           # where the piece on a square can go without being taken
        got = names(sorted(free_squares(board_of(c[1]), chess.parse_square(c[2]))))
        if got != names(sorted(map(chess.parse_square, c[3].split()))):
            bad(where, f"{c[1]}: the piece on {c[2]} can go to {got or 'no square'}, not {c[3]}")
    elif kind == "guards":                         # the piece on the first square attacks all the others
        if not {chess.parse_square(s) for s in c[3].split()} <= set(board_of(c[1]).attacks(chess.parse_square(c[2]))):
            bad(where, f"{c[1]}: {c[2]} does not guard {c[3]}")
    elif kind == "between":                        # the first square is between the other two
        if chess.parse_square(c[1]) not in chess.SquareSet.between(*map(chess.parse_square, c[2:4])):
            bad(where, f"{c[1]} is not between {c[2]} and {c[3]}")
    elif kind == "colour":
        if {is_light(chess.parse_square(s)) for s in c[2].split()} != {c[1] == "light"}:
            bad(where, f"not all {c[1]}: {c[2]}")
    elif kind not in UNPROVEN:
        bad(where, "unknown claim " + kind)


_general = {}


def general_cached(name):
    if name not in _general:
        _general[name] = general(name)
    return _general[name]


# ------------------------------------------------------------------ the marks on the board of the main line
WHITE, BLACK, KINDS = chess.WHITE, chess.BLACK, chess.PIECE_NAMES
RANKS = "first second third fourth fifth sixth seventh eighth".split()
SQUARE = r"\b[a-h][1-8]\b"


def names(squares):
    return " ".join(chess.square_name(s) for s in squares)


def rectangle(a, b):
    files, ranks = sorted((F(a), F(b))), sorted((R(a), R(b)))
    return {s for s in range(64) if files[0] <= F(s) <= files[1] and ranks[0] <= R(s) <= ranks[1]}


def only(b, kind, side):
    (s,) = b.pieces(kind, side)
    return s


# What an area or the marked squares must be, worked out from the position. `line` has the boards of the whole line.
def pawns_square(b, line):
    p, k = only(b, chess.PAWN, BLACK), b.king(WHITE)
    return rectangle(p, chess.square(F(p) + (R(p) if F(k) > F(p) else -R(p)), 0))


def between_kings(b, line):                        # only in opposition: an odd number of squares, and Black has to move
    k, q = b.king(WHITE), b.king(BLACK)
    s = set(chess.SquareSet.between(k, q)) if F(k) == F(q) else set()
    return s if len(s) % 2 and b.turn == BLACK else set()


def key_squares(b, line):                          # two ranks in front of a pawn on ranks 2 to 4, except a rook's pawn
    p = only(b, chess.PAWN, WHITE)
    return {p + 16 + d for d in (-1, 0, 1)} if R(p) <= 3 and F(p) not in (0, 7) else set()


def corner(has_bishop):                            # a8, where White's bishop can go or not, whichever the lesson is about
    def squares(b, line):
        light = any(chess.BB_LIGHT_SQUARES & chess.BB_SQUARES[s] for s in b.pieces(chess.BISHOP, WHITE))
        return {chess.A8} if light == has_bishop and not b.pawns & ~chess.BB_FILE_A else set()
    return squares


def shoulder(b, line):                             # what White's king guards on the file next to it, towards Black's king
    k, q = b.king(WHITE), b.king(BLACK)
    return {s for s in b.attacks(k) if F(s) == F(k) + (1 if F(q) > F(k) else -1)}


def held(side, along, kind=chess.ROOK):            # a rook's rank (R) or file (F), up to the first piece on each side
    def squares(b, line):
        r = only(b, kind, side)
        return {r} | {s for s in b.attacks(r) if along(s) == along(r)}
    return squares


def beside_both_pawns(b, line):                    # for each king the nearest such square that no pawn guards
    def nearest(side):
        free = [s for s in range(64) if all(dist(s, p) == 1 for p in chess.SquareSet(b.pawns)) and not b.attackers_mask(not side, s) & b.pawns]
        return min(free, key=lambda s: dist(s, line[0].king(side)))
    return {nearest(WHITE), nearest(BLACK)}


def short_side(b, line):
    p = F(only(b, chess.PAWN, WHITE))
    return {s for s in range(64) if (F(s) > p if p > 3 else F(s) < p)}


def stopped_by_bishop(b, line):                    # the square in front of a white pawn that Black's bishop guards
    return {p + 8 for p in b.pieces(chess.PAWN, WHITE)} & set(b.attacks(only(b, chess.BISHOP, BLACK)))


def room(b, line):                                 # every square Black's king could walk to if White stood still
    seen, todo, b = {b.king(BLACK)}, [b.king(BLACK)], b.copy()
    b.remove_piece_at(todo[0])
    while todo:
        new = {s for s in chess.SquareSet(chess.BB_KING_ATTACKS[todo.pop()]) if not b.attackers(WHITE, s)} - seen
        seen |= new
        todo += new
    return seen


def fence(b, line):                                # what the white rook on the rank next to Black's king holds of it
    return {s for r in b.pieces(chess.ROOK, WHITE) if abs(R(r) - R(b.king(BLACK))) == 1 for s in b.attacks(r) | chess.SquareSet([r]) if R(s) == R(r)}


def corner_of_bishop(b, line):                     # the corner of the bishop's colour that is nearest to Black's king
    light = is_light(only(b, chess.BISHOP, BLACK) if b.bishops else only(line[0], chess.BISHOP, BLACK))
    return {min((s for s in (chess.A1, chess.A8, chess.H1, chess.H8) if is_light(s) == light), key=lambda s: dist(s, b.king(BLACK)))}


def blocked(b, line):                              # the square in front of Black's pawn, when a knight stands there
    s = only(b, chess.PAWN, BLACK) - 8
    return {s} if b.piece_type_at(s) == chess.KNIGHT else set()


def ways_out(b, line):                             # where Black's knight can go. When it can go nowhere, the squares it would have
    s = only(b, chess.KNIGHT, BLACK)
    return set(free_squares(b, s) or b.attacks(s))


def line_to_queen(b, line):                        # the rank of Black's queen, when Black's king is on it or has to step on to it
    q, k = only(b, chess.QUEEN, BLACK), b.king(BLACK)
    to = {R(m.to_square) for m in b.legal_moves if m.from_square == k} if b.is_check() and R(k) != R(q) else {R(k)}
    return {s for s in range(64) if R(s) == R(q)} if to == {R(q)} else set()


def diagonal_to_knight(b, line):                   # from White's king to the knight, when it is two steps on a diagonal
    k, n = b.king(WHITE), only(b, chess.KNIGHT, BLACK)
    return {k, n} | set(chess.SquareSet.between(k, n)) if abs(F(k) - F(n)) == abs(R(k) - R(n)) == 2 else set()


def knight_and_king(b, line):                      # the two whose colours matter
    return {only(b, chess.KNIGHT, WHITE), b.king(BLACK)}


def guarded_by_pawn(b, line):
    return set(b.attacks(only(b, chess.PAWN, BLACK)))


MARKED = {
    "square-of-the-pawn": pawns_square, "opposition": between_kings, "key-squares": key_squares, "rook-pawn-draw": corner(False),
    "distant-opposition": between_kings, "outflanking": between_kings, "shouldering": shoulder,
    "reti-manoeuvre": lambda b, line: set(chess.SquareSet(b.pawns)), "trebuchet": beside_both_pawns,
    "lucena": held(WHITE, R), "philidor": held(BLACK, R), "rook-against-pawn": held(WHITE, R),
    "short-side-defence": short_side, "cutting-off-the-king": held(WHITE, F),
    "wrong-bishop": corner(False), "knight-against-rook-pawn": lambda b, line: {only(x, chess.KNIGHT, WHITE) for x in line[1:]},
    "two-bishops-mate": room, "opposite-bishops-fortress": stopped_by_bishop, "bishop-and-knight-mate": corner(True),
    # the short lessons
    "basic-queen": held(WHITE, R, chess.QUEEN), "basic-rook": fence, "basic-two-rooks": fence, "rook-against-bishop": corner_of_bishop,
    "two-knights-against-pawn": blocked, "rook-against-knight": ways_out, "queen-against-queen": line_to_queen,
    "pawn-against-knight": diagonal_to_knight, "knight-against-pawn": knight_and_king, "pawn-checklist": guarded_by_pawn,
}


def can_go(b, route, played, text):
    """One step is a legal move of a king, or a square that another piece attacks. A longer way is played in the main line or
    named in the text, and one piece that stands on it now can go all of it."""
    legs, on = list(zip(route, route[1:])), [s for s in route if b.piece_at(s)]
    if len(legs) == 1:
        return bool(b.piece_at(route[0])) and (chess.Move(*route) in b.legal_moves if route[0] in (b.king(WHITE), b.king(BLACK)) else route[1] in b.attacks(route[0]))
    if len(set(on)) != 1 or not (set(legs) <= played or names(route).replace(" ", ", ") in text):
        return False
    empty = chess.Board(None)
    for x, y in legs:
        empty.set_piece_map({x: b.piece_at(on[0])})
        if y not in empty.attacks(x):
            return False
    return True


def wrong_words(b, text, area, ends, squares, arrows):
    """Compares what the words name with what is marked. Returns a complaint or None."""
    square = chess.parse_square
    said, ways = [square(s) for s in re.findall(SQUARE, text)], {s for r in arrows for s in r}
    if not set(said) <= area | squares | ways:
        return "names a square that is not marked"
    if not squares <= set(said) or area and set(said) - ways not in (set(), area, set(ends)):
        return "names only some of the squares"
    if any(len(r) > 2 and r not in [said[i:i + len(r)] for i in range(len(said))] for r in arrows):
        return "does not name the way from its start to its end"
    ranks, files = {RANKS.index(x) for x in re.findall(r"(\w+) rank", text)}, {ord(x) - 97 for x in re.findall(r"\b([a-h])-file", text)}
    if ranks and ranks != {R(s) for s in area} or files and files != {F(s) for s in area}:
        return "names another line"
    if (ranks or files) and " from " not in text and len(area) % 8:
        return "speaks of a whole line, but the area is shorter"
    for colour, kind in re.findall(rf"\b(white|black) ({'|'.join(KINDS[1:])})\b", text):
        if not set(b.pieces(KINDS.index(kind), colour == "white")) & (area | {r[0] for r in arrows}):
            return f"but there is no {colour} {kind} in the area or at the start of the arrow"
    for kind, x, y in re.findall(rf"\b({'|'.join(KINDS[1:])})s? on ([a-h][1-8])(?: and ([a-h][1-8]))?", text):
        if any(b.piece_type_at(square(s)) != KINDS.index(kind) for s in (x, y) if s):
            return f"but there is no {kind} on {x} {y}"
    for verb, s in re.findall(r"\b(attacks|guards) (?:the \w+ on )?([a-h][1-8])", text):
        if not any(square(s) in b.attacks(r[0]) for r in arrows) or bool(b.piece_at(square(s))) != (verb == "attacks"):
            return f"but nothing {verb} {s}"


def malformed(m):
    """What the app would refuse to read. Returns a complaint or None."""
    kinds = [m[k] for k in ("area", "squares", "arrows") if k in m]
    area, squares, *arrows = [x.split(" ") for x in (m.get("area", "a1 a1"), m.get("squares", "a1"), *m.get("arrows", []))]
    if not {"from", "to"} <= set(m) <= {"from", "to", "area", "squares", "arrows", "spoken"}:
        return "missing or unknown fields"
    if not 1 <= len(kinds) <= 2 or [] in kinds:
        return "nothing, or three kinds of marks at once"
    if any(s not in chess.SQUARE_NAMES for x in (area, squares, *arrows) for s in x):
        return "a square that does not exist"
    if len(area) != 2 or any(len(r) < 2 for r in arrows):
        return "an area has two corners, and an arrow at least two squares"
    if len(set(squares)) != len(squares) or len(set(m.get("arrows", []))) != len(arrows):
        return "something twice"
    if not m.get("spoken", "-").strip():
        return "blank words"


def named_squares(lesson, text):
    """In a short lesson also the ones where a move ends, such as f2 in Qf2. The classic lessons name the square itself."""
    return re.findall(r"\b(?:[KQRBN][a-h]?[1-8]?x?)?([a-h][1-8])\b" if lesson in SHORT else SQUARE, text)


def marks():
    count = 0
    for l in lines():
        b, played, shown = chess.Board(l["fen"]), set(), {}
        line = [b.copy()]
        for k in l["line"]:
            m = b.push_san(k["move"])
            played.add((m.from_square, m.to_square))
            line.append(b.copy())
        for m in l["marks"]:
            wrong = malformed(m) or (None if max(shown, default=-1) < m["from"] <= m["to"] < len(line) else "no such steps, or they have marks already")
            if wrong:
                bad(l["id"], f"{wrong}: {json.dumps(m)}")
            else:
                shown.update({i: m for i in range(m["from"], m["to"] + 1)})
        if l["id"] == "square-of-the-pawn" and len(shown) != len(line):
            bad(l["id"], "the square of the pawn is not marked at every step")
        for i, m in shown.items():
            b, w, text = line[i], f"{l['id']} marks at step {i}", m.get("spoken", "")
            note = l["line"][i - 1]["note"] if i else l["said at the start"]
            ends, squares, *arrows = [[chess.parse_square(s) for s in x.split()] for x in [m.get("area", ""), m.get("squares", ""), *m.get("arrows", [])]]
            area, squares = rectangle(*ends) if ends else set(), set(squares)
            count += 1
            if not text and not note:
                bad(w, "neither the note nor `spoken` says what the marks show")
            for got in filter(None, (area, squares)):
                right = MARKED[l["id"]](b, line) if l["id"] in MARKED else set()
                if got != right:
                    bad(w, f"{names(sorted(got))} should be {names(sorted(right)) or 'nothing'}")
            for r in arrows:
                if not can_go(b, r, played, l["text"]):
                    bad(w, f"no piece can go {names(r)}")
                if chess.square_name(r[-1]) not in named_squares(l["id"], f"{note} {text}"):
                    bad(w, f"neither the note nor `spoken` names the end of {names(r)}")
            if l["id"] == "square-of-the-pawn":    # the arrow and its sentence show exactly when the king can step in
                k = b.king(WHITE)
                steps = [[k, x.to_square] for x in b.legal_moves if x.from_square == k and x.to_square in area and k not in area]
                if arrows != steps or re.findall("step in, from (..) to (..)", text) != [tuple(names(s).split()) for s in steps]:
                    bad(w, f"the king can step in: {[names(s) for s in steps]}")
            wrong = text and wrong_words(b, text, area, ends, squares, arrows)
            if wrong:
                bad(w, f"\"{text}\" {wrong}")
    notes.append(f"{count} steps have marks: what they show and say agrees with the position")


# ------------------------------------------------------------------ main
DATA = json.load(open(LESSONS, encoding="utf-8"))
APPROACH = json.load(open(APPROACHES, encoding="utf-8"))
CLAIMS = json.load(open(os.path.join(ROOT, "claims.json"), encoding="utf-8"))
LONGEST = json.load(open(os.path.join(ROOT, "longest.json")))
LESSON = {l["id"]: l for l in DATA["lessons"]}
SHORT = {a["id"]: a for a in APPROACH["shortLessons"]}
SENTENCES = re.compile(r"(?<=[.?!])\s+(?=[A-Z0-9])")


def explanation(l):
    return " ".join(l["paragraphs"] + [l["mistake"]])


def moves_to_mate(plies):
    return (abs(plies) + 1) // 2


def steps(a):
    """The steps of a short lesson. Those of a checklist have a question each."""
    return a["plan"] if "plan" in a else [f"{q['question']} {q['text']}" for q in a["questions"]]


def lines():
    """Every line that the app shows on a board: the main lines of the lessons, and the examples of the short ones."""
    for l in DATA["lessons"]:
        yield {"id": l["id"], **l["positions"][0], "line": l["line"], "marks": l["marks"], "said at the start": l["idea"], "text": explanation(l)}
    for a in APPROACH["shortLessons"]:
        yield {"id": a["id"], **a["example"], "said at the start": "", "text": " ".join([a["goal"], *steps(a), a["mistake"]])}


def places(a):
    return [f"{category}: {name}" for category, names_of in a["subcategories"].items() for name in names_of]


def texts(l):
    yield "idea", l["idea"]
    yield "explanation", explanation(l)
    for i, k in enumerate(l["line"]):
        yield f"note {i + 1}", k["note"]
    for i, p in enumerate(l["positions"]):
        yield f"title {i + 1}", p["title"]
        yield f"hint {i + 1}", p["hint"]


def short_texts(a):
    yield "goal", a["goal"]
    for i, s in enumerate(steps(a)):
        yield f"step {i + 1}", s
    yield "mistake", a["mistake"]
    for i, k in enumerate(a["example"]["line"]):
        yield f"note {i + 1}", k["note"]
    if "classicLessons" in a:
        yield "links", a["classicLessons"].get("note", "")


def all_texts():
    """Everything the player reads, by the lesson it is in. Links to classic lessons go by their first subcategory."""
    yield from ((l["id"], list(texts(l))) for l in DATA["lessons"])
    yield from ((a["id"], list(short_texts(a))) for a in APPROACH["shortLessons"])
    yield from ((places(x)[0], [("links", x["note"])]) for x in APPROACH["classicLessons"] if "note" in x)


def sentences_with(t, covered):
    """Each sentence of a text, with what of it is not covered."""
    at = 0
    for s in SENTENCES.split(t):
        at = t.index(s, at)
        yield s, " ".join("".join(" " if p else x for x, p in zip(s, covered[at:])).split())
        at += len(s)


def covered(lesson, t):
    """For each character of a text whether a check proves the statement it belongs to."""
    out = [False] * len(t)
    for c in CLAIMS["claims"]:
        if c["lesson"] == lesson and any(x[0] not in UNPROVEN for x in c["checks"]):
            for m in re.finditer(re.escape(c["quote"]), t):
                out[m.start():m.end()] = [True] * len(c["quote"])
    return out


def structure():
    groups = [g["id"] for g in DATA["groups"]]
    if len(set(groups)) != len(groups):
        bad("groups", "id")
    seen, fens, order = set(), {}, []
    for l in DATA["lessons"]:
        w = l["id"]
        if sorted(l) != ["group", "id", "idea", "line", "marks", "mistake", "name", "otherNames", "paragraphs", "positions"]:
            bad(w, "fields")
        if not re.fullmatch(r"[a-z]+(-[a-z]+)*", w) or w in seen:
            bad(w, "id")
        seen.add(w)
        if l["group"] not in groups:
            bad(w, "group")
        order.append(groups.index(l["group"]))
        if not 0 < len(l["idea"]) <= 90 or l["idea"].count(". ") > 1:
            bad(w, f"idea has {len(l['idea'])} characters")
        n = len(explanation(l).split())
        if not 60 <= n <= 120:
            bad(w, f"explanation has {n} words")
        if not l["mistake"].startswith("The typical mistake") or any("typical mistake" in p for p in l["paragraphs"]):
            bad(w, "the typical mistake must come last, in a field of its own")
        if not 2 <= len(l["paragraphs"]) <= 4:
            bad(w, f"{len(l['paragraphs'])} paragraphs")
        if any(p != p.strip() or p[-1:] not in tuple(".?!") for p in l["paragraphs"] + [l["mistake"]]):
            bad(w, "a paragraph that is not made of whole sentences")
        if not 2 <= len(l["positions"]) <= 5:
            bad(w, "number of positions")
        if not 4 <= len(l["line"]) <= 12:
            bad(w, f"{len(l['line'])} moves in the line")
        for i, p in enumerate(l["positions"]):
            v = f"{w} #{i + 1}"
            if sorted(set(p) - {"mateIn"}) != ["fen", "goal", "hint", "title"] or p["goal"] not in ("win", "draw"):
                bad(v, "fields")
            if len(p["title"].split()) > 6 or "\n" in p["hint"] or len(p["hint"]) > 90:
                bad(v, f"title or hint too long ({len(p['hint'])})")
            k = key(p["fen"])
            if k in fens:
                bad(v, "same position as " + fens[k])
            fens[k] = v
        for t in [l["name"], l["idea"], explanation(l)] + [p["hint"] + p["title"] for p in l["positions"]] + [k["note"] for k in l["line"]] + [m.get("spoken", "") for m in l["marks"]]:
            if re.search("[\u2013\u2014\u2026]", t):
                bad(w, "dash or ellipsis character in the text")
    if order != sorted(order):
        bad("lessons", "groups are mixed")


def same_for_a_player(fen):
    """The position in every form that is played in the same way: with the colours swapped, mirrored, and without pawns also turned."""
    b = chess.Board(fen)
    ways = [lambda x: x, chess.flip_horizontal]
    if not b.pawns:
        ways += [chess.flip_vertical, chess.rotate_180, chess.flip_diagonal, chess.flip_anti_diagonal, chess.rotate_90, chess.rotate_270]
    return {(x.board_fen(), "w" if x.turn else "b") for c in (b, b.mirror()) for x in map(c.transform, ways)}


def approaches():
    """The short lessons and the links: that everything they name is there, their form, and that the examples are new."""
    catalogue = json.load(open(os.path.join(UPSTREAM, "endgamedatabase.json"), encoding="utf-8"))["categories"]
    puzzles = json.load(open(os.path.join(UPSTREAM, "checkmate.json"), encoding="utf-8"))
    there = {f"{c['name']}: {s['name']}" for c in catalogue for s in c["subcategories"]}
    fens = [g["fen"] for c in catalogue for s in c["subcategories"] for g in s["games"]]
    known = {tuple(f.split()[:2]) for f in fens + sum(puzzles, []) + [p["fen"] for l in DATA["lessons"] for p in l["positions"]]}

    def linked(w, ids):
        if not ids or len(set(ids)) != len(ids) or not set(ids) <= set(LESSON):
            bad(w, f"lessons that do not exist, or one twice: {ids}")

    def written(w, *paragraphs):
        for p in paragraphs:
            if p != p.strip() or p[-1:] not in tuple(".?!"):
                bad(w, f"not made of whole sentences: {p}")

    if sorted(APPROACH) != ["classicLessons", "shortLessons", "version"] or len(SHORT) != len(APPROACH["shortLessons"]):
        bad("approaches", "fields, or an id twice")
    taken, longest = {}, 0
    for a in APPROACH["shortLessons"] + APPROACH["classicLessons"]:
        w = a.get("id") or places(a)[0]
        for p in places(a):
            if p not in there:
                bad(w, f"no such subcategory: {p}")
            if p in taken:
                bad(w, f"{p} has an approach already: {taken[p]}")
            taken[p] = w
        for t in [t for _, t in short_texts(a)] if "id" in a else [a.get("note", "")]:
            if re.search("[\u2013\u2014\u2026\u2018\u2019]", t):
                bad(w, "dash, ellipsis or curly apostrophe in the text")
    for x in APPROACH["classicLessons"]:
        w = places(x)[0]
        if sorted(set(x) - {"note"}) != ["lessons", "subcategories"]:
            bad(w, "fields")
        linked(w, x["lessons"])
        written(w, x.get("note", "."))
    for a in APPROACH["shortLessons"]:
        w, e = a["id"], a["example"]
        if sorted(set(a) - {"plan", "questions", "classicLessons"}) != ["example", "goal", "id", "mistake", "subcategories"] or ("plan" in a) == ("questions" in a):
            bad(w, "fields")
        if not re.fullmatch(r"[a-z]+(-[a-z]+)*", w) or w in LESSON:
            bad(w, "id")
        if len(steps(a)) != 3:
            bad(w, f"{len(steps(a))} steps")
        for q in a.get("questions", []):
            if sorted(q) != ["lessons", "question", "text"] or q["question"][-1:] != "?":
                bad(w, "a question without its fields or its question mark")
            linked(w, q["lessons"])
        if "classicLessons" in a:
            linked(w, a["classicLessons"]["lessons"])
            written(w, a["classicLessons"].get("note", "."))
        written(w, a["goal"], *steps(a), a["mistake"], *[k["note"] for k in e["line"] if k["note"]])
        # every text has these words, and the app sets them apart
        start = "The typical mistake "
        if not a["mistake"].startswith(start + "is "):
            bad(w, f"the mistake does not start with \"{start}is\"")
        n = len(" ".join([a["goal"], *steps(a), a["mistake"].removeprefix(start)]).split())
        longest = max(longest, n)
        if n > 100:
            bad(w, f"{n} words")
        if sorted(e) != ["fen", "goal", "line", "marks"] or not 1 <= len(e["line"]) <= 11:
            bad(w, f"fields of the example, or its {len(e['line'])} half-moves")
        if same_for_a_player(e["fen"]) & known:
            bad(w, "the example is a position of the catalogue, a mate puzzle or a position of a lesson, maybe mirrored or turned")
        b = chess.Board(e["fen"])
        if not b.is_valid() or b.is_game_over() or chess.popcount(b.occupied) > 7:
            bad(w, "the example is illegal, already over, or too large for the tablebase")
        elif result(b) != e["goal"]:
            bad(w, f"the goal of the example is {e['goal']} but the tablebase says {result(b)}")
        for i, k in enumerate(e["line"]):
            for s, left in sentences_with(k["note"], covered(w, k["note"])):
                if re.search("[a-h][1-8]", s) and re.search(r"\w", left):
                    bad(w, f"note {i + 1} names a move or a square, and no check proves it: {left}")
    notes.append(f"{len(taken)} of {len(there)} subcategories have an approach: {sum(len(places(a)) for a in APPROACH['shortLessons'])} one of {len(SHORT)} short lessons, {sum(len(places(x)) for x in APPROACH['classicLessons'])} links to classic ones")
    notes.append(f"the longest short lesson has {longest} words, and no example is one of {len(known)} positions that the app has")


def positions():
    rows = []
    for l in DATA["lessons"]:
        for i, p in enumerate(l["positions"]):
            v = f"{l['id']} #{i + 1}"
            b = chess.Board(p["fen"])
            if not b.is_valid() or b.is_game_over():
                bad(v, "illegal or already over")
                continue
            small = chess.popcount(b.occupied) <= 7
            plies = dtm(b) if small and p["goal"] == "win" else None
            fastest = None if plies is None else moves_to_mate(plies)
            if p.get("mateIn") != fastest or None in p.values():
                bad(v, f"mateIn is {p.get('mateIn')} but the tablebase says {fastest}")
            if not small:
                first = {}
                for m in list(b.legal_moves):
                    if b.piece_type_at(m.from_square) == chess.PAWN:
                        s = b.san(m); b.push(m); first[s] = proven(b, not b.turn, 4); b.pop()
                wins = [s for s, x in first.items() if x]
                if p["goal"] != "win" or len(wins) != 1:
                    bad(v, f"eight pieces, proven wins: {wins}")
                rows.append((v, p, "win (search)", wins, b.legal_moves.count(), None))
                keep = wins
            else:
                r = result(b)
                if r != p["goal"]:
                    bad(v, f"goal is {p['goal']} but the tablebase says {r}")
                keep = keepers(b)
                rows.append((v, p, r, keep, b.legal_moves.count(), query(b)))
                if r == "win" and abs(query(b)["dtz"]) > 100:
                    bad(v, "needs more than fifty moves without a capture or pawn move")
            # the hint must not name the target square of a good move, unless many moves are good
            if len(keep) <= 4:
                for s in keep:
                    if re.search(r"\b" + chess.square_name(b.parse_san(s).to_square) + r"\b", p["hint"]):
                        bad(v, f"the hint gives away {s}")
    return rows


def need(rows):
    """Does the position ask for the idea? Either at most a third of the moves keep the result, or plain play is shown to fail."""
    plain = {(x["lesson"], x["position"]): x for x in CLAIMS["plainPlay"]}
    hard = 0
    for v, p, r, keep, n, q in rows:
        lid, num = v.split(" #")
        x = plain.pop((lid, int(num)), None)
        if len(keep) * 3 <= n:
            hard += 1
            if x:
                bad(v, "plain play line is not needed")
            continue
        if not x:
            bad(v, f"{len(keep)} of {n} moves keep the result and no plain play line shows why the idea is needed: {keep}")
            continue
        b = chess.Board(p["fen"])
        side, start = b.turn, dtm(b)
        for s in x["line"].split():
            b.push_san(s)
        if final(b, side) == p["goal"] and (dtm(b) or 0) < start - 1:
            bad(v, f"plain play makes progress: mate in {dtm(b)} plies instead of {start}")
    for k in plain:
        bad(str(k), "plain play line without a position")
    notes.append(f"{hard} of {len(rows)} positions: at most a third of the legal moves keep the result; the others have a plain play line that fails")
    notes.append(f"{sum(len(k) == 1 for _, _, _, k, _, q in rows if q)} positions have exactly one correct first move")
    notes.append(f"{sum(q is None for *_, q in rows)} positions have eight pieces: the win is proven by search down to the tablebase")


# Defences that last much longer than the one in the line, but only because they give a piece away at once. The text says so.
LASTS_LONGER = {("rook-against-bishop", "Be5"): "Bd8"}


def main_lines():
    for l in lines():
        w = l["id"] + " line"
        b = chess.Board(l["fen"])
        side, goal = b.turn, l["goal"]
        for k in l["line"]:
            try:
                m = b.parse_san(k["move"])
            except ValueError as e:
                bad(w, f"{k['move']}: {e}")
                break
            if b.san(m) != k["move"]:
                bad(w, f"{k['move']} should be written {b.san(m)}")
            small = chess.popcount(b.occupied) <= 7
            if b.turn == side:
                judge(w, b, k["move"], goal)
            if small and b.turn == side and k["move"] not in keepers(b):
                bad(w, f"{k['move']} throws away the {goal}")
            if not small and b.turn == side:
                b.push(m); kept = goal == "win" and proven(b, side, 4); b.pop()
                if not kept:
                    bad(w, f"{k['move']} is not proven to keep the {goal}")
            if small and b.turn != side and goal == "win" and dtm(b) is not None:
                left = {x[1]: x[4] for x in query(b)["moves"]}
                longest = max(abs(d or 0) for s, d in left.items() if s != LASTS_LONGER.get((l["id"], k["move"])))
                if left[k["move"]] is not None and longest - abs(left[k["move"]]) > 8:
                    bad(w, f"defence {k['move']} loses {longest - abs(left[k['move']])} plies faster than the best one")
            if small and b.turn != side and goal == "draw" and result(b) != "draw":
                bad(w, "position is no longer a draw")
            b.push(m)
        if chess.popcount(b.occupied) <= 7 and final(b, side) != goal:
            bad(w, "does not end with the promised result")


def claims():
    said = dict(all_texts())
    for c in CLAIMS["claims"]:
        if not any(c["quote"] in t for _, t in said.get(c["lesson"], [])):
            bad(c["lesson"], f"quote not in the text: {c['quote'][:70]}")
        for x in c["checks"]:
            claim(f"{c['lesson']}: \"{c['quote'][:60]}\"", x)


def hints(rows):
    """Someone has decided which moves each hint can be taken to mean. All of them must keep the result."""
    said = {(h["lesson"], h["position"]): h for h in CLAIMS["hints"]}
    for v, p, r, keep, n, q in rows:
        lid, num = v.split(" #")
        h = said.pop((lid, int(num)), None)
        if not h or h["hint"] != p["hint"]:
            bad(v, "the hint is new or has changed: read it again and list the moves it can be taken to mean")
            continue
        wrong = [m for m in h["moves"].split() if m not in keep]
        if wrong or not h["moves"]:
            bad(v, f"the hint points to {wrong or 'no move'}, but the result is kept by {keep}")
        for m in h["moves"].split():
            judge(v, chess.Board(p["fen"]), m, p["goal"])
    for k in said:
        bad(str(k), "hint without a position")


def by_hand():
    """Everything that no check covers, sentence by sentence. Of a sentence that is covered in part, also what is left."""
    out = []
    for lesson, said in all_texts():
        mine = [c for c in CLAIMS["claims"] if c["lesson"] == lesson]
        meant = {f"hint {h['position']}": h["moves"] for h in CLAIMS["hints"] if h["lesson"] == lesson}
        for name, t in said:
            for s, left in sentences_with(t, covered(lesson, t)):
                if not re.search(r"\w", left):
                    continue
                because = [x[1] for c in mine if s in c["quote"] or c["quote"] in s for x in c["checks"] if x[0] == "fact"]
                out.append(f"{lesson} {name}: {s}" + (f" [not covered: {left}]" if left != s else "")
                           + (f" [taken to mean {meant[name]}]" if name in meant else "") + "".join(f" [source: {b}]" for b in because))
    return out


if __name__ == "__main__":
    t0 = time.time()
    structure()
    approaches()
    rows = positions()
    need(rows)
    main_lines()
    marks()
    claims()
    hints(rows)
    for fen, move in answers.keys() - judged:
        bad("engine-answers.jsonl", f"no lesson needs the answer for {move} in {fen}")
    manual = by_hand()
    if VERBOSE:
        for v, p, r, keep, n, q in rows:
            print(f"{v:34} {p['fen'].split()[1]} {p['goal']:4} {f'{len(keep):2}/{n:<2}' if q else 'search'} {'mate in ' + str(p['mateIn']) if 'mateIn' in p else '':11} {' '.join(keep[:4])}")
    if "--manual" in sys.argv:
        print("\nNo check covers these. Read them by hand:")
        for m in manual:
            print("  " + m)
    print()
    for n in notes:
        print("  " + n)
    long = sorted((p["mateIn"], v) for v, p, *_ in rows if "mateIn" in p)[::-1][:4]
    print("  longest wins to mate: " + ", ".join(f"{v} {n} moves" for n, v in long))
    print(f"\n{len(DATA['lessons'])} lessons, {len(rows)} positions, {len(SHORT)} short lessons, {len(CLAIMS['claims'])} claims, {len(CLAIMS['hints'])} hints, {len(manual)} sentences that no check covers (--manual)")
    print(f"{len(judged)} good moves that Stockfish judged")
    print(f"{len(used)} tablebase positions used, {asked} asked now, {time.time() - t0:.1f} s")
    if problems:
        print(f"\n{len(problems)} PROBLEMS")
        for x in problems:
            print("  - " + x)
        sys.exit(1)
    print("ALL CHECKS PASSED")
