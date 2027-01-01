"""Long play: the real window plays an album from end to end, silently and in real time. Every ten seconds the memory, handles and
threads of the player and of its canvas are written down, and half a second after each song begins its window is photographed.

    python canvases/tools/quiet.py python tests/stage7_long.py --album <album> --out <folder> [--app <exe>] [--from S] [--for S]

quiet.py keeps the window off the screen. --for ends it early. It needs psutil.
"""
import argparse
import json
import pathlib
import subprocess
import sys
import time

import psutil

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from stage5_window import APP, Window  # noqa: E402

ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ask.add_argument('--album', required=True)
ask.add_argument('--out', type=pathlib.Path, required=True)
ask.add_argument('--app', default=str(APP))
ask.add_argument('--from', dest='start', type=float, default=0)
ask.add_argument('--for', dest='lasts', type=float, default=1e9)
a = ask.parse_args()
a.out.mkdir(parents=True, exist_ok=True)
found = json.loads(subprocess.run(['ffprobe', '-v', 'error', '-show_chapters', '-show_format', '-of', 'json', a.album], capture_output=True, encoding='utf-8', check=True).stdout)
songs = [(float(c['start_time']), c['tags']['title']) for c in found['chapters'] if float(c['start_time']) > a.start]
length = min(float(found['format']['duration']), a.start + a.lasts)

window = Window(a.app, (a.out / 'data').resolve(), a.album, '--seek', str(a.start), '--play')
assert window.wait(loaded=True), 'no window'
began = time.monotonic()
player = psutil.Process(window.proc.pid)
seen, failed, log = set(), [], open(a.out / 'log.txt', 'w', encoding='utf-8')


def say(text):
    print(text, flush=True)
    log.write(text + '\n')
    log.flush()


def canvas():
    return next((p for p in player.children(recursive=True) if p.name() == 'SophiaCanvas.exe'), None)


due = 10.0
while (at := time.monotonic() - began + a.start) < length + 5 and window.proc.poll() is None:
    if songs and at > songs[0][0] + 0.5:
        start, title = songs.pop(0)
        name = ''.join(c for c in title if c.isalnum())
        subprocess.run([sys.executable, pathlib.Path(__file__).with_name('capture_window.py'), str(player.pid), a.out / f'{int(start):05d}-{name}.png'], capture_output=True)
        say(f'{at:8.1f} {title}')
    if at - a.start >= due:
        due += 10.0
        c = canvas()
        row = []
        for p in filter(None, (player, c)):
            row.append(f'{p.memory_info().private / 1e6:7.0f} MB {p.num_handles():5d} handles {p.num_threads():3d} threads {p.cpu_times().user + p.cpu_times().system:7.1f} s')
        if c:
            seen.add(c.pid)
        say(f'{at:8.1f} ' + ' | '.join(row))
    time.sleep(0.05)
if window.proc.poll() is not None:
    failed.append(f'the player ended with {window.proc.returncode}')
else:
    code, seconds = window.close()
    if code:
        failed.append(f'closed with {code}')
    say(f'closed in {seconds:.2f} s')
if len(seen) != 1:
    failed.append(f'{len(seen)} canvas programs were used')
say('Passed' if not failed else 'FAILED: ' + '; '.join(failed))
sys.exit(bool(failed))
