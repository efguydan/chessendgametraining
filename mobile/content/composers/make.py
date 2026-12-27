#!/usr/bin/env python3
"""Writes ../composers.json from M. Croitor's collection. The README in the folder above says how to run it."""
import collections
import json
import os
import re
import sqlite3
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CATALOGUE = os.path.join(HERE, "..", "..", "..", "code", "src", "static", "endgamedatabase.json")
CORRECTIONS = os.path.join(HERE, "..", "corrections.json")
RESULT = os.path.join(HERE, "..", "composers.json")

# What people have corrected, by FEN: a name with a year or None, or None to say nothing. It wins over the collection.
BY_HAND = {
    # J. Ulrichsen 1999, but N. Elkies had it in 1986.
    "2K5/8/2p5/8/1p6/1P6/8/6k1 w - - 0 1": None,
    # F. Dedrle 1924, but A. Sacconi had it in 1922.
    "8/8/1kpp4/8/2P5/2K5/8/8 w - - 0 1": None,
    # G. Reichhelm 1904, but E. Olly had it in 1895.
    "k7/P7/1P1p4/7p/2P3p1/6K1/8/8 w - - 0 1": None,
    # E. Pogosyants 1980, but G. Zakhodyakin had it in 1967.
    "4n3/8/4k3/PP6/K7/8/8/8 w - - 0 1": None,
    # E. Pogosyants 1970, but Y. Brenev had it in 1933.
    "3k4/1K6/8/8/6P1/8/6P1/8 w - - 0 1": None,
    # E. Pogosyants 1977, but D. Gurgenidze had it in 1974.
    "8/8/2PK4/1r6/8/8/8/kN6 w - - 0 1": None,
    # O. Frink or O. Trinks, 1923.
    "8/8/8/8/8/2K4B/5k1P/8 w - - 0 1": None,
    # L. Kayev or N. Kopaev, 1932.
    "3q4/1p6/k7/3N4/3K2pP/6P1/2P5/4R3 w - - 0 1": None,
    # 1902 or 1922.
    "8/1p6/8/7q/1Pk5/K5R1/1P3PN1/8 w - - 0 1": ("J. Sehwers", None),
}

# Entries to leave out, by their number (pid) in the collection.
DOUBTFUL = {
    3117: "a tournament",
    24143: "nobody is named",
    12110: "A. Arkhipkin, but the entries next to it, from the same source, have Y. Arkhipkin",
    15585: "A. Galejev, but the same pair is I. Galeev and A. Popov elsewhere",
    13265: "D. Blackburne, but only J.H. and S. Blackburne are known",
    12574: "N. Krogius in 1910, but the one who is known was born in 1930",
}

# Positions that explain theory have an author who shows them, and no composer. The collection marks many with this.
THEORY = "{te}"

# Its codes for textbooks, by Tattersall, Speelman, Capablanca, Fahrni, Averbakh and Berger. A composer's own book of
# studies is another matter.
TEXTBOOKS = {"ba01", "ba19", "bc01", "bd06", "bs36", "bt20"}

# These wrote manuals too. All entries of the first look like examples from them, and so do those of the second that
# have no source.
MANUALS = {("Euwe M", None), ("Cheron, A.", "?")}

# Whom an entry means, where its names do not follow the collection's own rule: "Surname I", with commas between.
ENTRIES = {
    "Batley W, Moses G, Orange J": ["W. Batley", "G. Moses", "J. Orange"],
    "Didukh S (after Botvinnik)": ["S. Didukh"],
    "Didukh S Hornecker S": ["S. Didukh", "S. Hornecker"],
    "Eisenstadt": ["M. Eisenstadt"],
    "Feigl M Lowy L": ["M. Feigl", "L. Löwy"],
    "Gurgenidze D, Kalandadze V, etc": ["D. Gurgenidze", "V. Kalandadze", "others"],
    "Herbstmann, A GorgievT": ["A. Herbstman", "T. Gorgiev"],
    "K. Betinysh": ["C. Behting"],
    "Pfeiffer": ["Pfeiffer"],
    "Reti, R MandlerA": ["R. Réti", "A. Mandler"],
}

