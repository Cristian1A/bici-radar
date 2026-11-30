# GBFS fixtures

Snapshots of BiciMAD's GBFS 2.3 feeds used by the tests:

| Folder | Contents | Taken |
|---|---|---|
| `madrid-sol/` | Discovery, `station_information` and `station_status`, trimmed to 77 stations within 1.5 km of Puerta del Sol (`.agents/tools/gbfs_snapshot.py`) | 2026-11-26 |
| `anomalies/` | Four real stations showing edge cases (see its README) | 2026-11-30 |

**Attribution.** Data: [EMT Madrid (BiciMAD)](https://datos.emtmadrid.es/dataset/gbfs-general-bikeshare-feed-specification-de-bicimad), licensed under [CC BY-NC 2.0](https://creativecommons.org/licenses/by-nc/2.0/). The snapshots are trimmed (stations, fields kept verbatim). These files are **not** covered by the repository's MIT licence and may not be used commercially (D-043, D-049).
