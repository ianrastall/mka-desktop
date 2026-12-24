# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy==2.5.3"]
# ///
"""Prototype a time-based Tube City score from offline music measurements.

Each --part takes an offset in seconds, a drum-hits.npz (or -), and
an optional beat source in the form path.npz#key (or - for embedded marks).
No song scripts, renderer binaries or shader code are loaded.
"""

import argparse
import json
import math
import tempfile
from pathlib import Path

import numpy as np


def read_lane(data, key, weighted):
    values = data[key]
    if values.size == 0:
        return []
    if values.dtype.kind not in "fiu" or not np.isfinite(values).all():
        raise ValueError(f"{key} requires finite numbers")
    if weighted:
        # Some scores also include a wall sector for each fill. The renderer
        # chooses its own spatial layout, so keep just time and strength.
        widths = (2, 3) if key == "fill" else (2,)
        if values.ndim != 2 or values.shape[1] not in widths or (values[:, 1] < 0).any():
            raise ValueError(f"{key} requires pairs of seconds and nonnegative strength")
        return [(float(t), float(gain)) for t, gain in values[:, :2]]
    if values.ndim != 1:
        raise ValueError(f"{key} requires a list of times in seconds")
    return [(float(t), 1.0) for t in values]


def read_part(hits, beats):
    lanes = {}
    if hits != "-":
        with np.load(hits, allow_pickle=False) as data:
            for key in ("kick", "snare", "fill", "crash"):
                if key in data:
                    lanes[key] = read_lane(data, key, True)
            if "stab" in data:
                lanes["stab"] = read_lane(data, "stab", False)
            if beats == "-" and "mark" in data:
                lanes["beat"] = read_lane(data, "mark", False)
    if beats != "-":
        path, sep, key = beats.rpartition("#")
        if not sep or not path or not key:
            raise ValueError("Use path.npz#key for an external beat source")
        with np.load(path, allow_pickle=False) as data:
            lanes["beat"] = read_lane(data, key, False)
    if not any(lanes.values()):
        raise ValueError("No supported cues in this part")
    return lanes


def timeline(duration, parts):
    """Preserve overlaps and simultaneous events. Round once on the album clock."""
    if not math.isfinite(duration) or duration <= 0:
        raise ValueError("Expected a positive duration in seconds")
    end = round(duration * 1_000_000)
    lanes = {}
    for offset, hits, beats in parts:
        start = float(offset)
        if not math.isfinite(start):
            raise ValueError("Expected a finite offset in seconds")
        kept = 0
        for name, events in read_part(hits, beats).items():
            for seconds, gain in events:
                at = round((start + seconds) * 1_000_000)
                if seconds >= 0 and 0 <= at < end:
                    lanes.setdefault(name, []).append([at, gain])
                    kept += 1
        if not kept:
            raise ValueError("Part has no cues within the recording")
    for events in lanes.values():
        events.sort(key=lambda event: event[0])
    return {"version": 1, "duration_us": end, "lanes": lanes}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--duration", required=True, type=float)
    parser.add_argument("--part", nargs=3, action="append", required=True,
                        metavar=("START", "HITS", "BEATS"))
    args = parser.parse_args()
    try:
        score = timeline(args.duration, args.part)
        # Publish only a complete file. Leave any existing export alone.
        if args.output.exists():
            parser.error(f"Output exists at {args.output}")
        temp = tempfile.NamedTemporaryFile(dir=args.output.parent, delete=False, mode="w", encoding="utf-8")
        path = Path(temp.name)
        try:
            with temp:
                json.dump(score, temp, allow_nan=False, separators=(",", ":"))
            path.rename(args.output)
        finally:
            path.unlink(missing_ok=True)
    except (OSError, KeyError, ValueError, OverflowError) as error:
        parser.error(str(error))
    print(args.output, {key: len(events) for key, events in score["lanes"].items()})


if __name__ == "__main__":
    main()
