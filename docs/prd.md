# PRD — BiciRadar (MVP)

> Version 0.2 · 2026-11-25 · Status: draft for review
> `D-xxx` refers to [decision-log.md](decision-log.md), `Q-xxx` to [open-questions.md](open-questions.md) and `TF-xxx` to [technical-findings.md](technical-findings.md).

## 1. Vision

Picking up a public bike in Madrid starts on the phone's home screen: at a glance, without opening apps or maps, know which nearby station has bikes.

## 2. Problem

To find out whether nearby stations have bikes, today you open the official BiciMAD app, wait for the map to load and look for the stations. For a quick decision (bike, walk or metro?) that is too many steps.

## 3. Users and use cases

**Primary user:** someone who uses BiciMAD in Madrid and wants to **pick up a bike** near where they are (D-005).

| ID | Use case |
|---|---|
| UC-1 | Before leaving, checks in the widget how many bikes the nearby stations have. |
| UC-2 | The nearest station is empty: sees other nearby stations with bikes in the same widget. |
| UC-3 | Decides to go to a station and opens the walking route with one tap. |
| UC-4 | About to unlock the bike: opens the official BiciMAD app from the widget. |

**Assumption (not validated):** the problem exists for users other than the product owner. The 7-vote survey only served to choose the visual style.

## 4. Product objectives

1. Show the bike availability of nearby stations on the home screen, without opening any app.
2. Always make clear how old the data is and whether it may be outdated (never presented as "real time", D-004).
3. Publish on Google Play a free, simple, privacy-respecting app as a portfolio project (D-001).

## 5. Value proposition

- **At a glance:** available bikes, free docks, distance and a colour code per station.
- **No friction:** no account, no map, no backend; location never leaves the device.
- **Complements BiciMAD, does not replace it:** the widget leads to the official app to unlock the bike.

## 6. MVP scope

**Included:**
- Single network: **BiciMAD**, with data from the open **GBFS** feed (D-008). The network is defined as configuration so other networks can be added later (D-017, D-018).
- **Two fixed-size widgets:** compact 2×2 (1 station) and expanded 4×2 (3 stations), not resizable (D-003, D-023).
- **Stations shown:** the nearest in-service stations within a 1 km radius; empty ones are shown in red, out-of-service ones are not (D-009, D-010, D-012).
- **Per-station data:** bikes, free docks, straight-line distance and traffic light (0 / 1–3 / ≥ 4) (D-006, D-021).
- **Manual refresh with location**, and automatic availability refresh every ~15 min without location (D-002, D-007).
- **Indicators** for data age, stale data (> 15 min) and network or service errors (D-013, D-028).
- **Actions:** tapping a station opens the walking route in Maps; an icon opens the operator's app (D-014, D-019).
- **Per-widget configuration when adding it:** choice of 3 visual styles and precise location request (D-024, D-027).
- **Minimal app:** welcome, instructions, permission status and credits (D-011, D-027).
- **Languages** Spanish and English; Android 8.0 or later (D-015, D-016).
- **Crashlytics** for crash reports (D-026).

**Excluded from the MVP** (backlog): favourites, commute mode, alternatives beyond the radius (D-030), dark mode (D-025), other networks and network detection by location (D-018), real walking distance or time (D-021), background location (D-002), station list and settings in the app (D-011), usage analytics (D-026), resizable widget (D-023).

**Out of product scope:** reserving or unlocking bikes, payments, user accounts, own maps.

## 7. Success metrics

Measured with Play Console and Crashlytics (D-026). Targets confirmed in D-038.

| ID | Metric | Source | Target |
|---|---|---|---|
| M-1 | Crash-free users | Crashlytics | ≥ 99 % |
| M-2 | User-perceived ANR rate | Play Console (Android vitals) | < 0.47 % (Play's bad-behaviour threshold) |
| M-3 | Average rating | Play Console | ≥ 4.0 |
| M-4 | 30-day active installs vs. installs | Play Console | Baseline; no target in the MVP |

Accepted limitation: without usage analytics, how much the widget is used cannot be measured directly.

## 8. Assumptions

| ID | Assumption | Validation |
|---|---|---|
| A-1 | BiciMAD's GBFS feed stays public, stable and unauthenticated. | Verified 2026-11-25 (TF-001); needs monitoring |
| A-2 | The feed's licence allows reuse with attribution in a published app. | Verified 2026-11-30: CC BY-NC 2.0, non-commercial use only (D-049, TF-003) |
| A-3 | A foreground location can be requested from a widget tap with Flutter, `home_widget` and Geolocator. | Prototype (Q-003) |
| A-4 | A ~15 min WorkManager refresh is acceptable for battery and data (~12 KB per cycle with gzip, TF-007). | Measure on device (TF-004, TF-007) |
| A-5 | Common launchers render fixed 2×2 and 4×2 widgets correctly. | Device testing (D-023) |

## 9. Constraints

- No own backend, no accounts, no embedded maps.
- No secrets or API keys in the APK.
- No background location permission.
- Comply with Google Play policies (permissions, data-safety form, privacy policy).
- Android limits refresh frequency (~15 min minimum, may be delayed by Doze).
- Intended stack: Flutter, `home_widget`, Geolocator and SharedPreferences (technical direction, not a requirement).

## 10. Risks

| ID | Risk | Mitigation |
|---|---|---|
| R-1 | The GBFS feed changes or shuts down. | The source is configurable (D-018); CityBikes as fallback (TF-005). |
| R-2 | Manufacturers with aggressive battery management (Xiaomi, Samsung…) delay or cancel automatic refresh. | Stale-data indicator (D-013) and manual refresh always available. |
| R-3 | Three styles multiply design and testing work (Q-011). | Design Turquoise Motion first; the other styles reuse its structure. |
| R-4 | Data usage of automatic refresh (~1.1 MB/day if continuous with gzip, TF-007; ~28 MB/day uncompressed). | Cache `station_information` for 24 h (D-033); no scheduled work without widgets. |
