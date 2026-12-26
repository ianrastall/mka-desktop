"""Makes the pictures in space_time/surfaces that make_surfaces.py does not: the smaller worlds, the Sun and the Earth at night.

    python -I make_maps.py ORIGINALS OUT

The originals are listed in third_party/README.md. Longitude -180 is at the left edge and latitude 90 at the top.
Ground that no spacecraft has photographed is black in them. It is filled here from ground of the same world that
has been: turned upside down and round, or, where that is missing too, its mean color. canvases/README.md says where.
"""
import sys

import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
originals, out = sys.argv[1:]
GAPS = ["ariel", "miranda", "oberon", "titania", "umbriel", "triton", "pluto", "io", "mimas"]
WHITE = ["mimas"]                # Here it is white. On Iapetus too, where it stays so: the ground there is known to be bright.
# The true color of those that come in gray, as light they send back.
TINT = {"callisto": (0.62, 0.54, 0.46), "ganymede": (0.80, 0.73, 0.64), "europa": (1.0, 0.92, 0.80), "enceladus": (0.97, 0.99, 1.0),
        "tethys": (0.96, 0.95, 0.93), "dione": (0.93, 0.92, 0.91), "rhea": (0.90, 0.87, 0.83), "mimas": (0.95, 0.94, 0.93), "iapetus": (0.86, 0.78, 0.68), "ariel": (0.92, 0.88, 0.86),
        "miranda": (0.90, 0.89, 0.88), "oberon": (0.80, 0.70, 0.66), "titania": (0.86, 0.79, 0.74), "umbriel": (0.62, 0.60, 0.60),
        "phobos": (0.72, 0.62, 0.55), "deimos": (0.80, 0.71, 0.62), "mercury": (0.98, 0.90, 0.82), "ceres": (0.72, 0.70, 0.68)}
SIZES = {"mercury": 8192, "earth_night": 4096, "pluto": 4096, "ceres": 4096, "sun": 4096, "venus": 4096}


def blur(a, r):
    """Two box blurs, round the world and up and down it."""
    r = max(1, int(r))
    for _ in range(2):
        for axis, mode in [(1, "wrap"), (0, "edge")]:
            pad = [(0, 0)] * 3
            pad[axis] = (r + 1, r)
            sums = np.cumsum(np.pad(a.astype(np.float64), pad, mode=mode), axis=axis)
            n = a.shape[axis]
            a = (np.take(sums, range(2 * r + 1, 2 * r + 1 + n), axis) - np.take(sums, range(n), axis)) / (2 * r + 1)
    return a.astype(np.float32)


names = ["ariel", "callisto", "ceres", "charon", "deimos", "dione", "earth_night", "enceladus", "europa", "ganymede", "iapetus", "io", "mercury", "mimas", "miranda", "neptune",
         "oberon", "phobos", "pluto", "rhea", "sun", "tethys", "titan", "titania", "triton", "umbriel", "uranus", "venus"]
for name in names:
    picture = Image.open(f"{originals}/{name}.jpg").convert("RGB")
    width = SIZES.get(name, min(2048, max(1024, picture.width)))
    a = np.asarray(picture.resize((width, width // 2), Image.LANCZOS), np.float32)
    if name in GAPS:
        seen = (blur((a.max(axis=2, keepdims=True) > 9).astype(np.float32), 6) > 0.97).astype(np.float32)
        if name in WHITE:
            gray = a.mean(axis=2, keepdims=True)
            fine = np.sqrt(np.maximum(blur(gray ** 2, 6) - blur(gray, 6) ** 2, 0))
            blank = (blur(gray, 6) > 222) & (fine < 7)
            seen = (blur(blank.astype(np.float32), 8) < 0.3).astype(np.float32)
        soft = np.clip(blur(seen, 14) * 2 - 1, 0, 1)
        mean = (a * seen).sum(axis=(0, 1)) / seen.sum()
        filled, have = a * soft, soft
        # Upside down, and turned by a part of the way round each time, until everything is covered.
        for turn, flip in [(0.5, True), (0.23, True), (0.77, True), (0.37, False), (0.63, False), (0.13, False)]:
            other, o = (a[::-1], soft[::-1]) if flip else (a, soft)
            other, o = np.roll(other, int(width * turn), axis=1), np.roll(o, int(width * turn), axis=1)
            add = o * (1 - have)
            filled, have = filled + other * add, have + add
        a = filled + mean * (1 - have)
        print(name, "photographed", round(float((seen[:, :, 0].mean(axis=1) * np.cos(np.linspace(np.pi / 2, -np.pi / 2, width // 2))).sum() / np.cos(np.linspace(np.pi / 2, -np.pi / 2, width // 2)).sum()), 2))
    if name in TINT:
        gray = a.mean(axis=2, keepdims=True)
        if name in ("callisto", "ganymede", "europa", "enceladus", "tethys", "dione", "rhea", "mimas"):
            # White patches there mean "seen only from afar": they are brought to the tone of the rest.
            tone = blur(gray, width / 10)
            gray = gray - (tone - tone.mean()) * 0.8
            gray = gray.mean() + (gray - gray.mean()) * 1.25
        if name != "iapetus":          # One half of it is truly black.
            gray = gray * (150 / max(gray.mean(), 1))
        if name == "ceres":            # The colors of the poles in the original are not true.
            gray = np.minimum(gray, 235)
        a = gray * np.array(TINT[name], np.float32)
    Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(f"{out}/{name}.jpg", quality=92, subsampling=0)
