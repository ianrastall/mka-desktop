"""Puts into the map who is on when: `turns`, a list of [from, to, name], in seconds of the mix.

    python mix/turns.py STEMS SONG_FOLDER

One letter for each line of a song, in the order of the texts in lyrics/, and none of the words:
A Ad-Rock, D Mike D, M MCA, B Mike D and MCA, * all three, G the DJ, as for a voice that he plays from a record.
KNOWN songs are as the texts name them. The others were heard: a computer learned the three voices from the known songs and from
those in which they call each other by name. On songs it had not heard it was right in about 85 of 100 lines, so expect wrong ones.
Wherever the music plays and nobody raps for a measure or longer, Mix Master Mike is on.
"""
import json
import sys
from pathlib import Path

from lyrics_file import STARTS, TAKES

NAMES = {"A": ["Ad-Rock"], "D": ["Mike D"], "M": ["MCA"], "B": ["Mike D", "MCA"], "*": ["Ad-Rock", "Mike D", "MCA"], "G": ["Mix Master Mike"]}
KNOWN = {1, 11, 14}
LINES = {
    1: "* AAAAA DDDD MMMM *** DDDD MMMM AAAA ***** MMMM AAAA DDDD ***",
    2: "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
    3: "BBBB BBBB MMMMMMDMMMDMMDMDMMM BBBBBBB MMDDDDDDMMMMMM BBBB MMDDDMMDDDDMMMDDDMMDD DDDDDDD",
    4: "DDDMDDDMDMDMDM ** AAAAA MMMMMMMMMM DDAAAAAAMM MMMAMMDMMMAAAMMMM",
    5: "** AAADDDDMAAMM * MMMMAMMDDDAAA *** AAMMMMDDAAAM ***********",
    6: "********** AAAAAAAA MMMM DDDD ** AAAA MMMM DDDD AA ****** MMMM DDDD * AAAAA MMM **********",
    7: "GGGGGGGGGG",
    8: "MMMMMMMMM DDDDDD AAAAAA MMMMMMMM DDDDDD MMMMMMM AAAAAAAA DDDDDD MMMDMAA*",
    9: "AAAA DDDD MMMM AAAA DDDD MMMM",
    10: "AA DDDDD M DD MM A MMMMM AA DD AA DD MMMMM A M * MMMMDDMMM AAA MMM DADAMA*",
    11: "GGGGGG AAAAAAAAAAAAAAAAA DDDDDDDDDDDDDDDDDDDDD MMMMMMMMMMMMMMMMMMMMMMM",
    14: "M" * 48,
}


def main(stems, folder):
    path = Path(folder) / "map.json"
    song = json.loads(path.read_text(encoding="utf-8"))
    turns, wrong = [], []
    for k in range(14):
        rows = json.loads((Path(stems) / f"timed-{k:02}.json").read_text(encoding="utf-8"))
        letters = LINES.get(k + 1, "").replace(" ", "")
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
    path.write_text(json.dumps(song), encoding="utf-8", newline="\n")
    print({name: "%.0f s" % sum(b - a for a, b, n in song["turns"] if n == name) for names in "ADMG" for name in NAMES[names]}, len(song["turns"]), "turns")


if __name__ == "__main__":
    main(*sys.argv[1:])
