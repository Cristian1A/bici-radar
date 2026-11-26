"""Download a GBFS snapshot and save it as test fixtures.

Follows the GBFS discovery file, downloads ``station_information`` and
``station_status``, keeps the discovery document itself as ``gbfs.json``, optionally keeps only the stations within a radius of a
point, drops heavy fields (``station_area`` polygons) and writes both feeds
to an output directory. Prints a JSON summary on stdout.

Usage:
    python3 .agents/tools/gbfs_snapshot.py --out test/fixtures/gbfs/madrid-sol \
        --lat 40.4169 --lon -3.7035 --radius 1500
"""

from __future__ import annotations

import argparse
import json
import math
import sys
import urllib.request
from pathlib import Path

BICIMAD_DISCOVERY = "https://datos.madrid.es/egob/catalogo/900021-0-bicimad-GBFS.json"
HEAVY_FIELDS = ("station_area",)
USER_AGENT = "BiciRadar-dev-tools/0.1"
TIMEOUT_S = 15


def fetch_json(url: str) -> dict:
    """GET a URL and decode its JSON body."""
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=TIMEOUT_S) as resp:  # noqa: S310 (https only)
        return json.load(resp)


def feed_urls(discovery: dict, lang: str) -> dict[str, str]:
    """Map feed name to URL from a GBFS 2.x discovery document."""
    data = discovery["data"]
    feeds = data.get(lang) or next(iter(data.values()))
    return {f["name"]: f["url"] for f in feeds["feeds"]}


def haversine_m(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Great-circle distance in metres."""
    r = 6_371_000.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


def trim(info: dict, status: dict, lat: float | None, lon: float | None,
         radius_m: float | None) -> tuple[dict, dict]:
    """Keep stations within the radius (if given) and drop heavy fields."""
    stations = info["data"]["stations"]
    if lat is not None and lon is not None and radius_m is not None:
        stations = [s for s in stations if haversine_m(lat, lon, s["lat"], s["lon"]) <= radius_m]
    stations = [{k: v for k, v in s.items() if k not in HEAVY_FIELDS} for s in stations]
    ids = {s["station_id"] for s in stations}
    new_info = {**info, "data": {**info["data"], "stations": stations}}
    new_status = {
        **status,
        "data": {**status["data"],
                 "stations": [s for s in status["data"]["stations"] if s["station_id"] in ids]},
    }
    return new_info, new_status


def output_files(discovery: dict, info: dict, status: dict) -> dict[str, dict]:
    """File name to document for the snapshot directory."""
    return {
        "gbfs.json": discovery,
        "station_information.json": info,
        "station_status.json": status,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--discovery", default=BICIMAD_DISCOVERY, help="GBFS discovery URL")
    parser.add_argument("--lang", default="en", help="feed language key")
    parser.add_argument("--out", type=Path, required=True, help="output directory")
    parser.add_argument("--lat", type=float)
    parser.add_argument("--lon", type=float)
    parser.add_argument("--radius", type=float, help="keep stations within N metres of lat/lon")
    args = parser.parse_args(argv)

    if (args.lat is None) != (args.lon is None) or (args.radius is not None and args.lat is None):
        parser.error("--lat and --lon go together, and --radius needs both")

    discovery = fetch_json(args.discovery)
    urls = feed_urls(discovery, args.lang)
    info, status = trim(fetch_json(urls["station_information"]),
                        fetch_json(urls["station_status"]), args.lat, args.lon, args.radius)

    args.out.mkdir(parents=True, exist_ok=True)
    for name, doc in output_files(discovery, info, status).items():
        (args.out / name).write_text(json.dumps(doc, ensure_ascii=False, indent=1), encoding="utf-8")

    st = status["data"]["stations"]
    print(json.dumps({
        "out": str(args.out),
        "version": status.get("version"),
        "last_updated": status.get("last_updated"),
        "stations": len(st),
        "zero_bikes": sum(1 for s in st if s.get("num_bikes_available") == 0),
        "not_in_service": sum(1 for s in st if s.get("status") != "IN_SERVICE"
                              or not s.get("is_renting") or not s.get("is_installed")),
    }, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
