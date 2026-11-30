# GBFS integration — BiciMAD data layer

> Status 2026-11-30, after D-044 to D-049. How `lib/data/` talks to BiciMAD's GBFS 2.3 feeds, what was verified against the live service ([TF-007](technical-findings.md#tf-007--live-gbfs-validation--verified-2026-11-30)) and what is still open.
> Re-check the live service at any time with `dart run tool/gbfs_smoke.dart` (see [Testing](#testing)).

## 1. Call map

```
NetworkConfig.discoveryUrl = https://madrid.publicbikesystem.net/customer/gbfs/v2/gbfs.json
   │  (published by EMT Madrid under CC BY-NC 2.0, D-044, D-049; no redirects)
   ▼
parseDiscovery(language: 'en') → GbfsFeeds {station_information, station_status}  (HTTPS only)
   │  stored with the time it was read (FR-DAT-06) and reused by every refresh
   ▼
GbfsClient._get (15 s timeout + abort, HTTPS checked before and after redirects)
   │        ├─ station_status       → parseStationStatus       → StationStatusFeed {last_updated, Availability by id}
   │        └─ station_information  → parseStationInformation  → List<StationInfo> (incl. is_virtual_station)
   │  HTTP 404 or invalid document → discovery again, once, then retry (FR-DAT-07)
   ▼
joinStations (by station_id) → selectNearest(now) (domain) → Snapshot {fetchedAt, feedUpdatedAt} → SnapshotStore
   ▲
RefreshService: manualRefresh / automaticRefresh / recordLocationFailure
```

### Requests per flow, in order

| Flow | Requests |
|---|---|
| Manual refresh, feed URLs stored less than 24 h ago | 1. `station_status` · 2. `station_information` only if its cache is older than 24 h or a `station_id` is unknown (FR-DAT-03) |
| Manual refresh, no stored URLs or older than 24 h | 1. discovery · 2. `station_status` · 3. `station_information` if needed. If discovery fails and old URLs exist, they are used (FR-DAT-08) |
| Automatic refresh | 1. `station_status` (discovery only if no URLs are stored; never for age) |
| Any refresh where a feed answers 404 or an invalid document | … that feed · discovery · the same feed again with the new URL (once per refresh) |
| Location failure (`recordLocationFailure`) | none |

One `station_status` download serves every widget in an automatic refresh. Widgets without stations download nothing.

### What each feed provides and what is discarded

| Feed | Read | Discarded (present in BiciMAD's feed) |
|---|---|---|
| discovery (`gbfs.json`) | `data.<lang>.feeds[].{name,url}` for the two station feeds | `last_updated`, `ttl`, other feeds (`system_information`, `vehicle_types`, `geofencing_zones`, `system_regions`, `system_pricing_plans`, `gbfs_versions`) |
| `station_information` | `station_id`, `name`, `lat`, `lon`, `is_virtual_station` | `capacity`, `address`, `short_name`, `station_area` (polygons: most of the 550 KB), `rental_uris`, PBSC `_*` fields, `last_updated`/`ttl` |
| `station_status` | `last_updated` (document); per station `station_id`, `num_bikes_available`, `num_docks_available` (optional), `is_installed`, `is_renting`, `status` (PBSC, optional), `last_reported` | `is_returning`, `num_bikes_disabled`, `num_docks_disabled`, `num_bikes_overflow` (not counted, D-048), `vehicle_types_available`, `ttl` |

`system_information` is not requested by the app.

## 2. GBFS 2.3 compatibility

| Topic | Spec | BiciMAD (2026-11-30) | App | Verdict |
|---|---|---|---|---|
| Version | 2.3 | 2.3 (1.1 and 3.0 also advertised) | Parses the 2.x discovery layout | ✅ |
| Discovery languages | `data.<lang>` | `en`, `fr`, `nl`, `es` | Reads `en`, falls back to the first | ✅ |
| Required `station_information` fields | `station_id`, `name`, `lat`, `lon` | All 679 present, right types | Required | ✅ |
| Required `station_status` fields | `station_id`, `num_bikes_available`, `is_installed`, `is_renting`, `is_returning`, `last_reported`; `num_docks_available` except virtual stations | All present | `num_docks_available` optional (D-047); `is_returning` ignored | ✅ |
| Booleans | JSON booleans | Booleans | Accepts booleans and 0/1 | ✅ |
| `station_id` type | String | String | String only; numeric ids are skipped | ⚠️ Fine for BiciMAD; lenient parsing for other networks is open (Q-026 e) |
| Ids across feeds | Same set | Same 679 ids, no duplicates | Joined by id; duplicates keep the first entry | ✅ |
| `status = IN_SERVICE` | **Not in GBFS** (PBSC extension) | 665 `IN_SERVICE`, 14 `NOT_IN_SERVICE` | Applied only when present; `is_installed` and `is_renting` decide otherwise (D-047) | ✅ |
| `num_bikes_available` vs overflow | Bikes at the station available for rental | 164 stations with `num_bikes_overflow` > 0 (977 bikes) in one snapshot; the feed's own `vehicle_types_available` counts them, as `geofenced_count` | `num_bikes_available` only (D-048) | ⚠️ Provisional until checked on site; the smoke test lists candidates |
| `last_reported` | POSIX time of the station's last report | Median 137 s old; `0` on the virtual station | Stations silent > 60 min are not selected / shown "Unavailable"; virtual and `0` exempt (D-046) | ✅ |
| `last_updated` (document) | POSIX time the data was last updated | 0–40 s old | Data time = older of download and `last_updated` (D-045) | ✅ |
| Licence | Optional `license_url`/`license_id`/`attribution_*` in `system_information` | Absent in the feed; EMT's catalogue states CC BY-NC 2.0 | Credits per D-049 | ✅ (TF-003) |
| Transport | HTTPS | HTTPS everywhere, gzip served | HTTPS enforced before and after redirects; gzip requested by `dart:io` by default | ✅ |
| Caching | `ttl` per document | `ttl` 0–15 s; `Cache-Control: max-age=15`; **no `ETag`, no `Last-Modified`** | — | No conditional requests possible (see §4) |

## 3. Errors and the last good snapshot

| Failure | Notice | Snapshot | Discovery again? | Where |
|---|---|---|---|---|
| DNS, refused or dropped connection (`ClientException`) | No connection | Kept with its time | No | `GbfsClient` |
| TLS failure (captive portal, wrong clock) | No connection [P] | Kept | No | `GbfsClient` (Q-026) |
| No answer within 15 s | Service unavailable; the request is also aborted | Kept | No | `GbfsClient` (D-037) |
| HTTP 404 | Service unavailable if it persists | Kept | **Yes, once** | `GbfsClient` + `RefreshService` (D-044) |
| HTTP ≠ 200 and ≠ 404 | Service unavailable | Kept | No | `GbfsClient` |
| Empty or invalid JSON, invalid GBFS | Service unavailable if it persists | Kept | **Yes, once** | `GbfsClient` + `RefreshService` (D-044) |
| Redirect to a non-HTTPS URL | Service unavailable | Kept | No | `GbfsClient` (NFR-SEC-02) |
| Discovery fails while URLs are stored | none (old URLs used) | — | — | `RefreshService` (FR-DAT-08) |
| Any other exception | Service unavailable [P] | Kept | No | `RefreshService` (Q-026) |
| An `Error` (programming bug) | Service unavailable, then rethrown for crash reports [P] | Kept | No | `RefreshService` (Q-026) |

Concurrency (audit finding F-04): a refresh never overwrites a newer one. A failed refresh re-reads the stored snapshot before recording its notice. An automatic refresh writes a widget only if it still holds the snapshot read at the start (same `fetchedAt` and ids). The store has no transactions, so a write that lands between that final read and the write can still be lost. That window is now a few milliseconds instead of the whole download. Tests: `test/data/refresh_service_test.dart`, group "concurrent refreshes".

No retries inside a refresh, apart from the one after discovery: a failed manual refresh shows its notice right away, and the next automatic cycle retries (Q-030).

## 4. Traffic and timing (measured 2026-11-30, desktop on fixed broadband)

| Request | Wire (gzip) | Decoded | Time |
|---|---|---|---|
| Discovery via `datos.madrid.es` (2 redirects, no longer used) | 0.4 KB | 3.6 KB | 2.8 – 9.8 s (4 samples) |
| Discovery, EMT-published URL (D-044) | 0.4 KB | 3.5 KB | 0.15 – 0.38 s |
| `station_status` | ~12 KB | ~285 KB | 0.1 – 0.8 s |
| `station_information` | ~95 KB | ~550 KB | 0.8 – 1.2 s |

| Flow (`tool/gbfs_smoke.dart`, 3 runs) | Before D-044 | After D-044 |
|---|---|---|
| Manual, first run | 3 requests, 6.0 s | 3 requests, 0.36 – 0.67 s |
| Manual, cached `station_information` | 2 requests, 4.8 s | **1 request, 0.13 – 0.14 s** |
| Automatic | 1 request, 0.8 s | 1 request, 0.10 – 0.15 s |

Consequences:
- **Data usage is ~24× lower than the old estimate.** The feeds are gzip-compressed and `dart:io` asks for gzip by default. An automatic refresh every 15 min is about 96 × 12 KB ≈ **1.1 MB/day**, not 28 MB/day (TF-001 assumed uncompressed sizes).
- **The manual refresh is now far inside the 5 s p90 target** (NFR-PERF-01) on this link. Still to measure on 4G on the phone, together with the GPS wait.
- **Conditional requests are not possible.** There is no `ETag` and no `Last-Modified`. `If-Modified-Since` is ignored (HTTP 200). A plain `If-None-Match` is ignored, and in one probe two `If-None-Match` values (`"x"` and `*`) returned **HTTP 400**. Do not send conditional headers.
- **Connection reuse:** `GbfsClient` uses the `http.Client` it receives. The platform layer should create one `IOClient` per refresh and close it afterwards, so the requests share a TLS connection.

## Testing

| Kind | What | Command | Network |
|---|---|---|---|
| Unit | Parser edge cases, field types, ids, malformed documents, `last_updated`, `last_reported`, optional docks, real anomalies (`test/fixtures/gbfs/anomalies/`); domain rules for silent stations and data time | `flutter test test/data/gbfs_parser_test.dart test/domain` | None |
| Integration | `GbfsClient` + `RefreshService` with `MockClient` (`FakeFeed`): call order, stored URLs and discovery triggers, caching, persistence, errors, timeouts, concurrent refreshes | `flutter test test/data` | None |
| Random origins | 200 seeded random origins (around Sol, across Madrid, anywhere on Earth) × compact/expanded, at times when more and more stations fall silent, checked against an oracle computed from the raw fixture JSON, in four storage situations: nothing stored, URLs and station coordinates stored, automatic refresh with stored URLs, automatic refresh after losing them | `flutter test test/data/random_locations_test.dart` | None |
| Smoke-test tool checks | `tool/src/gbfs_checks.dart` against fixtures; byte metering against a loopback server | `flutter test test/tool` | Loopback only |
| Live smoke | Real endpoints, GBFS structure, freshness, ids across feeds, parser compatibility, overflow candidates to check on site, app flows with request and byte counts | `dart run tool/gbfs_smoke.dart [--json] [--no-flows]` | **Internet**; on demand only, never in CI |

The live smoke test uses an in-memory store (never the app's storage) and a fixed public point, Puerta del Sol, as origin: never a user location. Exit code 1 means a check failed. To keep the output, pipe it (`| tee report.txt`): with the snap install of Flutter, `> file` loses it.

## Open points

- Q-026 [P]: error mapping (TLS → No connection; other exceptions → Service unavailable; Errors rethrown), repeated ids; not decided: numeric ids, a feed whose entries are all malformed.
- Q-030: retry policy.
- D-048 is provisional: check on site whether overflow bikes can be rented (use the station list from the smoke test).
- Measure the manual refresh on 4G on the phone (NFR-PERF-01, AC-10.5).
