---
name: testing
description: Write and run tests for BiciRadar (Dart domain logic, GBFS parsing, widget states) and for the agent tools. Use it when adding features, fixing bugs, turning acceptance criteria into tests, or when coverage is requested.
---

# Testing

## When to use it
- When creating or changing code in `lib/` or `.agents/tools/`.
- When reproducing a bug: first a failing test, then the fix.
- When implementing a user story: each acceptance criterion `AC-x.y` should have a test case `TC-x.y` (see `docs/traceability.md`).

## Conventions

- **Flutter/Dart:** `test/` mirrors `lib/` (`lib/domain/selection.dart` → `test/domain/selection_test.dart`).
- Name tests after the behavior and the criterion: `test('AC-07.2 shows only 2 stations when only 2 are within 1 km', …)`.
- Write Given/When/Then as arrange/act/assert blocks.
- **Domain tests are pure:** no plugins, no network, no clock. Inject `now` and the user's position.
- **GBFS fixtures:** real snapshots stored in `test/fixtures/gbfs/`, produced with `python3 .agents/tools/gbfs_snapshot.py`. Never call the live feed from tests.
- **Platform code** (`lib/platform/`) is tested behind interfaces with fakes; real-device behavior goes in the manual checklist of the MVP validation.
- **UI layers (D-041):**
  | Layer | Tool | Where | Runs in CI |
  |---|---|---|---|
  | Domain and data logic | `flutter test` | `test/` | Yes |
  | Native widget layouts (RemoteViews, every state × style × size) | Roborazzi screenshot tests | `android/app/src/test/` | Yes (JVM, no emulator) |
  | Flutter app screens (P1 setup, P2 home) | Golden tests (`matchesGoldenFile`) | `test/` | Yes |
  | End-to-end: permission dialogs, widget taps, Maps and operator intents | Patrol | `integration_test/` | Emulator only |
  Selenium and Playwright are **not** used: they drive browsers and cannot reach a home-screen widget or system dialogs.
- **Data layer, three kinds of test** (details in `docs/gbfs-integration.md`):
  | Kind | Where | Network |
  |---|---|---|
  | Unit: parser, field types, malformed documents, real anomalies | `test/data/gbfs_parser_test.dart`, `test/fixtures/gbfs/` | None |
  | Integration: `GbfsClient` + `RefreshService` with `FakeFeed` (`MockClient`): call order, cache, persistence, errors, concurrent refreshes (`FakeFeed.hold`) | `test/data/` | None |
  | Live smoke: `dart run tool/gbfs_smoke.dart` | `tool/`; its checks are tested offline in `test/tool/` | Internet, on demand only |
  Never call the live feed from `flutter test` and never make CI depend on BiciMAD.
- **Agent tools:** `unittest` (standard library), in `tests/tools/test_<tool>.py`; filesystem tests use a temporary directory and never write into the repo.

## Example (domain)

```dart
import 'package:test/test.dart';
import 'package:bici_radar/domain/traffic_light.dart';

void main() {
  group('trafficLight (FR-DSP-05)', () {
    test('AC-08.1 zero bikes is red', () {
      expect(trafficLight(bikes: 0), TrafficLight.red);
    });
    test('AC-08.2 one to three bikes is orange', () {
      for (final n in [1, 2, 3]) {
        expect(trafficLight(bikes: n), TrafficLight.orange);
      }
    });
    test('AC-08.3 four or more bikes is green', () {
      expect(trafficLight(bikes: 4), TrafficLight.green);
    });
  });
}
```

## Boundaries worth a test

| Rule | Boundaries |
|------|------------|
| Radius 1 km (D-009) | 999 m, 1000 m (included), 1001 m |
| Traffic light (D-006) | 0, 1, 3, 4 |
| Stale data (D-013) | 15 min exactly, 15 min + 1 s |
| Last known location (D-029) | 5 min exactly, 5 min + 1 s |
| Feed timeout (D-037) | 15 s |
| Relative age (D-035) | 59 s, 1 min, 59 min, 60 min |
| Distance format (FR-DSP-04) | 244 m → "240 m", 245 m → "250 m", 1000 m → "1 km" |
| Out of service (FR-SEL-01) | each of `is_installed`, `is_renting`, `status` false on its own |

## Commands

```bash
flutter test                         # all Dart tests
flutter test test/domain             # domain only
flutter test --coverage
python3 -m unittest discover -s tests/tools   # agent tools
python3 .agents/tools/traceability.py --check # docs coverage
dart run tool/gbfs_smoke.dart                 # live BiciMAD check, on demand (to save it: | tee f; not > f)
```

## Checklist
- [ ] Normal case, boundary case and error case (feed down, timeout, no permission, no location).
- [ ] Test names cite the `AC-x.y` or `FR-*` they verify.
- [ ] No test hits the network or depends on the real clock or location.
- [ ] All checks pass before finishing.
