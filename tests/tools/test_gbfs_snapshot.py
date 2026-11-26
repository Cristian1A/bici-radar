"""Tests for .agents/tools/gbfs_snapshot.py (no network)."""

import importlib.util
import sys
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parents[2] / ".agents" / "tools" / "gbfs_snapshot.py"
spec = importlib.util.spec_from_file_location("gbfs_snapshot", TOOL)
gbfs = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = gbfs
spec.loader.exec_module(gbfs)

SOL = (40.4169, -3.7035)
INFO = {
    "version": "2.3",
    "data": {
        "stations": [
            {"station_id": "1", "name": "1 - Sol", "lat": 40.4169, "lon": -3.7035,
             "station_area": {"type": "MultiPolygon"}},
            {"station_id": "2", "name": "2 - Far", "lat": 40.50, "lon": -3.60},
        ]
    },
}
STATUS = {
    "version": "2.3",
    "data": {"stations": [{"station_id": "1", "num_bikes_available": 3},
                          {"station_id": "2", "num_bikes_available": 0}]},
}


class FeedUrlsTest(unittest.TestCase):
    def test_uses_requested_language_or_first_available(self):
        discovery = {"data": {"es": {"feeds": [{"name": "station_status", "url": "es-url"}]}}}
        self.assertEqual(gbfs.feed_urls(discovery, "es"), {"station_status": "es-url"})
        self.assertEqual(gbfs.feed_urls(discovery, "en"), {"station_status": "es-url"})


class HaversineTest(unittest.TestCase):
    def test_zero_and_known_distance(self):
        self.assertAlmostEqual(gbfs.haversine_m(*SOL, *SOL), 0.0)
        # 0.009° of latitude ≈ 1000 m
        self.assertAlmostEqual(gbfs.haversine_m(40.0, -3.7, 40.009, -3.7), 1000.8, delta=1.0)


class TrimTest(unittest.TestCase):
    def test_radius_filters_both_feeds_and_drops_heavy_fields(self):
        info, status = gbfs.trim(INFO, STATUS, *SOL, 1000)
        self.assertEqual([s["station_id"] for s in info["data"]["stations"]], ["1"])
        self.assertNotIn("station_area", info["data"]["stations"][0])
        self.assertEqual([s["station_id"] for s in status["data"]["stations"]], ["1"])

    def test_without_radius_keeps_all_stations(self):
        info, status = gbfs.trim(INFO, STATUS, None, None, None)
        self.assertEqual(len(info["data"]["stations"]), 2)
        self.assertEqual(len(status["data"]["stations"]), 2)

    def test_input_is_not_mutated(self):
        gbfs.trim(INFO, STATUS, *SOL, 1000)
        self.assertIn("station_area", INFO["data"]["stations"][0])


class OutputFilesTest(unittest.TestCase):
    def test_writes_discovery_and_both_feeds(self):
        files = gbfs.output_files({"data": {}}, INFO, STATUS)
        self.assertEqual(sorted(files),
                         ["gbfs.json", "station_information.json", "station_status.json"])
        self.assertIs(files["station_status.json"], STATUS)


if __name__ == "__main__":
    unittest.main()
