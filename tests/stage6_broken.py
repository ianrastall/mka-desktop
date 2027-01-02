"""Broken and foreign files: what the core makes of damaged albums and cue data, and what the canvases do with cues that pass its checks
but hold extreme values. Nothing may crash, hang or give a script error.

    python tests/stage6_broken.py GODOT [--seed N] [--maps N] [--damaged N]

It makes its own albums in build/broken-SEED, from silence. It needs ffmpeg and the Release build.
"""
import argparse
import base64
import json
import pathlib
import random
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
CLI = ROOT / 'build' / 'windows-msvc-release' / 'bin' / 'sophia-cli.exe'
LONG = 40.0
failed = []


def check(ok, what):
    print('ok  ' if ok else 'FAIL', what)
    if not ok:
        failed.append(what)


def core(album, name, *more):
    """Opens an album in the core and reads its cues and extras. Gives the events, or None for a crash or a hang."""
    commands = [f'open {album}', 'settle', f'maps {WORK / "out" / name}', 'extras', *more, 'quit']
    try:
        p = subprocess.run([CLI, '--data', WORK / 'store' / name, '--ao', 'null'], input='\n'.join(commands) + '\n', capture_output=True,
                           encoding='utf-8', errors='replace', timeout=60)
    except subprocess.TimeoutExpired:
        return None
    if p.returncode:
        return None
    return [json.loads(line) for line in p.stdout.splitlines() if line.startswith('{')]


def maps_of(events):
    return next((e for e in events or [] if e['ev'] == 'maps'), None)


def album(cues, name):
    """The silent album with cue data beside it, as text or bytes."""
    path = WORK / 'albums' / f'{name}.sofi'
    if not path.exists():
        shutil.copyfile(WORK / 'whole.sofi', path)
    path.with_suffix('.cues.json').write_bytes(cues if isinstance(cues, bytes) else cues.encode('utf-8'))
    return path


def rows(count, long, fill=None):
    return base64.b64encode(bytes(random.randrange(256) if fill is None else fill for _ in range(count * long))).decode()


