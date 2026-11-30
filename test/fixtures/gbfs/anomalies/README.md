# Anomalies fixture

Four real BiciMAD stations copied verbatim from the live GBFS 2.3 feeds on
2026-11-30 (see TF-007), chosen because they show edge cases:

| station_id | Why |
|---|---|
| `2477` | Virtual station (`is_virtual_station: true`), `last_reported: 0`, `num_bikes_available: 0` but `num_bikes_overflow: 1` |
| `1975` | `IN_SERVICE`, `last_reported` over 1 h old, `num_bikes_available: 0` but `num_bikes_overflow: 1` |
| `1428` | `NOT_IN_SERVICE`, `is_renting: false`, `last_reported` days old |
| `1406` | A normal station, as a control |

Data: EMT Madrid (BiciMAD), CC BY-NC 2.0 — see [../README.md](../README.md).
