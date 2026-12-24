import tempfile
import unittest
from pathlib import Path

import numpy as np

from tools.ride_cues import timeline


class RideCues(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.archive = Path(folder.name) / "hits.npz"

    def test_irregular_marks_and_simultaneous_hits(self):
        np.savez(self.archive, mark=[0, .4, .8, 1.4], fill=[[.4, 1.25, 7]], kick=[[.4, .8]], crash=[])
        lanes = timeline(2, [(0, self.archive, "-")])["lanes"]
        self.assertEqual(lanes["beat"], [[0, 1], [400000, 1], [800000, 1], [1400000, 1]])
        self.assertEqual(lanes["kick"], [[400000, .8]])
        self.assertEqual(lanes["fill"], [[400000, 1.25]])

    def test_overlap_override_and_clipping(self):
        np.savez(self.archive, beats=[-.1, .1, 1, 2], mark=[.5], fill=[[.2, .6]])
        source = f"{self.archive}#beats"
        score = timeline(2, [(35 / 60, "-", source), (0, self.archive, source)])
        self.assertEqual(score["lanes"]["beat"], [[100000, 1], [683333, 1], [1000000, 1], [1583333, 1]])
        self.assertEqual(score["lanes"]["fill"], [[200000, .6]])

    def test_reject_invalid_lanes(self):
        for data in ({"mark": [np.nan]}, {"kick": [[0, -1]]}, {"crash": [[0, 1, 2]]},
                     {"mark": [object()]}, {"other": [1]}, {"beat": []}):
            with self.subTest(data=data), self.assertRaises(ValueError):
                np.savez(self.archive, **data)
                timeline(1, [(0, self.archive, "-")])


if __name__ == "__main__":
    unittest.main()
