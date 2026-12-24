"""Makes space_time/surfaces, the pictures the real planets wear, from the originals of Solar System Scope.

    python -I make_surfaces.py ORIGINALS OUT

The originals are listed in third_party/README.md. Longitude -180 is at the left edge and latitude 90 at the top.
Saturn's rings become one row: color, and how much light they stop, from 1.178 to 2.330 radii of Saturn.
"""
import sys

import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
SIZES = {"jupiter": 4096, "saturn": 2048, "earth_daymap": 4096, "earth_clouds": 4096, "moon": 2048, "mars": 4096}

originals, out = sys.argv[1:]
for name, width in SIZES.items():
    picture = Image.open(f"{originals}/8k_{name}.jpg").convert("L" if name == "earth_clouds" else "RGB")
    if picture.width != width:
        picture = picture.resize((width, width // 2), Image.LANCZOS)
    picture.save(f"{out}/{name.replace('_daymap', '').replace('earth_', '')}.jpg", quality=92, subsampling=0)

rings = np.asarray(Image.open(f"{originals}/8k_saturn_ring_alpha.png"), float)
stops = rings[:, :, 3].mean(axis=0) / 255
# The colors are already darkened by how thin the rings are; that is undone here, as the shader does it again.
color = (rings[:, :, :3] * rings[:, :, 3:] / 255).mean(axis=0) / np.maximum(stops, 0.02)[:, None] / np.maximum(stops, 0.2)[:, None]
row = np.concatenate([color.clip(0, 255), stops[:, None] * 255], axis=1)
row[stops < 0.02] = 0
row = row.reshape(4096, 2, 4).mean(axis=1)
Image.fromarray(np.repeat(row[None].round().astype(np.uint8), 4, axis=0), "RGBA").save(f"{out}/saturn_rings.png")
