"""Reads where Voyager 2, the planets and their moons were from 1977 to 1989, from JPL's Horizons (ssd.jpl.nasa.gov/horizons).

    python canvases/tools/read_voyager.py FOLDER

One table after another, as Horizons asks. Kilometers and kilometers a second, along the plane of the Earth's orbit. Tables that are there are kept.
"""
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

CRAFT, SUN = "-32", "500@10"
FIRST, LAST = "1977-08-20 15:33", "1989-10-20"
PLANETS = {"Earth": 399, "Jupiter": 599, "Saturn": 699, "Uranus": 799, "Neptune": 899}
MOONS = {
    "Earth": {"Moon": 301},
    "Jupiter": {"Io": 501, "Europa": 502, "Ganymede": 503, "Callisto": 504},
    "Saturn": {"Enceladus": 602, "Tethys": 603, "Dione": 604, "Rhea": 605, "Titan": 606},
    "Uranus": {"Ariel": 701, "Umbriel": 702, "Titania": 703, "Oberon": 704, "Miranda": 705},
    "Neptune": {"Triton": 801},
}
# Around each planet: some weeks in steps of an hour, and the hours next to it in steps of two minutes.
WIDE = {"Earth": (FIRST, "1977-09-10"), "Jupiter": ("1979-06-24", "1979-07-25"), "Saturn": ("1981-08-11", "1981-09-10"),
        "Uranus": ("1986-01-10", "1986-02-08"), "Neptune": ("1989-08-10", "1989-09-09")}
CLOSE = {"Earth": (FIRST, "1977-08-21 12:00"), "Jupiter": ("1979-07-09 06:00", "1979-07-10 16:00"), "Saturn": ("1981-08-25 18:00", "1981-08-26 16:00"),
         "Uranus": ("1986-01-24 08:00", "1986-01-25 04:00"), "Neptune": ("1989-08-24 20:00", "1989-08-25 14:00")}


def read(folder, name, body, center, begin, end, step):
    out = folder / f"{name}.csv"
    if out.exists():
        return
    ask = {"format": "text", "COMMAND": f"'{body}'", "OBJ_DATA": "'NO'", "MAKE_EPHEM": "'YES'", "EPHEM_TYPE": "'VECTORS'", "CENTER": f"'{center}'", "START_TIME": f"'{begin}'", "STOP_TIME": f"'{end}'",
           "STEP_SIZE": f"'{step}'", "VEC_TABLE": "'2'", "CSV_FORMAT": "'YES'", "REF_PLANE": "'ECLIPTIC'"}
    with urllib.request.urlopen("https://ssd.jpl.nasa.gov/api/horizons.api?" + urllib.parse.urlencode(ask), timeout=90) as answer:
        text = answer.read().decode()
    if "$$SOE" not in text:
        sys.exit(f"{name}: {text[-600:]}")
    rows = [[c.strip() for c in line.split(",")] for line in text.split("$$SOE")[1].split("$$EOE")[0].strip().splitlines()]
    out.write_text("".join(",".join([r[0]] + r[2:8]) + "\n" for r in rows), encoding="utf-8")
    print(name, len(rows), flush=True)
    time.sleep(0.3)


def main(folder):
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    read(folder, "craft", CRAFT, SUN, FIRST, LAST, "1d")
    for planet, number in PLANETS.items():
        read(folder, planet, number, SUN, "1977-08-19", "1989-10-22", "1d")
        read(folder, f"craft-{planet}-wide", CRAFT, f"500@{number}", *WIDE[planet], "1h")
        read(folder, f"craft-{planet}-close", CRAFT, f"500@{number}", *CLOSE[planet], "2m")
        for moon, m in MOONS[planet].items():
            read(folder, moon, m, f"500@{number}", *WIDE[planet], "1h")


if __name__ == "__main__":
    main(*sys.argv[1:])