# Spellings. The left side is the collection's name, put in our order. The composers' own spelling comes from the
# collection's list of composers.
SPELLING = {
    # From Russian and Armenian, where the collection writes for Dutch or German readers.
    "A. Beljavski": "A. Belyavsky",
    "A. Guljajev": "A. Gulyaev",
    "A. Gurvitch": "A. Gurvich",
    "A. Herbstmann": "A. Herbstman",
    "A. Manjakin": "A. Manyakhin",
    "A. Manveljan": "A. Manvelyan",
    "A. Selesniev": "A. Selezniev",
    "A. Sochniev": "A. Sochnev",
    "D. Kolodjakni": "D. Kolodyazhny",
    "E. Pogosjants": "E. Pogosyants",
    "E. Somov-Nasimovitch": "E. Somov-Nasimovich",
    "G. Amirjan": "G. Amiryan",
    "G. Kasparjan": "G. Kasparyan",
    "G. Lowenfisch": "G. Levenfish",
    "G. Slepjan": "G. Slepyan",
    "G. Zachodjakin": "G. Zakhodyakin",
    "J. Averbach": "Y. Averbakh",
    "J. Makletsov": "Y. Makletsov",
    "K. Sumbatjan": "K. Sumbatyan",
    "L. Kajev": "L. Kayev",
    "L. Palgujev": "L. Palguev",
    "N. Kopajev": "N. Kopaev",
    "S. Shigis": "S. Zhigis",
    "V. Jakimtsjik": "V. Yakimchik",
    "V. Jakontov": "V. Yakhontov",
    "V. Kaljagin": "V. Kalyagin",
    "V. Kitsigin": "V. Kichigin",
    "V. Kondratjev": "V. Kondratyev",
    "W. Kusmitschow": "V. Kuzmichev",
    "Y. Zemljanski": "Y. Zemlyansky",
    # Accents.
    "A. Cheron": "A. Chéron",
    "A. Koranyi": "A. Korányi",
    "D. Przepiorka": "D. Przepiórka",
    "E. Gamsjager": "E. Gamsjäger",
    "E. Janosi": "E. Jánosi",
    "E. Vlasak": "E. Vlasák",
    "F. Plonnings": "F. Plönnings",
    "G. Horning": "G. Hörning",
    "I. Bandzuch": "I. Bandžuch",
    "J. Dobias": "J. Dobiáš",
    "J. Hasek": "J. Hašek",
    "J. Kvicala": "J. Kvíčala",
    "J. Pasztor": "J. Pásztor",
    "J. Polasek": "J. Polášek",
    "J. Pospisil": "J. Pospíšil",
    "J. Rodriguez Ibran": "J. Rodríguez Ibrán",
    "J. Vancura": "J. Vančura",
    "K. Ebersz": "K. Ébersz",
    "K. Husak": "K. Husák",
    "L. Prokes": "L. Prokeš",
    "L. Sedlak": "L. Sedlák",
    "M. Dore": "M. Doré",
    "M. Garcia": "M. García",
    "M. Matous": "M. Matouš",
    "M. Sindelar": "M. Šindelář",
    "P. Benno": "P. Bennó",
    "R. Reti": "R. Réti",
    "V. Bunka": "V. Buňka",
    "V. Kosek": "V. Košek",
    "W. Schonmann": "W. Schönmann",
    "Z. Maricic": "Z. Maričić",
    # Slips, and names in several parts.
    "A. Kramer": "A. Kraemer",
    "D. Gurtgenidze": "D. Gurgenidze",
    "H. De_Limburg_Stirum": "H. de Limburg Stirum",
    "H. Van der Heijden": "H. van der Heijden",
    "J. De Villeneuve Esclapon": "J. de Villeneuve-Esclapon",
    "K. Hanneman": "K. Hannemann",
    "R. Capablanca": "J.R. Capablanca",
    "W. Von Holzhausen": "W. von Holzhausen",
    "Y. Akobia": "I. Akobia",
}

