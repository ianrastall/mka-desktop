"""Writes clicks.wav, a click every half second for a minute, and its cue data."""
import json
import math
import struct
import sys
import wave
from pathlib import Path

out = Path(sys.argv[1])
rate = 48000
data = bytearray(rate * 60 * 2)
for click in range(120):
    for i in range(240):
        struct.pack_into("<h", data, (click * rate // 2 + i) * 2, int(29000 * math.cos(i * math.tau * 2000 / rate)))
with wave.open(str(out / "clicks.wav"), "wb") as w:
    w.setparams((1, 2, rate, 0, "NONE", ""))
    w.writeframes(data)
(out / "clicks.cues.json").write_text(json.dumps({"title": "Clicks", "length": 60, "measures": list(range(0, 60, 2))}))
