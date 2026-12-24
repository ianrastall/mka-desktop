"""Makes space_time/coast.png, the coasts of the Earth for the planet shader.

    python make_coast.py WORLD.topo.json OUT.png

The input is a TopoJSON of countries made from Natural Earth (public domain) with every border stored once.
An arc that belongs to only one country is a coast. The picture holds the distance to the nearest coast:
grey is the coast itself, lighter is land, black and white are 0.25 radians away.
Longitude -180 is at the left edge and latitude 90 at the top.
"""
import json
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import cKDTree

W, H = 2048, 1024
SMALLEST = 0.35     # Degrees across. Smaller islands would only be specks.

topo = json.load(open(sys.argv[1], encoding="utf-8"))
arcs = [np.array(a, float)[:, :2] for a in topo["arcs"]]


def ring_of(ids):
    parts = []
    for i in ids:
        a = arcs[i] if i >= 0 else arcs[~i][::-1]
        parts.append(a if not parts else a[1:])
    return np.concatenate(parts)


image = Image.new("L", (W, H), 0)
draw = ImageDraw.Draw(image)
for g in topo["objects"]["countries"]["geometries"]:
    polygons = {"Polygon": lambda: [g["arcs"]], "MultiPolygon": lambda: g["arcs"]}.get(g["type"], lambda: [])()
    for polygon in polygons:
        ring = ring_of(polygon[0])
        if max(np.ptp(ring[:, 0]), np.ptp(ring[:, 1])) < SMALLEST:
            continue
        points = np.column_stack(((ring[:, 0] + 180) / 360 * W, (90 - ring[:, 1]) / 180 * H))
        draw.polygon([tuple(p) for p in points], fill=255)
land = np.array(image) > 127
# The Caspian Sea belongs to nobody here and is water already; the south pole is land.
land[int(H * (90 + 85) / 180):] = True

lat = (90 - (np.arange(H) + 0.5) / H * 180) * np.pi / 180
lon = ((np.arange(W) + 0.5) / W * 360 - 180) * np.pi / 180
grid = np.stack((np.cos(lat)[:, None] * np.sin(lon)[None], np.repeat(np.sin(lat)[:, None], W, 1), np.cos(lat)[:, None] * np.cos(lon)[None]), -1)
edge = (land != np.roll(land, 1, 1)) | (land != np.vstack((land[:1], land[:-1])))
tree = cKDTree(grid[edge])
far = 2 * np.arcsin(np.clip(tree.query(grid.reshape(-1, 3), workers=4)[0].reshape(H, W) / 2, 0, 1))
signed = np.where(land, far, -far)
Image.fromarray(np.clip(np.round((signed / 0.5 + 0.5) * 255), 0, 255).astype(np.uint8)).resize((1024, 512), Image.BOX).save(sys.argv[2], optimize=True)
print("land %.1f%% of the ball" % (100 * (land * np.cos(lat)[:, None]).sum() / (W * np.cos(lat).sum())))
