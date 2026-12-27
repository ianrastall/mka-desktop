"""Checks the canvas host without a window: commands, the clock, and closing when the player goes.

    uv run --offline --no-project python canvases/tests/test_host.py GODOT SONG_FOLDER [ANOTHER_FOR_TUBE_CITY]
"""
import subprocess
import sys
import threading
import time
from pathlib import Path

godot, song, *city = sys.argv[1:]
canvases = Path(__file__).resolve().parents[1]
failed = []


def check(ok, what):
    print("ok  " if ok else "FAIL", what)
    if not ok:
        failed.append(what)


class Host:
    def __init__(self):
        self.lines = []
        self.p = subprocess.Popen([godot, "--headless", "--path", canvases, "res://host.tscn"], stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT, bufsize=0)
        threading.Thread(target=self.read, daemon=True).start()

    def read(self):
        for line in self.p.stdout:
            self.lines.append((time.perf_counter(), line.decode("utf-8", "replace").strip()))

    def say(self, *commands):
        self.p.stdin.write("".join(c + "|" for c in commands).encode())
        return time.perf_counter()

    def wait(self, start, after=0.0, limit=20):
        end = time.perf_counter() + limit
        while time.perf_counter() < end:
            for at, line in list(self.lines):
                if at > after and line.startswith(start):
                    return at, line
            time.sleep(0.002)
        return None, ""

    def drew(self, after, before):
        return [(at, float(l.split()[1])) for at, l in list(self.lines) if l.startswith("drew") and after < at < before]


h = Host()
h.say("song " + song)                                         # Before it is even up.
check(h.wait("ready")[0], "a song gets ready")
sent = h.say("time 10 1", "report 1")                         # Two commands in one write.
time.sleep(1.5)
seen = h.drew(sent + 0.5, sent + 1.5)
late = [at - sent + 10 - t for at, t in seen]
check(len(seen) > 30 and max(map(abs, late)) < 0.05, f"it follows the clock ({len(seen)} frames, off by {min(late):.4f} to {max(late):.4f} s)")
sent = h.say("time 100 1")
time.sleep(0.5)
check(h.drew(sent, sent + 0.5)[-1][1] > 100, "it jumps ahead")
sent = h.say("time 50 0")
time.sleep(0.5)
seen = h.drew(sent + 0.2, sent + 0.5)
check(seen and all(t == 50 for _, t in seen), "it stands still when paused")
sent = h.say("song C:/no such folder")
check(h.wait("error", sent)[0], "a folder without a map gives an error")
check(h.p.poll() is None and h.drew(time.perf_counter() - 0.2, time.perf_counter()), "and the old song stays")
if city:
    sent = h.say("song " + city[0], "time 20 1")
    check(h.wait("ready", sent)[0], "a song for Tube City takes its place")
    time.sleep(1.5)
    now = time.perf_counter()
    seen = [t for _, t in h.drew(now - 0.5, now)]
    check(len(seen) > 10 and seen[-1] > 20.5, "and is drawn on the clock")
    sent = h.say("song " + song, "time 30 1")
    check(h.wait("ready", sent)[0], "and a song for the solar system comes back")
    time.sleep(1.0)
    now = time.perf_counter()
    check(len(h.drew(now - 0.5, now)) > 10, "and is drawn")
    sent = h.say("next " + city[0])
    check(h.wait("prepared", sent)[0], "the song that comes next is made ready")
    time.sleep(0.3)
    now = time.perf_counter()
    seen = h.drew(sent, now)
    gaps = [b[0] - a[0] for a, b in zip(seen, seen[1:])]
    check(len(seen) > 10 and max(gaps) < 0.1 and seen[-1][1] > 31, f"while this one goes on (longest frame {max(gaps) * 1000:.0f} ms)")
    sent = h.say("song " + city[0], "time 0 1", "next " + song)
    at, line = h.wait("ready", sent)
    check(at and at - sent < 0.1, f"and is there at once ({(at or 0) - sent:.3f} s)")
    sent = h.say("song " + song, "time 5 1", "next")          # Before it was finished.
    check(h.wait("ready", sent)[0], "a song is shown that was still being made ready")
    sent = h.say("next " + city[0], "song C:/no such folder")
    check(h.wait("error", sent)[0] and h.wait("prepared", sent)[0], "a bad song in between does no harm")
h.say("quit")
check(h.p.wait(10) == 0, "it quits when told")

h = Host()
h.say("song " + song)
h.wait("ready")
h.p.stdin.close()
began = time.perf_counter()
check(h.p.wait(10) == 0, f"it closes when the player goes away ({time.perf_counter() - began:.2f} s)")
text = "\n".join(l for _, l in h.lines)
check("SCRIPT ERROR" not in text and "WARNING" not in text, "no script errors")
print("All passed" if not failed else f"{len(failed)} failed")
sys.exit(bool(failed))
