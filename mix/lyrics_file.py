"""Writes lyrics.lrc, which the display reads, from the words of each song: given ones if there are any (time_words.py),
else heard ones (hear_words.py)."""
import json
import re
from pathlib import Path

HERE = Path(__file__).parent
STARTS = [float(v) for v in re.findall(r'^    \(([\d.]+), .*"[^"]+"\),$', (HERE / "make_mix.py").read_text(encoding="utf-8"), re.M)]
TAKES = [float(v) for v in re.findall(r'\("[^"]+", [\d.]+, ([\d.]+)\)', (HERE / "make_map.py").read_text(encoding="utf-8"))] + [2490.877]
WIDEST = 54          # Letters that fit between the figures in the corners.
assert len(STARTS) == 14 and len(TAKES) == 15


def stamp(t):
    return "%02d:%05.2f" % (t // 60, t % 60)


def in_lines(words):
    """Heard words come without lines."""
    lines, row = [], []
    for a, b, text, new, _ in words:
        if row and (a - row[-1][1] > .55 or len(row) >= 9 or new and len(row) >= 3 or row[-1][2][-1] in ".?!" and len(row) >= 2 or sum(len(w[2]) + 1 for w in row) + len(text) > 46):
            lines.append(row)
            row = []
        row.append((a, b, text))
    return lines + [row] if row else lines


def split(row):
    """A line too wide for the picture, cut near its middle, after a comma if there is one."""
    if len(" ".join(w[2] for w in row)) <= WIDEST:
        return [row]
    def cost(i):
        left = len(" ".join(w[2] for w in row[:i]))
        right = len(" ".join(w[2] for w in row[i:]))
        return abs(left - right) - (14 if row[i - 1][2][-1] in ",.?!;)" else 0)
    i = min(range(1, len(row)), key=cost)
    return split(row[:i]) + split(row[i:])


def write(stems, folder):
    lines, given = [], 0
    for k in range(14):
        known, heard = Path(stems) / f"timed-{k:02}.json", Path(stems) / f"words-{k:02}.json"
        if known.exists():
            given += 1
            rows = [part for row in json.loads(known.read_text(encoding="utf-8")) for part in split(row)]
        else:
            rows = in_lines(json.loads(heard.read_text(encoding="utf-8"))) if heard.exists() else []
        for row in rows:
            row = [(a + STARTS[k], b + STARTS[k], text) for a, b, text in row]
            row = [w for w in row if TAKES[k] <= w[0] < TAKES[k + 1]]
            if row:
                lines.append(row)
    lines.sort(key=lambda r: r[0][0])
    with open(Path(folder) / "lyrics.lrc", "w", encoding="utf-8", newline="\n") as f:
        for row in lines:
            f.write("[%s]%s <%s>\n" % (stamp(row[0][0]), " ".join("<%s>%s" % (stamp(a), w) for a, _, w in row), stamp(row[-1][1])))
    print(len(lines), "lines,", sum(map(len, lines)), "words;", given, "songs with given words")
