# Technical findings — BiciRadar

Each finding is marked **Verified** (checked directly, with date) or **Assumption** (still to be checked).

## TF-001 · BiciMAD open GBFS feed — Verified (2026-11-25)

- **Discovery:** `https://datos.madrid.es/egob/catalogo/900021-0-bicimad-GBFS.json` (Madrid City Council open-data portal; also listed on datos.gob.es).
- **Base:** `https://madrid.publicbikesystem.net/customer/gbfs/v2/{lang}/…`, GBFS **2.3**. Versions 1.1 and 3.0 are also advertised.
- **No authentication.** `GET` requests returned HTTP 200 without headers or tokens.
- **Relevant feeds:**
  | Feed | Approx. size | TTL | Use |
  |---|---|---|---|
  | `station_status` | ~290 KB | 4 s | Available bikes and docks, status |
  | `station_information` | ~560 KB (includes `station_area` polygons) | 6 s | Name, coordinates, address, capacity |
- **Data at test time:** 679 stations (664 `IN_SERVICE`, 15 `NOT_IN_SERVICE`), 106 with 0 bikes available. Fleet is 100 % electric (`EFIT`, 9,431 bikes).
- **Useful `station_status` fields:** `station_id`, `num_bikes_available`, `num_bikes_disabled`, `num_docks_available`, `is_installed`, `is_renting`, `is_returning`, `status`, `last_reported` (epoch seconds).
- **Useful `station_information` fields:** `station_id`, `name` (format `"2 - Metro Callao"`), `short_name`, `lat`, `lon`, `address`, `capacity`.
- **Data usage:** downloading `station_status` every 15 min for 24 h is about 28 MB/day *uncompressed*. `station_information` rarely changes and should be cached (D-033). **Corrected by TF-007:** the feeds are served gzip-compressed (~12 KB per `station_status`), so the real figure is about 1.1 MB/day.
- **Fixtures:** `python3 .agents/tools/gbfs_snapshot.py` saves trimmed snapshots for tests.

## TF-002 · EMT MobilityLabs API — Partly verified (2026-11-25)

- `GET https://openapi.emtmadrid.es/v2/transport/bicimad/stations/` without a token returns HTTP 401 (`"token not found in cache"`).
- According to third-party sources (official docs not reviewed), you must register with MobilityLabs and log in with `X-ClientId` + `passKey` to obtain an `accessToken`.
- **Conclusion:** without a backend, this API forces credentials into the APK. GBFS (TF-001) avoids the problem.

## TF-003 · Licence and terms of use of the GBFS feed — Verified (2026-11-30)

- According to secondary sources (OSM wiki, talk-es mailing list, a 2016 reply from the City Council), the portal's licence requires **citing the source** and **not altering the update date** of the data. The GBFS dataset's licence on datos.gob.es points to an opaque datos.madrid.es node that could not be resolved. **Pending:** confirm the official text or ask the Directorate-General for Transparency (dgtransparenciayc@madrid.es). Meanwhile the app credits read "Data: Madrid City Council — BiciMAD, open data".
- **Verified 2026-11-30:** EMT Madrid (MobilityLabs) publishes the dataset "GBFS (General Bikeshare Feed Specification) de bicimad" on `datos.emtmadrid.es`. Its resource points to `https://madrid.publicbikesystem.net/customer/gbfs/v2/gbfs.json` with the licence "Creative Commons Non-Commercial (Any)", linked to CC BY-NC 2.0, and its metadata PDF (EMT, Dirección de Tecnología e Innovación) says "Licencia de Uso: Creative Commons Non-Commercial". CC BY-NC 2.0 requires credit, a link to the licence and noting changes, and forbids use "primarily intended for commercial advantage or monetary compensation". Applied in D-049.

## TF-004 · Android widget refresh limits — Assumption (general knowledge, to verify on device)

- `updatePeriodMillis` has an effective minimum of 30 min. WorkManager periodic work has a 15 min minimum, and Doze or battery saver can delay it.
- Getting a foreground location from a widget tap requires launching a visible component or a foreground service. **The mechanism must be validated with `home_widget` and Geolocator (Q-003).**

## TF-005 · Multi-network feasibility (BiciNRivas, BiBo) — Partly verified (2026-11-25)

- **BiciNRivas (Rivas-Vaciamadrid):** 42 stations. Same **platform as BiciMAD** (PBSC/Lyft, `publicbikesystem.net`), publishes GBFS at `https://rivas.publicbikesystem.net/customer/gbfs/v2/gbfs.json`. The same GBFS code would work unchanged. (URL taken from the CityBikes aggregator; to be confirmed directly.)
- **BiBo (Boadilla del Monte):** 39 stations, operated by **Nextbike**. Nextbike usually publishes GBFS per city, but the Boadilla feed URL **has not been found**. CityBikes has its data.
- **CityBikes (`api.citybik.es`)** is a free, key-less aggregator covering all three networks. Usable as a fallback, but it adds a third-party intermediary (latency, availability, terms).
- **Conclusion:** because the MVP uses **GBFS**, going multi-network is mostly maintaining a **network registry** (name, GBFS discovery URL, area, operator app). No rewrite of the data logic.

