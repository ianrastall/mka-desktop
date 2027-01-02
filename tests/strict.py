"""Isolated silence, synthetic artwork and deliberately malformed album metadata."""
from pathlib import Path
import subprocess as sp
import sys
import sqlite3
import json
import tempfile
import struct
import zlib
import wave

album, cli = map(Path, sys.argv[1:])
pack = Path(__file__).resolve().parents[1] / 'mix' / 'pack_sophia.py'


def chunk(tag, data):
    return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag + data))


def png(w, h):
    header = struct.pack('>IIBBBBB', w, h, 8, 0, 0, 0, 0)
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header) +
            chunk(b'IDAT', zlib.compress(bytes((w + 1) * h))) + chunk(b'IEND', b''))


with tempfile.TemporaryDirectory(dir=album.parent) as root:
    work = Path(root)
    song = work / 'song.wav'
    (work / 'map.json').write_text('{"length":8,"title":"Test"}')
    (work / 'lyrics.lrc').write_text('[00:01.00]Test\n[00:03.00]Two\n')
    for rate, bits, channels in [(48000, 24, 2), (96000, 16, 2), (96000, 24, 1), (96000, 24, 2)]:
        with wave.open(str(song), 'wb') as f:
            f.setparams((channels, bits // 8, rate, 0, 'NONE', ''))
            f.writeframes(bytes(rate * channels * (bits // 8) * 16))
        result = sp.run([sys.executable, pack, album, work])
        assert (result.returncode == 0) == ((rate, bits, channels) == (96000, 24, 2))
    data = album.read_bytes()
    bad = []

    def corrupt(a, b):
        assert len(a) == len(b) and a in data, a
        path = work / f'bad{len(bad)}.sofi'
        path.write_bytes(data.replace(a, b, 1))
        bad.append(path)

    corrupt(b'studio.sofi', b'missed.sofi')
    corrupt(b'project 1\n', b'project 9\n')
    corrupt(b'16000000\n', b'12000000\n')
    corrupt(b'<song ', b'<sing ')
    corrupt(b'A_FLAC', b'A_OPUS')
    corrupt(b'\x62\x64\x81\x18', b'\x62\x64\x81\x10')
    corrupt(b'\x9f\x81\x02', b'\x9f\x81\x01')
    corrupt(b'\x17\x70\x03\x70', b'\x17\x70\x02\xf0')
    for label, payload in [('project', b'Sophia Studio project 1\n0\n'), ('cut', data[:-100]), ('wave', song.read_bytes())]:
        file = work / (label + '.sofi')
        file.write_bytes(payload)
        bad.append(file)
    for width, height in [(1000, 1000), (999, 999), (1001, 1001), (1000, 1001), (0, 0)]:
        art = work / 'cover.png'
        art.write_bytes(png(width, height) if width else b'not png')
        file = work / f'art{width}.sofi'
        if (width, height) == (1000, 1000):
            file = work / 'valid.sofi'
            valid = file
        else:
            bad.append(file)
        sp.run(['ffmpeg', '-v', 'error', '-i', album, '-map', '0', '-c', 'copy',
                '-attach', art, '-metadata:s:t:3', 'mimetype=image/png', '-metadata:s:t:3', 'filename=cover.png', '-f', 'matroska', file], check=True)

    def run(commands):
        result = sp.run([cli, '--data', work / 'store', '--ao', 'null'], input='\n'.join(commands + ['quit']) + '\n',
                        capture_output=True, encoding='utf8', check=True, timeout=50)
        return [json.loads(line) for line in result.stdout.splitlines()]

    events = run([f'open {valid}', 'settle', 'extras', 'seek 4', 'settle',
                  *(f'open {path}' for path in bad), 'settle', 'status'])
    assert sum(e['ev'] == 'album_loaded' for e in events) == 1, events[:8]
    assert sum(e['ev'] == 'load_failed' for e in events) == len(bad), events
    assert any(e['ev'] == 'extras' and e['cover_bytes'] and e['cues'] >= 2 for e in events)
    assert any(e['ev'] == 'status' and e['path'] == str(valid) and e['pos'] == 4 for e in events)
    def history():
        db = sqlite3.connect(work / 'store' / 'mka-player.db')
        try:
            return db.execute('SELECT * FROM album').fetchall()
        finally:
            db.close()

    before = history()
    assert len(before) == 1
    assert any(e['ev'] == 'status' and e['pos'] == 4 for e in run([f'open {valid}', 'settle', 'vol 55', 'settle', 'status']))
    assert history() == before, 'reopening an album must preserve its resume record'
    print(f'{len(bad)} invalid albums rejected, playback and history retained')
