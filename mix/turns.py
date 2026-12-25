"""Puts into the map who is on when: `turns`, a list of [from, to, name], in seconds of the mix.

    python mix/turns.py STEMS SONG_FOLDER [LIST]

LIST is a text file for corrections by hand, with the time, the letter and the words of every line. It is written if it is not
there, and read if it is: then its letters count, and not those below. It holds the words, so it stays out of Git.

One letter for each line of a song, in the order of the texts in lyrics/, and none of the words:
A Ad-Rock, D Mike D, M MCA, B Mike D and MCA, * all three, G the DJ, as for a voice that he plays from a record.
KNOWN songs are as the texts name them. The others were heard, by the print of the voice (see hear_men.py), by how high it is, MCA
the deepest and Ad-Rock the highest, and by who is called on. On known songs, without being told, that was right in 87 to 100 of
100 lines, so expect some wrong ones. This says who leads a line. Who else is on in it, beat by beat, hear_men.py adds.
Wherever the music plays and nobody raps for a measure or longer, Mix Master Mike is on.
"""
import json
import re
import sys
from pathlib import Path

from lyrics_file import STARTS, TAKES

NAMES = {"A": ["Ad-Rock"], "D": ["Mike D"], "M": ["MCA"], "B": ["Mike D", "MCA"], "*": ["Ad-Rock", "Mike D", "MCA"], "G": ["Mix Master Mike"]}
KNOWN = {1, 11, 14}
LINES = {
    1: "* AAAAA DDDD MMMM *** DDDD MMMM AAAA ***** MMMM AAAA DDDD ***",
    2: "D" * 40,
    3: "BBBBBBBBMDMMDMDMMMDMMDMDMDMBBBBBBBMMDDDDDDMMMMMMBBBBDMDDMDMMDDMDMDMDMDMDDDDDDDDD",
    4: "AADMDDAMDMDMMA**AAMMMMMMMMMMMMDDDDDDDDDMMMMMAMMDMMMMDDMAMM",
    5: "**AADDDDDMDAMM*MMDMAMMDDDAAM***AAMMMMDDAAMM***********",
    6: "**********DDDDMMAAMMMMDDDA**AAAAMMMMDDDDAA******MMMMDDDD*MAAAMMMM**********",
    7: "GGGGGGGGGG",
    8: "AMMMMMMMMDDDDDDAAAAAAMMMMMMDMDDDDDAMMMMMMMAAAAAAAADDDDDDDMADDDA*",
    9: "AAAA DDDD MMMM AAAA DDDD MMMM",
    10: "AADADDDMDDMMAMAAMAAADDDADDMMMDDAM*MMMMDDMMMAAAMMMDMDMMD*",
    11: "GGGGGG AAAAAAAAAAAAAAAAA DDDDDDDDDDDDDDDDDDDDD MMMMMMMMMMMMMMMMMMMMMMM",
    14: "M" * 48,
}


def read_list(path):
    """The letters of each song, as they stand in the list."""
    found, k = {}, None
    for n, line in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
        if head := re.match(r"=+ *(\d+)\b", line):
            k = int(head[1])
            found[k] = ""
        elif k and (row := re.match(r"\s*\d+:\d\d\s+(\S+)", line)):
            letter = row[1].upper()
            if letter not in NAMES:
                sys.exit("%s, line %d: %s is none of %s" % (path.name, n, row[1], " ".join(NAMES)))
            found[k] += letter
    return found


def letters_of(by_hand=None):
    """The letters of each song: from the list, if there is one, and else from LINES."""
    lines = read_list(Path(by_hand)) if by_hand else LINES
    return {k: v.replace(" ", "") for k, v in lines.items()}


def write_list(path, stems, titles):
    out = ["Who is on, line by line. Change the letter after the time, save the file, and leave the rest as it is.", "",
           "A  Ad-Rock", "D  Mike D", "M  MCA", "B  Mike D and MCA", "*  all three", "G  Mix Master Mike", ""]
    for k in range(14):
        letters = LINES.get(k + 1, "").replace(" ", "")
        if letters:
            out += ["", "=== %d %s (%s)" % (k + 1, titles[k], "from your lyrics" if k + 1 in KNOWN else "worked out, please check"), ""]
            rows = json.loads((Path(stems) / f"timed-{k:02}.json").read_text(encoding="utf-8"))
            for row, letter in zip(rows, letters, strict=True):
                t = int(row[0][0] + STARTS[k])
                out.append("%02d:%02d  %s  %s" % (t // 60, t % 60, letter, " ".join(w[2] for w in row)))
    path.write_text("\n".join(out) + "\n", encoding="utf-8-sig", newline="\r\n")


def main(stems, folder, by_hand=None):
    path = Path(folder) / "map.json"
    song = json.loads(path.read_text(encoding="utf-8"))
    if by_hand and not Path(by_hand).exists():
        write_list(Path(by_hand), stems, list(dict.fromkeys(s["name"] for s in song["sections"])))
    lines = letters_of(by_hand)
    turns, wrong = [], []
    for k in range(14):
        rows = json.loads((Path(stems) / f"timed-{k:02}.json").read_text(encoding="utf-8"))
        letters = lines.get(k + 1, "")
        if len(rows) != len(letters):
            wrong.append("song %d has %d lines and %d letters" % (k + 1, len(rows), len(letters)))
            continue
        for row, letter in zip(rows, letters):
            # A line is one turn, unless the voice rests in it.
            spans = []
            for a, b in ((w[0] + STARTS[k], w[1] + STARTS[k]) for w in row):
                if spans and a - spans[-1][1] < 0.5:
                    spans[-1][1] = max(b, spans[-1][1])
                else:
                    spans.append([a, b])
            turns += [[round(max(a, TAKES[k]), 3), round(min(b, TAKES[k + 1]), 3), name] for a, b in spans for name in NAMES[letter] if a < TAKES[k + 1] and b > TAKES[k]]
    if wrong:
        sys.exit("; ".join(wrong))
    beats = song["beats"]
    sung = sorted(t[:2] for t in turns)
    free, end = [], 0.0
    for a, b in sung + [[song["length"], song["length"]]]:
        beat = [t for t in beats if end + 0.05 < t < a - 0.05]
        if len(beat) >= 4:
            free.append([round(beat[0] - 0.02, 3), round(a, 3), "Mix Master Mike"])
        end = max(end, b)
    song["turns"] = sorted(turns + free)
    song.pop("men", None)              # Heard with the lines as they were: hear_men.py does it again.
    path.write_text(json.dumps(song), encoding="utf-8", newline="\n")
    print({name: "%.0f s" % sum(b - a for a, b, n in song["turns"] if n == name) for names in "ADMG" for name in NAMES[names]}, len(song["turns"]), "turns")


if __name__ == "__main__":
    main(*sys.argv[1:])