def random_map(r):
    """Anything that the checks of the core let through."""
    length = r.choice([4.0, 5.0, 7.5, LONG, LONG, LONG])
    t = lambda: r.choice([-1.0, 0.0, length, length + 1.0, r.uniform(-1, length + 1)])
    pair = lambda: sorted((t(), t()))
    many = lambda most: range(r.choice([0, 1, 2, r.randrange(most)]))
    share = lambda: r.choice([0.0, 1.0, r.random()])
    m = {'length': length, 'title': r.choice(['', 'x' * 3000, 'a|b\n"\\'])}
    if r.random() < 0.6:
        m['canvas'] = r.choice(['tube_city', 'tube_city', 'space_time', '../x', 'no such'])
    if r.random() < 0.7:
        m['measures'] = [t() for _ in many(60)]                       # In no order, with some twice.
    if r.random() < 0.7:
        m['beats'] = sorted({t() for _ in many(200)})
    if r.random() < 0.7:
        m['sections'] = [dict(start=a, end=b, intensity=share(), voice=r.random() < 0.5, alike=r.choice(['', 'a', 'b'])) for a, b in (pair() for _ in many(20)) if b > a]
    if r.random() < 0.7:
        m['drums'] = [[t(), r.choice(['kick', 'snare', 'fill', 'crash', 'hat', '', 'odd']), share()] for _ in many(300)]
    if r.random() < 0.7:
        m['notes'] = [[t(), r.choice([0.0, 36000.0, r.random()]), r.choice([-1e4, 1e4, 0, r.uniform(20, 100)]), share(), r.choice(['bass', 'high', 'synth', ''])] for _ in many(300)]
    if r.random() < 0.6:
        m['voice'] = [pair() for _ in many(20)]
    if r.random() < 0.7:
        m['big'] = [[t(), share()] for _ in many(40)]
    if r.random() < 0.5:
        stops = []
        for _ in many(12):
            a, b = pair()
            stop = {'at': a}
            if r.random() < 0.6:
                stop['to'] = b
            kind = r.random()
            if kind < 0.6:
                stop['body'] = r.choice(['Saturn', 'Jupiter', 'Earth', 'Pluto', 'Neptune', 'Nowhere', '', 'Venus'])
                if r.random() < 0.4:
                    stop['moon'] = r.choice(['Rhea', 'Moon', 'Io', 'Nothing'])
            elif kind < 0.8:
                stop['to'], stop['float'] = b, True
            else:
                stop['sun'] = True
            for key, value in (('turn', r.choice([-1, 1])), ('rings', True), ('gap', t()), ('fall', t()), ('out', {r.choice(['Venus', 'Nowhere']): t()})):
                if r.random() < 0.2:
                    stop[key] = value
            stops.append(stop)
        m['route'] = stops
    if r.random() < 0.4:
        m['sound'] = dict(rate=60, lanes=16, rows=rows(r.choice([0, 1, int(length * 60)]), 16))
    if r.random() < 0.5:
        m['bass'] = dict(rate=100, rows=rows(r.choice([0, 1, int(length * 100)]), 2))
    if r.random() < 0.4:
        m['rise'] = dict(per_beat=8, wide=64, rows=rows(r.choice([0, 1, 30]), 64))
    if r.random() < 0.5:
        m['bars'] = dict(rate=30, lanes=96, rows=rows(r.choice([0, 1, 2, int(length * 30)]), 96))
    if r.random() < 0.5 and m.get('sections'):
        m['looks'] = [dict({k: [share(), share(), share()] for k in ('line', 'bass', 'kick', 'snare', 'hat', 'high')}, few=r.random() < 0.5) for _ in m['sections']]
    if r.random() < 0.5:
        m['show'] = dict(names=r.random() < 0.7, speed=r.random() < 0.7, running=r.random() < 0.5, frame=r.choice(['', 'line', 'plain', 'odd']),
                         words=[dict(text=r.choice(['', 'word', 'w' * 1000, 'a\nb']), **{'from': a, 'to': b}) for a, b in (pair() for _ in many(10))])
        if r.random() < 0.5:
            m['show']['fade'] = [r.choice([0, 600]), r.choice([0, 600])]
    if r.random() < 0.7:
        looks = [dict(wall=r.choice(['waves', 'shards', 'odd', '']), tones=[[share(), share(), share()] for _ in range(10)]) for _ in range(r.randrange(5))]
        m['city'] = dict(looks=looks, tints=[[share(), share(), share()] for _ in many(5)], floods=[r.randrange(10) for _ in many(5)])
        if looks:
            m['city']['when'] = sorted([t(), r.randrange(len(looks))] for _ in many(5))
        for key, value in (('depth', r.choice([0.1, 4])), ('turn', r.choice([0.1, 4])), ('low', r.choice([0.1, 4]))):
            if r.random() < 0.4:
                m['city'][key] = value
        m['city']['speed'] = [[a, r.choice([1, 4])] for a in sorted({t() for _ in many(6)})]
        m['city']['spin'] = [[a, b, r.choice([0, 45])] for a, b in (pair() for _ in many(4)) if b > a]
        m['city']['calm'] = [[a, b, share()] for a, b in (pair() for _ in many(4)) if b > a]
    return m


ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ask.add_argument('godot')
ask.add_argument('--seed', type=int, default=1)
ask.add_argument('--maps', type=int, default=120)
ask.add_argument('--damaged', type=int, default=120)
a = ask.parse_args()
WORK = ROOT / 'build' / f'broken-{a.seed}'
random.seed(a.seed)
if WORK.exists():
    shutil.rmtree(WORK)
(WORK / 'albums').mkdir(parents=True)
subprocess.run(['ffmpeg', '-v', 'error', '-f', 'lavfi', '-i', f'anullsrc=r=96000:cl=stereo:d={LONG}', '-c:a', 'flac', '-sample_fmt', 's32', '-bits_per_raw_sample', '24', WORK / 'silence.mka'], check=True)

