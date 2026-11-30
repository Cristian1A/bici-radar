# GBFS integration — BiciMAD data layer

> Status 2026-11-30. How `lib/data/` talks to BiciMAD's GBFS 2.3 feeds, what was verified against the live service ([TF-007](technical-findings.md#tf-007--live-gbfs-validation--verified-2026-11-30)) and what is still open.
> Re-check the live service at any time with `dart run tool/gbfs_smoke.dart` (see [Testing](#testing)).

## 1. Call map

```
NetworkConfig.discoveryUrl (datos.madrid.es)
   │  GET, follows 2 redirects → madrid.publicbikesystem.net/customer/gbfs/v2/gbfs.json
   ▼
parseDiscovery(language: 'en')        → GbfsFeeds {station_information, station_status}  (HTTPS only)
   │
GbfsClient._get (15 s timeout + abort, HTTPS checked before and after redirects)
   │        ├─ station_status       → parseStationStatus       → Map<id, Availability>
   │        └─ station_information  → parseStationInformation  → List<StationInfo>
   ▼
joinStations (by station_id) → selectNearest (domain) → Snapshot → SnapshotStore (per widget)
   ▲
RefreshService: manualRefresh / automaticRefresh / recordLocationFailure
```

### Requests per flow, in order

| Flow | Requests | When `station_information` is downloaded |
|---|---|---|
| Manual refresh (`manualRefresh`) | 1. discovery · 2. `station_status` · 3. `station_information` (only if needed) | No cache, cache older than 24 h, or an unknown `station_id` in `station_status` (FR-DAT-03) |
| Automatic refresh (`automaticRefresh`) | 1. `station_status` (discovery only if the stored feed URLs were lost) | Never (FR-DAT-05) |
| Location failure (`recordLocationFailure`) | none | — |

One `station_status` download serves every widget in an automatic refresh. Widgets without stations download nothing.

### What each feed provides and what is discarded

| Feed | Read | Discarded (present in BiciMAD's feed) |
|---|---|---|
| discovery (`gbfs.json`) | `data.<lang>.feeds[].{name,url}` for the two station feeds | `last_updated`, `ttl`, other feeds (`system_information`, `vehicle_types`, `geofencing_zones`, `system_regions`, `system_pricing_plans`, `gbfs_versions`) |
| `station_information` | `station_id`, `name`, `lat`, `lon` | `capacity`, `address`, `short_name`, `is_virtual_station`, `station_area` (polygons: most of the 560 KB), `rental_uris`, PBSC `_*` fields, document `last_updated`/`ttl` |
| `station_status` | `station_id`, `num_bikes_available`, `num_docks_available`, `is_installed`, `is_renting`, `status` (PBSC extension) | `is_returning`, `last_reported`, `num_bikes_disabled`, `num_docks_disabled`, `num_bikes_overflow`, `vehicle_types_available`, document `last_updated`/`ttl` |

`system_information` is not requested by the app.

## 2. GBFS 2.3 compatibility

| Topic | Spec | BiciMAD (2026-11-30) | App | Verdict |
|---|---|---|---|---|
| Version | 2.3 | 2.3 (1.1 and 3.0 also advertised) | Parses the 2.x discovery layout | ✅ |
| Discovery languages | `data.<lang>` | `en`, `fr`, `nl`, `es` | Reads `en`, falls back to the first | ✅ |
| Required `station_information` fields | `station_id`, `name`, `lat`, `lon` | All 679 present, right types | Required | ✅ |
| Required `station_status` fields | `station_id`, `num_bikes_available`, `is_installed`, `is_renting`, `is_returning`, `last_reported`; `num_docks_available` except virtual stations | All present | Requires `num_docks_available` too; ignores `is_returning` and `last_reported` | ⚠️ A virtual station without docks would be skipped (none today) |
| Booleans | JSON booleans | Booleans | Accepts booleans and 0/1 | ✅ |
| `station_id` type | String | String | String only; numeric ids are skipped | ⚠️ Fine for BiciMAD; lenient parsing for other networks is open (Q-026) |
| Ids across feeds | Same set | Same 679 ids, no duplicates | Joined by id; duplicates keep the first entry | ✅ |
| `status = IN_SERVICE` | **Not in GBFS** (PBSC extension) | 665 `IN_SERVICE`, 14 `NOT_IN_SERVICE` | Required for "in service" (D-010) | ⚠️ A network without `status` would show no stations (Q-028, NFR-EXT-01) |
| `num_bikes_available` | Bikes physically at the station available for rental | 7 in-service stations with 0 here but `num_bikes_overflow` > 0 | Uses `num_bikes_available` only | ⚠️ Product question (Q-028) |
| `last_reported` | POSIX time of the station's last report | One virtual station with `0`; one in-service station silent for > 1 h | Ignored | ⚠️ Freshness policy open (Q-027) |
| Licence fields in `system_information` | Optional `license_url`/`license_id`/`attribution_*` | Absent | — | ❌ Licence still unconfirmed (Q-002) |
| Transport | HTTPS | HTTPS everywhere, gzip served | HTTPS enforced before and after redirects; gzip requested by `dart:io` by default | ✅ |
| Caching | `ttl` per document | `ttl` 0–15 s; `Cache-Control: max-age=15`; **no `ETag`, no `Last-Modified`** | — | No conditional requests possible (see §4) |

## 3. Errors and the last good snapshot

| Failure | Notice | Snapshot | Where |
|---|---|---|---|
| DNS, refused or dropped connection (`ClientException`) | No connection | Kept with its time | `GbfsClient` |
| TLS failure (captive portal, wrong clock) | No connection [P] | Kept | `GbfsClient` (Q-026) |
| No answer within 15 s | Service unavailable; the request is also aborted | Kept | `GbfsClient` (D-037) |
| HTTP ≠ 200, empty or invalid JSON, invalid GBFS | Service unavailable | Kept | `GbfsClient` |
| Redirect to a non-HTTPS URL | Service unavailable | Kept | `GbfsClient` (NFR-SEC-02) |
| Any other exception | Service unavailable [P] | Kept | `RefreshService` (Q-026) |
| An `Error` (programming bug) | Service unavailable, then rethrown for crash reports [P] | Kept | `RefreshService` (Q-026) |

Concurrency (audit finding F-04): a refresh never overwrites a newer one. A failed refresh re-reads the stored snapshot before recording its notice. An automatic refresh writes a widget only if it still holds the snapshot read at the start (same `fetchedAt` and ids). The store has no transactions, so a write that lands between that final read and the write can still be lost. That window is now a few milliseconds instead of the whole download. Tests: `test/data/refresh_service_test.dart`, group "concurrent refreshes".

No retries inside a refresh: a failed manual refresh shows its notice right away, and the next automatic cycle retries (Q-030).

## 4. Traffic and timing (measured 2026-11-30, desktop on fixed broadband)

| Request | Wire (gzip) | Decoded | Time |
|---|---|---|---|
| Discovery via `datos.madrid.es` (2 redirects) | 0.4 KB | 3.6 KB | **2.8 – 9.8 s** (4 samples) |
| Discovery direct (`madrid.publicbikesystem.net`) | 0.4 KB | 3.6 KB | 0.15 s |
| `station_status` | ~12 KB | ~285 KB | 0.5 – 0.8 s |
| `station_information` | ~95 KB | ~550 KB | 0.8 s |

| Flow (`tool/gbfs_smoke.dart`) | Requests | Wire | Time |
|---|---|---|---|
| Manual, first run | 3 | 106.5 KB | 6.0 s |
| Manual, cached `station_information` | 2 | 12.1 KB | 4.8 s |
| Automatic | 1 | 11.7 KB | 0.8 s |

Consequences:
- **Data usage is ~24× lower than the old estimate.** The feeds are gzip-compressed and `dart:io` asks for gzip by default. An automatic refresh every 15 min is about 96 × 12 KB ≈ **1.1 MB/day**, not 28 MB/day (TF-001 assumed uncompressed sizes).
- **The `datos.madrid.es` redirect hop dominates the manual refresh.** On a desktop link the manual refresh already takes 4.8 s against the 5 s p90 target (NFR-PERF-01), and most of it is discovery (Q-029).
- **Conditional requests are not possible.** There is no `ETag` and no `Last-Modified`. `If-Modified-Since` is ignored (HTTP 200). A plain `If-None-Match` is ignored, and in one probe `If-None-Match: *` combined with another value returned **HTTP 400**. Do not send conditional headers.
- **Connection reuse:** `GbfsClient` uses the `http.Client` it receives. The platform layer should create one `IOClient` per refresh and close it afterwards, so that the 2–3 requests to `madrid.publicbikesystem.net` share a TLS connection.

## Testing

| Kind | What | Command | Network |
|---|---|---|---|
| Unit | Parser edge cases, field types, ids, malformed documents, real anomalies (`test/fixtures/gbfs/anomalies/`) | `flutter test test/data/gbfs_parser_test.dart` | None |
| Integration | `GbfsClient` + `RefreshService` with `MockClient` (`FakeFeed`): call order, discovery, caching, persistence, errors, timeouts, concurrent refreshes | `flutter test test/data` | None |
| Random origins | 200 seeded random origins (around Sol, across Madrid, anywhere on Earth) × compact/expanded, checked against an oracle computed from the raw fixture JSON, in four storage situations: nothing stored, feeds and station coordinates stored, automatic refresh with stored feed URLs, automatic refresh after losing them | `flutter test test/data/random_locations_test.dart` | None |
| Smoke-test tool checks | `tool/src/gbfs_checks.dart` against fixtures; byte metering against a loopback server | `flutter test test/tool` | Loopback only |
| Live smoke | Real endpoints, GBFS structure, freshness, ids across feeds, parser compatibility, app flows with request and byte counts | `dart run tool/gbfs_smoke.dart [--json] [--no-flows]` | **Internet**; on demand only, never in CI |

The live smoke test uses an in-memory store (never the app's storage) and a fixed public point, Puerta del Sol, as origin: never a user location. Exit code 1 means a check failed. Warnings point to the open questions below.

## Open points

- Q-026 [P]: error mapping (TLS → No connection; other exceptions → Service unavailable; Errors rethrown), repeated ids, numeric ids, a feed whose entries are all malformed.
- Q-027: data freshness policy (`fetchedAt` vs `last_updated` vs `last_reported`).
- Q-028: non-standard `status` field, overflow bikes and virtual stations.
- Q-029: reading discovery on every manual refresh costs 3–10 s.
- Q-030: retry policy.
