# BiciRadar

An Android home-screen widget that shows bike availability at the nearest **BiciMAD** (Madrid's public bike-sharing) stations at a glance — without opening the official app or a map.

## Three styles, your choice

Each widget can use any of the three styles, chosen when you place it. Turquoise Motion is the default.

| | Compact 2×2 | Expanded 4×2 |
|---|---|---|
| **Turquoise Motion** | <img src="assets/01%20%C2%B7%20Turquoise%20motion/Compact/High.png" alt="Compact widget, Turquoise Motion style" height="140"> | <img src="assets/01%20%C2%B7%20Turquoise%20motion/Expanded/High/3%20stations.png" alt="Expanded widget, Turquoise Motion style" height="140"> |
| **Urban Signal** | <img src="assets/02%20%C2%B7%20Urban%20signal/Compact/High.png" alt="Compact widget, Urban Signal style" height="140"> | <img src="assets/02%20%C2%B7%20Urban%20signal/Expanded/High/3%20stations.png" alt="Expanded widget, Urban Signal style" height="140"> |
| **Quiet Mobility** | <img src="assets/03%20%C2%B7%20Quiet%20mobility/Compact/High.png" alt="Compact widget, Quiet Mobility style" height="140"> | <img src="assets/03%20%C2%B7%20Quiet%20mobility/Expanded/High/3%20stations.png" alt="Expanded widget, Quiet Mobility style" height="140"> |

> **Status:** in development. Business logic, data access and translations are done and tested; the Android widget itself is next. The images are design references: some states are still being designed.

## What it does (MVP)

- **Compact 2×2** widget with the nearest station, **expanded 4×2** with up to three, within 1 km.
- Available bikes, free docks, straight-line distance and a **traffic light** (red 0 · orange 1–3 · green ≥ 4).
- Manual refresh with your location; automatic availability refresh every ~15 min **without** location.
- Always shows how old the data is; keeps the last data when offline.
- Tap a station for the walking route in Maps; tap the operator icon to open BiciMAD.
- Three visual styles to choose from, Spanish and English, Android 8.0+.

## Principles

- **No backend, no accounts, no API keys.** Data comes from BiciMAD's open [GBFS](https://gbfs.org) feed.
- **Your location never leaves the phone.** No background location.
- **Network as configuration.** Built so other GBFS networks (e.g. BiciNRivas) can be added later.

## Documentation

Product and requirements docs live in [`docs/`](docs/README.md): PRD, SRS, user stories, decision log, open questions and a generated traceability matrix.

## Development

Stack: Flutter with pure Dart business logic (`lib/domain`), the GBFS client and local storage (`lib/data`), Spanish/English strings (`lib/l10n`). Planned for the widget: [`home_widget`](https://pub.dev/packages/home_widget), Geolocator, WorkManager.
Rules for contributors and AI agents: [AGENTS.md](AGENTS.md) · [CONTRIBUTING.md](CONTRIBUTING.md).

```bash
flutter pub get
dart format --set-exit-if-changed . && flutter analyze && flutter test
python3 -m unittest discover -s tests/tools      # agent tools
python3 .agents/tools/traceability.py --check    # requirements coverage
```

## Data

Station data: [EMT Madrid (BiciMAD) GBFS feed](https://datos.emtmadrid.es/dataset/gbfs-general-bikeshare-feed-specification-de-bicimad), licensed under [CC BY-NC 2.0](https://creativecommons.org/licenses/by-nc/2.0/). BiciRadar modifies it (station names without their number, distances). BiciRadar is an independent, non-commercial project, not affiliated with EMT Madrid or BiciMAD.

The feed snapshots in `test/fixtures/gbfs/` are that data, under CC BY-NC 2.0 (see [test/fixtures/gbfs/README.md](test/fixtures/gbfs/README.md)), not under this repository's MIT licence.

## Licence

[MIT](LICENSE) © 2026 Cristian A. Vlad.
