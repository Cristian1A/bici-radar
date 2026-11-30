---
name: architecture
description: Code structure, layers and dependencies of the BiciRadar Flutter app and its Android widget. Use it when creating the Flutter project, adding modules, moving logic between layers or adding a dependency.
---

# Architecture

> Status: `lib/domain/` and `lib/data/` exist and are tested. `android/` is generated (application id `io.github.cristian1a.biciradar`, D-042; minSdk 26) with no widget yet. `lib/l10n/` holds the ES/EN strings (gen-l10n). `lib/platform/` only has `key_value_store.dart` (shared_preferences); location, scheduling and the widget bridge are pending.
> The widget-refresh and location mechanism is still an open question (`Q-003`): validate it with a prototype before building on it.

## Layout

```
lib/
├── main.dart                 # App entry: the single app screen (FR-APP-*)
├── domain/                   # PURE Dart. No Flutter, no Android, no I/O.
│   ├── station.dart          # Station, Availability, Snapshot value types
│   ├── selection.dart        # in-service filter, radius, sort, top-N  (FR-SEL-*)
│   ├── traffic_light.dart    # 0 / 1–3 / ≥4 → red / orange / green     (FR-DSP-05)
│   ├── formatting.dart       # name prefix, distance, relative age     (FR-DSP-03/04/06)
│   ├── widget_state.dart     # S1–S8 state model (srs.md §6)
│   └── distance.dart         # DistanceCalculator interface + geodesic (NFR-EXT-02)
├── data/                     # Pure Dart + package:http. No Flutter, no plugins.
│   ├── network_config.dart   # Network registry: name, GBFS URL, area, operator app (NFR-EXT-01)
│   ├── gbfs_parser.dart      # GBFS 2.3 JSON → domain types, join by station_id (FR-DAT-01/02)
│   ├── gbfs_client.dart      # HTTPS GETs (also after redirects), 15 s timeout + abort, failure → notice (FR-ERR-01/02)
│   ├── snapshot_store.dart   # KeyValueStore interface + JSON for snapshots, info cache, feeds
│   └── refresh_service.dart  # Manual/automatic refresh, stored feed URLs + rediscovery, 24 h info cache (FR-DAT-03..08, FR-REF-02)
├── platform/
│   ├── key_value_store.dart  # Plugin-backed KeyValueStore for data/snapshot_store.dart
│   ├── location.dart         # Geolocator wrapper: precise, 10 s timeout, last-known ≤ 5 min (FR-LOC-*)
│   ├── refresh_scheduler.dart# WorkManager periodic job (FR-REF-*)
│   └── widget_bridge.dart    # home_widget: push state to the native widget, receive taps
└── l10n/                     # ES + EN strings (NFR-I18N-01, D-015)
    ├── app_en.arb, app_es.arb# Source strings; `flutter gen-l10n` writes generated/ (committed)
    ├── language.dart         # Spanish if the system is Spanish, else English; lookup without BuildContext
    └── widget_text.dart      # Domain values (age, notice, state, row) → localized text
tool/                         # Dev tools run on demand (not shipped): gbfs_smoke.dart + src/
android/app/src/main/
├── res/layout/               # RemoteViews layouts: compact 2×2, expanded 4×2, per style
└── kotlin/…/                 # AppWidgetProviders + configuration Activity (FR-CFG-*)
```

## Dependency direction

`platform` → `data` → `domain`. Never the reverse.

- `domain/` imports nothing outside the Dart SDK. This keeps the business rules testable with plain `dart test` and portable to other networks.
- `data/` knows GBFS and storage, never widgets or Android.
- `platform/` is the only layer that touches Flutter plugins, Android APIs or `home_widget`.

## Principles

- **Separate computing from drawing.** A function that selects stations or decides a color returns data; the widget layer only renders a `WidgetState`.
- **The network is configuration, not code.** Nothing BiciMAD-specific outside `network_config.dart` (D-018). Adding BiciNRivas must be adding one entry.
- **Distance is an interface.** The MVP uses straight-line geodesic distance (D-021); a routing provider could replace it later.
- **The widget never renders blank.** Always render from the persisted snapshot first, then refresh (NFR-REL-01).
- **No background location.** Never declare `ACCESS_BACKGROUND_LOCATION` (FR-LOC-02).
- **No secrets.** Only public, unauthenticated feeds (NFR-SEC-01).
- **Bandwidth:** the periodic job downloads only `station_status`; `station_information` is cached for 24 h (D-033).

## Adding a dependency

1. Check that it is maintained and supports Android API 26+ (NFR-COMP-01).
2. Add it to `pubspec.yaml` and justify it in the PR description.
3. If it collects data (analytics, ads), stop: only Crashlytics is allowed (D-026), and it needs a Play data-safety update.

## When adding a module

1. Put it in the right layer; if it needs Flutter imports, it is not `domain/`.
2. Add its test (see the `testing` skill).
3. Reference the `FR-*`/`NFR-*` it implements in a short doc comment.
4. Update the layout above if it changes.
