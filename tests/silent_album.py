"""Build strict albums from silence without writing multi-gigabyte PCM files."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile


def album(path, minutes=100, track=600):
    def ffmpeg(*args):
        subprocess.run(['ffmpeg', '-v', 'error', '-nostdin', *args], check=True)

    def block(value):
        return f'{len(value.encode())}\n{value}\n'

    length = 60 * minutes
    assert length % track == 0
    path = Path(path).resolve()
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=path.parent) as folder:
        work = Path(folder)
        audio = work / 'minute.flac'
        ffmpeg('-f', 'lavfi', '-i', 'anullsrc=r=96000:cl=stereo:d=60', '-sample_fmt', 's32',
               '-bits_per_raw_sample', '24', '-c:a', 'flac', audio)
        title = 'Silence ' + path.stem
        project = f'Sophia Studio project 1\n{length // track}\n0\n0\n' + block(title) + block('') * 3
        meta = [';FFMETADATA1', 'title=' + title]
        songs = []
        for i, at in enumerate(range(0, length, track)):
            end = at + track
            name = f'Track {i + 1}'
            project += f'{at * 1000000}\n{end * 1000000}\n{track * 1000000}\n0\n'
            project += block(name) + block(f'<song title="{name}"><section type="instrumental"/></song>')
            meta += ['[CHAPTER]', 'TIMEBASE=1/1000', f'START={at*1000}', f'END={end*1000}', 'title=' + name]
            songs.append({'start': at, 'map': {'canvas': 'tube_city', 'length': track, 'title': name,
                                               'measures': list(range(0, track, 2))}})
        (work / 'studio.sofi').write_bytes(project.encode())
        (work / 'album.txt').write_bytes(('\n'.join(meta) + '\n').encode())
        (work / 'cues.json').write_bytes(json.dumps({'format': 'mka-cues', 'version': 1,
                                                      'duration': length, 'songs': songs}).encode())
        ffmpeg('-stream_loop', str(minutes - 1), '-i', audio, '-i', work / 'album.txt',
               '-map', '0:a', '-map_chapters', '1', '-map_metadata', '1', '-c:a', 'copy',
               '-attach', work / 'studio.sofi', '-metadata:s:t:0', 'filename=studio.sofi',
               '-metadata:s:t:0', 'mimetype=application/octet-stream',
               '-attach', work / 'cues.json', '-metadata:s:t:1', 'filename=cues.json',
               '-metadata:s:t:1', 'mimetype=application/json', '-f', 'matroska', work / 'test.sofi')
        (work / 'test.sofi').replace(path)


if __name__ == '__main__':
    base = Path(sys.argv[1])
    for letter in 'ABC':
        album(base / (letter + '.sofi'))
    album(base / 'journey.sofi', 2, 20)