# ---- Cue data that is not what it should be: the album plays, and the reason is told in a few words.
good = json.dumps({'length': LONG, 'measures': [0, 2, 4]})
wrap = lambda songs, version=1, **more: json.dumps({'format': 'mka-cues', 'version': version, 'duration': LONG, 'songs': songs, **more})
one = {'start': 0, 'map': json.loads(good)}
refused = {
    'empty': '', 'blank': '  \n', 'text': 'Hello', 'number': '7', 'null': 'null', 'list': '[1, 2]', 'text_in_quotes': '"cues"', 'binary': bytes(range(256)) * 20,
    'half': good[:20], 'utf16': good.encode('utf-16'), 'deep': '[' * 100000, 'other_format': json.dumps({'format': 'srt', 'version': 1, 'songs': []}),
    'newer': wrap([one], 2), 'no_songs': wrap([]), 'songs_no_list': wrap(7), 'other_recording': wrap([one], duration=LONG + 9), 'endless': good.replace('40.0', '1e999'),
    'negative': good.replace('40.0', '-3'), 'words': good.replace('40.0', '"long"'), 'after_the_end': wrap([{**one, 'start': LONG + 5}]),
    'too_long': wrap([{**one, 'start': 20}]),
    'too_many_songs': wrap([one] * 1001),
    'too_many_cues': json.dumps({'length': LONG, 'measures': [0] * 200001}),
    'too_long_title': json.dumps({'length': LONG, 'title': 'x' * 4097}),
}
taken = {'plain': good, 'version_0': wrap([one], 0), 'version_1': wrap([one]), 'bom': b'\xef\xbb\xbf' + good.encode(), 'extra': wrap([{**one, 'more': {'x': [1]}}], author='me')}


def cue_file(item):
    name, text = item
    return name, core(album(text, name), name, 'play', 'settle', 'sleep 1500', 'status')


folder = WORK / 'song'
folder.mkdir()
subprocess.run(['ffmpeg', '-v', 'error', '-i', WORK / 'silence.mka', '-c:a', 'pcm_s24le', folder / 'song.wav'], check=True)
(folder / 'map.json').write_text(good)
(folder / 'lyrics.lrc').write_text('[00:01.00]<00:01.00>One <00:02.00>two\n[00:03.00]Three\n')
subprocess.run([sys.executable, ROOT / 'mix' / 'pack_sophia.py', WORK / 'whole.sofi', folder], check=True, stdout=subprocess.DEVNULL)
with ThreadPoolExecutor(6) as pool:
    for name, events in pool.map(cue_file, {**refused, **taken}.items()):
        said = maps_of(events)
        plays = any(e['ev'] == 'status' and e['state'] == 'playing' for e in events or [])
        if name in refused:
            reason = (said or {}).get('error', '')
            check(plays and reason and len(reason) < 200, f'{name}: refused, the music plays ({reason})')
        else:
            check(plays and said and len(said.get('list', [])) == 1, f'{name}: taken ({(said or {}).get("error", "")})')

# ---- Damaged files: bytes changed, cut off or doubled in what surrounds the sound.
whole = (WORK / 'whole.sofi').read_bytes()
events = core(WORK / 'whole.sofi', 'whole')
extras = next((e for e in events or [] if e['ev'] == 'extras'), {})
check(maps_of(events) and len(maps_of(events)['list']) == 1, f'the whole Sophia file is read ({json.dumps(extras)[:160]})')


for suffix in ('.strophe', '.mka', '.mp3', '.sofi.wav'):
    legacy = WORK / ('whole' + suffix)
    legacy.write_bytes(whole)
    old = core(legacy, suffix[1:])
    check(any(e.get('command') == 'open' and e.get('status') == -7 for e in old or []) and not maps_of(old),
          f'{suffix} is rejected even with valid album data')
    refused_output = WORK / ('rejected' + suffix)
    p = subprocess.run([sys.executable, ROOT / 'mix' / 'pack_sophia.py', refused_output, folder], capture_output=True)
    check(p.returncode != 0 and not refused_output.exists(), f'packer refuses {suffix}')


