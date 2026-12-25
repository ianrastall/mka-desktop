"""Makes canvases/voyager/voyage.bin and voyage.json: the flight of Voyager 2, moment by moment of the film.

    uv run --with numpy python canvases/tools/make_voyage.py FOLDER_OF_read_voyager

Everything in it is where Horizons says it was. Only the pace is ours: far from the planets months go by in a second, and next to one only hours or minutes.
Directions are laid out as in the sky of the ride: +y the north of the Earth's orbit, +z longitude 0, +x longitude 90.
"""
import json
import sys
from pathlib import Path

import numpy as np

RATE, LONG = 60, 64.0
AU = 1.495978707e8
NAMES = ["Earth", "Jupiter", "Saturn", "Uranus", "Neptune"]
MOONS = {"Moon": "Earth", "Io": "Jupiter", "Europa": "Jupiter", "Ganymede": "Jupiter", "Callisto": "Jupiter", "Enceladus": "Saturn", "Tethys": "Saturn", "Dione": "Saturn", "Rhea": "Saturn", "Titan": "Saturn",
         "Ariel": "Uranus", "Umbriel": "Uranus", "Titania": "Uranus", "Oberon": "Uranus", "Miranda": "Uranus", "Triton": "Neptune"}
VIEW = [46.0, 19.0, 50.0, 42.0, 76.0]          # Degrees from the top of the picture to the bottom, at each planet.
BACK = 13.0                                    # The same when we look back at Neptune and Triton.
ROAM = 58.0                                    # The same between two planets.
ALONG = [0.0, 0.0, 0.25, 0.0, 0.75]            # How much we look where we are going, and not at the planet, as we pass it.
END = 6.0                                      # How far past Neptune the film goes, in the measure of near().


class Table:
    """Places at any time between those given, by their speeds too (cubic Hermite)."""
    def __init__(self, path):
        rows = np.loadtxt(path, delimiter=",")
        self.t = rows[:, 0]
        self.p, self.v = rows[:, [2, 3, 1]], rows[:, [5, 6, 4]] * 86400

    def has(self, t):
        return (t >= self.t[0]) & (t <= self.t[-1])

    def at(self, t):
        k = np.clip(np.searchsorted(self.t, t, side="right") - 1, 0, len(self.t) - 2)
        h = self.t[k + 1] - self.t[k]
        u = np.clip((t - self.t[k]) / h, 0, 1)[:, None]
        h = h[:, None]
        a, b, va, vb = self.p[k], self.p[k + 1], self.v[k] * h, self.v[k + 1] * h
        place = (2 * u**3 - 3 * u**2 + 1) * a + (u**3 - 2 * u**2 + u) * va + (3 * u**2 - 2 * u**3) * b + (u**3 - u**2) * vb
        speed = ((6 * u**2 - 6 * u) * (a - b) + (3 * u**2 - 4 * u + 1) * va + (3 * u**2 - 2 * u) * vb) / h
        return place, speed / 86400


def unit(v):
    return v / np.linalg.norm(v, axis=1, keepdims=True)


