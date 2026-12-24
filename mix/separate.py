"""Splits each song of the mix into drums, bass, voice and the rest, for make_map.py to listen to.

    uv run --with-requirements ../mka-studio/listen/requirements.txt --with soundfile python mix/separate.py FOLDER_WITH_SONGS STEMS

The songs are only read. Finished songs are skipped, so it can be stopped and started again.
"""
import re
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
import torch
from demucs.apply import apply_model
from demucs.pretrained import get_model

RATE = 44100
folder, stems = Path(sys.argv[1]), Path(sys.argv[2])
names = re.findall(r'^    \([\d.]+, .*"([^"]+)"\),$', Path(__file__).with_name("make_mix.py").read_text(encoding="utf-8"), re.M)
assert len(names) == 14
device = "cuda" if torch.cuda.is_available() else "cpu"
torch.set_num_threads(6)
model = get_model("htdemucs").eval().to(device)
print(device, model.sources, flush=True)
for n, name in enumerate(names):
    done = stems / f"{n:02}.npz"
    if done.exists():
        continue
    began = time.time()
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(folder / name), "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = torch.from_numpy(np.frombuffer(raw, "f4").reshape(-1, 2).T.copy())
    mean, spread = x.mean(), x.std() + 1e-8
    with torch.no_grad():
        parts = apply_model(model, ((x - mean) / spread)[None], shifts=0, overlap=0.1, split=True, device=device)[0]
    parts = (parts * spread + mean).mean(1).cpu().numpy()
    part = stems / f"{n:02}.part.npz"
    np.savez(part, rate=RATE, **{s: np.clip(parts[i] * 32767, -32768, 32767).astype("i2") for i, s in enumerate(model.sources)})
    part.replace(done)
    print("%02d %.0f s of music in %.0f s" % (n, x.shape[1] / RATE, time.time() - began), flush=True)