## TF-006 · Walking distance: current API capacity — Partly verified (2026-11-25, web search; prices to confirm on official pages)

**Estimated demand:** routes are only needed on **manual refresh**, because automatic refresh does not change location (D-002, D-007). One matrix request is 1 origin × up to 3 shown stations = **3 elements**. With ~4 manual refreshes a day, that is ~**12 elements per user per day**.

| Option | Current free capacity | Key | Fit with BiciRadar |
|---|---|---|---|
| OSRM demo (router.project-osrm.org / routing.openstreetmap.de, FOSSGIS) | No guarantees; access revocable; ~1 req/s per FOSSGIS terms | No | ❌ Testing and development only, not a published app |
| Valhalla demo (FOSSGIS) | 1 req/s; "development and testing only, not for production" | No | ❌ |
| openrouteservice (HeiGIT) | Standard plan: ~500 matrices and 2,000 routes per day per key (some sources say > 8,000 combined requests) | Yes | ⚠️ Quota **shared by all users** through one key in the APK; terms mention a "Single End User" → doubtful for a public app |
| GraphHopper | Free plan **non-commercial only**: 500 credits/day | Yes | ⚠️ Could fit a free portfolio app; same shared key in the APK |
| Google Routes API (Compute Route Matrix) | Essentials: ~10,000 elements/month free, then paid | Yes, with billing | ⚠️ ~10,000 / 12 ≈ **28 monthly active users** for free; billing risk if the key is extracted |
| Mapbox Matrix API | Conflicting figures (10,000–100,000 elements/month); requires a card | Yes | ⚠️ |
| On-device routing (Madrid OSM graph bundled) | Unlimited | No | ❌ Over-engineered for the MVP (APK size and complexity) |
| Straight line + Maps on tap (D-014) | Unlimited | No | ✅ Real route on demand only |

**Conclusion:** as of today, **no walking-route API is free, key-less and allowed in a published app**. Every viable option puts a shared key in the APK, with a small global quota, doubtful terms and abuse risk — the same problem that ruled out the EMT API (D-008).

Sources: openrouteservice.org/plans, openrouteservice.org/restrictions, graphhopper.com/pricing, developers.google.com/maps/billing-and-pricing/pricing, github.com/Project-OSRM/osrm-backend/wiki/API-Usage-Policy, wiki.openstreetmap.org/wiki/FOSSGIS/Server/Policy, docs.mapbox.com/accounts/guides/signup.

## TF-007 · Live GBFS validation — Verified (2026-11-30)

Checked with `curl` and `dart run tool/gbfs_smoke.dart` (details and figures in [gbfs-integration.md](gbfs-integration.md)).

- **Redirects:** the discovery URL in IF-01 answers `302` twice (`datos.madrid.es` → `datos.madrid.es/dataset/…/download/…` → `madrid.publicbikesystem.net/customer/gbfs/v2/gbfs.json`), all over HTTPS. Through the redirects it took 2.8–9.8 s (4 samples); the final URL directly takes 0.15 s.
- **Compression and caching:** every feed is served with `Content-Encoding: gzip` and `Cache-Control: public, s-maxage=15, max-age=15`. `station_status` is ~12 KB on the wire (~285 KB decoded) and `station_information` ~95 KB (~550 KB). There is **no `ETag` and no `Last-Modified`**. `If-Modified-Since` is ignored (200). A plain `If-None-Match` is ignored, but one probe with two `If-None-Match` values (`"x"` and `*`) returned **HTTP 400**.
- **Envelope:** all documents are GBFS `2.3` with `last_updated` and `ttl`. `ttl` varies between 0 and 15 s across requests. `last_updated` differed by a few seconds between feeds.
- **Ids:** `station_information` and `station_status` list the same 679 `station_id`s (strings), with no duplicates. All GBFS 2.3 required fields are present with the expected types.
- **Status:** 665 `IN_SERVICE` (with `is_installed`, `is_renting` and `is_returning` all true) and 14 `NOT_IN_SERVICE` (`is_renting` and `is_returning` false). `status` is a PBSC extension, not part of GBFS.
- **Anomalies:** station `2477` is a virtual station (`is_virtual_station: true`) with `last_reported: 0`. Seven in-service stations had `num_bikes_available: 0` but `num_bikes_overflow > 0` (e.g. `1975`), and `1975` had not reported for over 1 h. Real copies are in `test/fixtures/gbfs/anomalies/`.
- **`system_information`:** has no `license_url`, `license_id`, `attribution_organization_name` or `attribution_url`, and no `operator` (Q-002 stays open).
- **`dart:io`** sends `Accept-Encoding: gzip` and `User-Agent: Dart/<version> (dart:io)` by default, and decompresses transparently.