def soft(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def smooth(x, seconds):
    n = int(seconds * RATE * 3)
    w = np.exp(-0.5 * (np.arange(-n, n + 1) / (seconds * RATE))**2)
    padded = np.pad(x, ((n, n), (0, 0)), mode="edge")
    return np.stack([np.convolve(padded[:, c], w / w.sum(), "valid") for c in range(x.shape[1])], 1)


def main(folder):
    folder = Path(folder)
    craft = Table(folder / "craft.csv")
    planets = [Table(folder / f"{n}.csv") for n in NAMES]
    wide = [Table(folder / f"craft-{n}-wide.csv") for n in NAMES]
    close = [Table(folder / f"craft-{n}-close.csv") for n in NAMES]

    def seen(i, t):
        """The craft, from planet i."""
        far = craft.at(t)
        world = planets[i].at(t)
        out = [far[0] - world[0], far[1] - world[1]]
        for finer in (wide[i], close[i]):
            on = finer.has(t)
            if on.any():
                got = finer.at(t[on])
                out[0][on], out[1][on] = got
        return out

    # When we are nearest to each, how near, and how long it takes to go by.
    when, least, takes = [], [], []
    for i in range(5):
        t = np.linspace(close[i].t[0], close[i].t[-1], 400001)
        p, v = close[i].at(t)
        r = np.linalg.norm(p, axis=1)
        k = r.argmin()
        when.append(t[k])
        least.append(r[k])
        takes.append(r[k] / np.linalg.norm(v[k]) / 86400)
        print("%-8s day %.4f, %.0f km from its center, %.1f km/s, takes %.2f h" % (NAMES[i], t[k] - craft.t[0], r[k], np.linalg.norm(v[k]), takes[-1] * 24))

    def near(i, t):
        return np.arcsinh((t - when[i]) / takes[i])

    # The pace. near() counts evenly in how many times further away we are; the film takes its time next to a planet.
    finish = when[4] + takes[4] * np.sinh(END)
    grid = [np.array([when[0]])]
    for i in range(5):
        out = np.sinh(np.linspace(0, 1, 6000) * (near(i, when[i + 1] if i < 4 else finish))) * takes[i] + when[i]
        grid.append(out)
        if i < 4:
            grid.append(when[i + 1] - np.sinh(np.linspace(0, 1, 6000) * -near(i + 1, when[i])) * takes[i + 1])
    grid = np.unique(np.concatenate(grid))
    grid = grid[(grid >= when[0]) & (grid <= finish)]
    s = np.stack([near(i, grid) for i in range(5)])
    count = np.zeros(len(grid))
    leg = np.clip(np.searchsorted(when, grid, side="right") - 1, 0, 4)
    for i in range(5):
        on = leg == i
        count[on] = s[i][on] + (s[i + 1][on] if i < 4 else 0)
    steps = np.zeros(len(grid))
    for i in range(5):                          # The count within each leg, one leg after the other.
        on = np.flatnonzero(leg == i)
        steps[on[1:]] = np.diff(count[on])
        if i:
            steps[on[0]] = max(0.0, -near(i, grid[on[0] - 1]))
    apart = np.abs(s).min(0)
    pace = 0.62 + (2.5 - 0.62) * soft(0.8, 5.5, apart)
    pace *= np.where(grid < when[0] + takes[0] * np.sinh(4), 0.75, 1.0)
    clock = np.cumsum(steps / pace)
    clock *= LONG / clock[-1]
    t = np.interp(np.arange(int(LONG * RATE) + 1) / RATE, clock, grid)
    n = len(t)

    rel = [seen(i, t) for i in range(5)]
    apart = np.stack([near(i, t) for i in range(5)])
    where, speed = craft.at(t)
    for i in range(5):                          # Next to a planet its own table is the better one.
        on = wide[i].has(t)
        world = planets[i].at(t[on])
        where[on], speed[on] = world[0] + rel[i][0][on], world[1] + rel[i][1][on]
    v = np.linalg.norm(speed, axis=1)

    # Where we look: at the planet, and between two of them we turn from one to the next.
    looks, lon, lat = [], [], []
    for i in range(5):
        to = -unit(rel[i][0])
        by = ALONG[i] * np.exp(-(apart[i] / 1.1)**2)[:, None]
        looks.append(unit(to * (1 - by) + unit(rel[i][1]) * by))
        lon.append(np.unwrap(np.arctan2(looks[i][:, 0], looks[i][:, 2])))
        lat.append(np.arcsin(np.clip(looks[i][:, 1], -1, 1)))
    look, view = looks[0].copy(), np.full(n, np.log(VIEW[0]))
    leg = np.clip(np.searchsorted(when, t, side="right") - 1, 0, 4)
    for i in range(5):
        on = np.flatnonzero(leg == i)
        look[on] = looks[i][on]
        aim = np.log(VIEW[i]) + (np.log(ROAM) - np.log(VIEW[i])) * soft(1.6, 5.0, apart[i][on])
        if i < 4:                               # We turn round along the horizon, the shorter way.
            turn = soft(2.2, 6.6, apart[i][on])
            middle = on[np.abs(turn - 0.5).argmin()]
            more = (lon[i + 1][middle] - lon[i][middle] + np.pi) % (2 * np.pi) - np.pi
            goes = lon[i + 1][on] - lon[i + 1][middle] + lon[i][middle] + more
            a, b = lon[i][on] * (1 - turn) + goes * turn, lat[i][on] * (1 - turn) + lat[i + 1][on] * turn
            turned = np.stack([np.sin(a) * np.cos(b), np.sin(b), np.cos(a) * np.cos(b)], 1)
            look[on] = np.where(turn[:, None] > 0, turned, look[on])
            aim += (np.log(VIEW[i + 1]) - np.log(ROAM)) * soft(6.5, 2.2, -apart[i + 1][on])
        else:
            aim = np.log(VIEW[4]) + (np.log(BACK) - np.log(VIEW[4])) * soft(1.8, 5.2, apart[4][on])
        view[on] = aim
    view = np.exp(view)
    up = np.zeros((n, 3)) + [0, 1, 0]
    at_end = np.exp(-(apart[4] / 1.8)**4)[:, None]
    up = up * (1 - at_end) + unit(rel[4][0]) * at_end      # Over Neptune its clouds are below us.
    look = unit(smooth(look, 0.16))
    up = smooth(up, 0.3)
    view = smooth(view[:, None], 0.2)[:, 0]
    above = np.cross(unit(np.cross(look, up)), look)

    day = np.floor(t - 0.5)
    columns = [day - 2443000, t - 0.5 - day, v, np.linalg.norm(where, axis=1) / AU, np.linalg.norm(rel[0][0], axis=1), view]
    names = ["day", "hour", "speed", "sun", "earth", "view"]
    for name, group in (("look", look), ("up", above), ("at", where / AU)):
        for axis in range(3):
            names.append(f"{name}{axis}")
            columns.append(group[:, axis])
    for i, name in enumerate(NAMES):
        names.append(f"near-{name}")
        columns.append(apart[i])
        for axis in range(3):
            names.append(f"{name}{axis}")
            columns.append(-rel[i][0][:, axis])
    for moon, planet in MOONS.items():
        i = NAMES.index(planet)
        table = Table(folder / f"{moon}.csv")
        on = table.has(t) & wide[i].has(t)
        place = np.where(on[:, None], table.at(t)[0] - rel[i][0], 0.0)
        r = np.linalg.norm(place, axis=1)
        print("%-10s nearest %.0f km" % (moon, r[on].min()))
        for axis in range(3):
            names.append(f"{moon}{axis}")
            columns.append(place[:, axis])
    out = Path(__file__).resolve().parents[1] / "voyager"
    np.stack(columns, 1).astype("<f4").tofile(out / "voyage.bin")
    json.dump({"rate": RATE, "length": LONG, "columns": names, "first": 2443000, "launch": when[0], "finish": finish, "when": when, "least": least, "takes": takes, "planets": NAMES, "moons": MOONS,
               "passes": [round(float(np.interp(w, t, np.arange(n) / RATE)), 3) for w in when]},
              open(out / "voyage.json", "w", encoding="utf-8", newline="\n"))
    print("passes at", np.round([np.interp(w, t, np.arange(n) / RATE) for w in when], 2), "| last day %.2f" % (t[-1] - when[0]))
    turned = np.degrees(np.arccos(np.clip((look[1:] * look[:-1]).sum(1), -1, 1))) * RATE / view[1:]
    print("the view turns by at most %.2f of its height a second, at %.1f s" % (turned.max(), turned.argmax() / RATE))
    print("speed at launch %.1f, before and after each: " % v[0], [(round(float(np.interp(w - 30, t, v)), 1), round(float(np.interp(w + 30, t, v)), 1)) for w in when[1:]])


if __name__ == "__main__":
    main(*sys.argv[1:])