invalid = ['seek wrong', 'rel NaN', 'chapter 999999999999999', 'vol', 'mute bad', 'exclusive bad', 'sleep -1']
events = core(WORK / 'whole.sofi', 'commands', *invalid)
refusals = [e['command'] for e in events or [] if e['ev'] == 'reply' and e['status'] == -1]
check(refusals == [cmd.split()[0] for cmd in invalid], 'invalid numbers are refused instead of applying zero')


def damaged(i):
    r = random.Random(a.seed * 1000 + i)
    data = bytearray(whole)
    kind = i % 4
    if kind == 0:
        del data[r.randrange(len(data)):]
    elif kind == 1:
        for _ in range(r.choice([1, 5, 50])):
            data[r.randrange(min(len(data), 6000))] = r.randrange(256)
    elif kind == 2:
        for _ in range(r.choice([1, 20, 500])):
            data[r.randrange(len(data))] = r.choice([0, 255, r.randrange(256)])
    else:
        at = r.randrange(len(data))
        data[at:at] = data[r.randrange(len(data)):][:r.randrange(5000)]
    path = WORK / 'albums' / f'damaged{i}.sofi'
    path.write_bytes(data)
    began = time.perf_counter()
    events = core(path, f'damaged{i}')
    return i, events, time.perf_counter() - began


with ThreadPoolExecutor(6) as pool:
    results = list(pool.map(damaged, range(a.damaged)))
bad = [i for i, events, _ in results if events is None]
check(not bad, f'{a.damaged} damaged files: no crash and no hang {bad or ""}, {sum(1 for _, e, _ in results if maps_of(e) and maps_of(e).get("list"))} keep their cues, slowest {max(s for *_, s in results):.1f} s')

# ---- Cues that pass, with whatever values the checks allow, in the canvases.
songs = [random_map(random.Random(a.seed * 1000 + i)) for i in range(a.maps)]
passed = []


def checked(i):
    events = core(album(json.dumps(songs[i]), f'map{i}'), f'map{i}')
    said = maps_of(events)
    return i, said


with ThreadPoolExecutor(6) as pool:
    for i, said in pool.map(checked, range(a.maps)):
        if said and said.get('list'):
            passed.append(said['list'][0]['folder'])
        elif not said or 'error' not in said:
            check(False, f'map{i}: {said}')
check(len(passed) > a.maps * 0.6, f'{len(passed)} of {a.maps} made-up maps pass the checks')


def draw(part):
    p = subprocess.Popen([a.godot, '--headless', '--path', ROOT / 'canvases', '--script', 'res://tests/draw_maps.gd', '--', *part], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    try:
        out, _ = p.communicate(timeout=100)
        late = False
    except subprocess.TimeoutExpired:
        p.kill()
        out, _ = p.communicate()
        late = True
    (WORK / f'drawn-{p.pid}.txt').write_bytes(out)
    return out.decode('utf-8', 'replace'), late, p.returncode


with ThreadPoolExecutor(3) as pool:
    for text, late, code in pool.map(draw, [passed[i::3] for i in range(3)]):
        errors = {}
        now = ''
        for line in text.splitlines():
            if line.startswith('map '):
                now = pathlib.Path(line[4:]).parent.name
            elif 'ERROR' in line:
                errors.setdefault(re.sub(r'0x\w+|\d+', '#', line), []).append(now)
        for line, where in errors.items():
            print('   ', line[:200], sorted(set(where))[:6])
        check(not errors and not late and code == 0 and 'All drawn' in text, f'the canvases draw them ({"stuck at " + now if late else text.splitlines()[-1][:100]})')
print('All passed' if not failed else f'{len(failed)} failed')
sys.exit(bool(failed))