# When composers lived whose entries have a year outside of their life. Such a year is left out.
LIVED = {
    "E. Freeborough": (1830, 1896),
    "E. Lequesne": (1815, 1887),
    "D. Petrov": (1909, 1987),
    "G. Zakhodyakin": (1912, 1982),
    "J. Drtina": (1834, 1907),
    "J. Dufresne": (1829, 1893),
    "J. Vančura": (1898, 1921),
    "K. Hannemann": (1903, 1981),
    "L. Mitrofanov": (1932, 1992),
    "N. Grigoriev": (1895, 1938),
    "T. Gorgiev": (1910, 1976),
    "V. Kondratyev": (1946, 2001),
    "V. Platov": (1881, 1952),
    "V. Yakimchik": (1909, 1977),
}
YOUNGEST = 13

# Stands for "unknown" in the collection, whoever the composer is.
PLACEHOLDER_YEAR = 1792

# "{pl}" in an entry's source marks a position that somebody else had composed before.
ANTICIPATED = "{pl}"

# Published after the composer had died, so the year says little.
POSTHUMOUS = "{ph}"

GOALS = {"White wins": "w", "Draw": "draw"}


def rows(board):
    return ["".join("." * int(c) if c.isdigit() else c for c in row) for row in board.split("/")]


def other(side):
    return {"w": "b", "b": "w"}.get(side, side)


def forms(fen):
    """The position itself, mirrored from left to right, and both with the colours swapped. Each is the board, who is
    to move, and whether the colours are swapped. Empty for a FEN with a mistake."""
    board, side = (fen.split() + ["", ""])[:2]
    board = rows(board)
    if len(board) != 8 or any(len(row) != 8 for row in board) or side not in ("w", "b"):
        return []
    mirrored = [row[::-1] for row in board]
    swapped = [[row.swapcase() for row in b[::-1]] for b in (board, mirrored)]
    return [("/".join(b), side, False) for b in (board, mirrored)] + [("/".join(b), other(side), True) for b in swapped]


def people(author):
    """The composers in an entry, such as ["E. Pogosyants"] for "Pogosjants E"."""
    if author in ENTRIES:
        return ENTRIES[author]
    author = re.sub(r"\([^)]*\)", "", author).replace("\\'", "'")
    author = " ".join(author.split()).replace(" ,", ",").strip(" ,")
    # "Surname, I." and "Surname, Name", which are always one person.
    single = re.fullmatch(r"([^,&]+), (?:([A-Z])\.|([A-Z])[a-z]+)", author)
    names = [f"{single[2] or single[3]}. {single[1]}"] if single else [name(n) for n in re.split(r", | & ", author)]
    return [SPELLING.get(n, n) for n in names]


def name(words):
    # "Surname I", with the letters of two names together, except for "Lasker Em" and "Lasker Ed".
    last = re.fullmatch(r"(.+) ([A-Z]{1,2}|E[dm])", words)
    if last:
        initials = last[2] if last[2] in ("Ed", "Em") else ".".join(last[2])
        return f"{initials}. {last[1]}"
    # "Name Surname" and "I.Surname".
    first = re.fullmatch(r"([A-Z])(?:[a-z]+ |\. ?)(.+)", words)
    if not first:
        raise ValueError(f"no rule for the name {words!r}")
    return f"{first[1]}. {first[2]}"


def joined(names):
    if len(names) > 2:
        return f"{names[0]} and others"
    initials, surnames = zip(*(n.rsplit(". ", 1) if ". " in n else ("", n) for n in names))
    if len(names) == 2 and surnames[0] == surnames[1]:
        return f"{initials[0]}. and {names[1]}"
    return " and ".join(names)


def year(date, source, names):
    number = re.match(r"\d{4}", date)
    if not number or int(number[0]) in (0, PLACEHOLDER_YEAR) or POSTHUMOUS in source:
        return None
    value = int(number[0])
    for n in names:
        born, died = LIVED.get(n, (0, 9999))
        if not born + YOUNGEST <= value <= died:
            return None
    return value


def is_common_knowledge(position):
    """Too simple for anybody to have composed it, or known for centuries."""
    board = position["fen"].split()[0]
    white = "".join(sorted(c for c in board if c.isupper()))
    black = "".join(sorted(c.upper() for c in board if c.islower()))
    if len(white + black) <= 3 or {white, black} == {"KN", "KR"}:
        return True
    # P. Stamma had the win of a knight against a rook's pawn in 1737.
    on_the_edge = any((row[0] + row[-1]).upper().strip(".KN") for row in rows(board))
    return {white, black} == {"KN", "KP"} and on_the_edge and position["target"] == "checkmate"


def why_not(pid, author, source, study_goal, goal):
    """The reason to leave an entry out, or None."""
    if pid in DOUBTFUL:
        return "doubtful name"
    if ANTICIPATED in source:
        return "composed by somebody else before"
    if study_goal not in (None, goal):
        return "the study has another goal"
    if THEORY in source or TEXTBOOKS & set(re.findall(r"\w+", source)) or MANUALS & {
        (author, None), (author, source.strip())
    }:
        return "theory"
    return None


def composers(collection, catalogue):
    entries = collections.defaultdict(list)
    for pid, fen, author, date, source, goal in collection:
        for board, side, is_swapped in forms(fen):
            winner = GOALS.get(goal)
            entries[board, side].append((pid, author, date, source, other(winner) if is_swapped else winner))

    result, left_out = {}, collections.Counter()
    for position in catalogue:
        fen, side = position["fen"], position["fen"].split()[1]
        if fen in BY_HAND:
            if BY_HAND[fen]:
                result[fen] = BY_HAND[fen]
            else:
                left_out["corrected by hand"] += 1
            continue
        goal = "draw" if position["target"] == "draw" else side
        found = []
        reasons = []
        for pid, author, date, source, study_goal in dict.fromkeys(entries["/".join(rows(fen.split()[0])), side]):
            reason = why_not(pid, author, source, study_goal, goal)
            if not reason and is_common_knowledge(position):
                reason = "common knowledge"
            if reason:
                reasons.append(reason)
            else:
                names = people(author)
                found.append((year(date, source, names), joined(names)))
        if found:
            # The earliest, and one without a year only if there is no other.
            when, who = min(found, key=lambda entry: entry[0] or 9999)
            result[fen] = (who, when)
        else:
            left_out[reasons[0] if reasons else "not in the collection"] += 1
    return result, left_out


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: python3 make.py <the collection's .sqlite file>")
    database = sqlite3.connect(f"file:{sys.argv[1]}?mode=ro", uri=True)
    # A few texts are not valid UTF-8.
    database.text_factory = lambda text: text.decode("utf-8", "replace")
    # Only this table. The file also has tables about the users of its website.
    collection = list(database.execute("select pid, fen, author, date, source, stipulation from endgame order by pid"))
    with open(CATALOGUE, encoding="utf-8") as file:
        categories = json.load(file)["categories"]
    catalogue = [game for c in categories for s in c["subcategories"] for game in s["games"]]
    # A study has to ask for what the app asks for, which may not be upstream's goal.
    with open(CORRECTIONS, encoding="utf-8") as file:
        corrections = json.load(file)["corrections"]
    for position in catalogue:
        goal = corrections.get(position["fen"], {}).get("goal")
        if goal:
            position["target"] = {"win": "checkmate", "draw": "draw"}[goal]

    result, left_out = composers(collection, catalogue)
    unknown = BY_HAND.keys() - {position["fen"] for position in catalogue}
    if unknown:
        sys.exit(f"not in the catalogue: {unknown}")

    def line(fen):
        who, when = result[fen]
        entry = {"name": who} if when is None else {"name": who, "year": when}
        return f"    {json.dumps(fen)}: {json.dumps(entry, ensure_ascii=False)}"

    with open(RESULT, "w", encoding="utf-8") as file:
        file.write('{\n  "version": 1,\n  "composers": {\n' + ",\n".join(map(line, result)) + "\n  }\n}\n")
    print(f"{len(result)} of {len(catalogue)} positions have a composer, {sum(1 for _, y in result.values() if y)} a year")
    for reason, count in left_out.most_common():
        print(f"{count} without one: {reason}")


if __name__ == "__main__":
    main()
