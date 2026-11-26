# Open questions — BiciRadar

Statuses: **Open** · **In design** · **Resolved → D-xxx** · **Dropped**.

| ID | Question | Impact | Blocks | Status |
|---|---|---|---|---|
| Q-001 | If fewer than N stations are within 1 km (e.g. 2 in the expanded widget), show only those 2 or fill with farther stations? | Widget content in outlying areas | SRS (selection FRs) | Resolved → D-012 |
| Q-002 | Licence and terms of use of the GBFS feed: what attribution do they require? | Credits screen and Play publication | Publication | Open: secondary sources say the source and the update date must be cited; official text still missing (TF-003) |
| Q-003 | Exact mechanism to request location from a widget tap with Flutter, `home_widget` and Geolocator | Feasibility of manual refresh | Technical design | Open (TF-004): validate with a prototype |
| Q-004 | Age threshold for stale data | "Outdated data" state | SRS | Resolved → D-013 |
| Q-005 | The designs have no Refresh, Maps or operator controls. Where and how do they go, especially in 2×2? | Visual design | UI implementation | In design (partly delivered 2026-11-26: refresh and operator icons in the header, chevron affordance on rows) → [design-brief-figma.md](design-brief-figma.md#delivery-status) |
| Q-006 | Are the Maps and BiciMAD actions per station or global? Is BiciMAD in the MVP? | Story scope | SRS | Resolved → D-014, D-019 |
| Q-007 | Multi-network strategy: what is prepared in the MVP (architecture) and what is deferred (detection by location, several networks at once)? Does the operator button depend on the network? | Architecture, extensibility NFR, header UX | SRS (NFR) | Resolved (MVP) → D-018, D-019. Detection by location: future release |
| Q-008 | Distance: straight line or real walking route (OSM or Google)? | Accuracy, external dependencies, cost | SRS (distance FR) | Resolved → D-021 |
| Q-009 | Do BiciNRivas and BiBo (Boadilla) publish GBFS feeds or another open API? | Feasibility of the multi-network vision | Future releases | Partly resolved → TF-005 (Rivas yes; BiBo URL pending) |
| Q-010 | Where is the visual style chosen: in the app (for all widgets) or per widget when adding it? | App scope and configuration flow | SRS and stories | Resolved → D-027 |
| Q-011 | The designs only cover 4 states (High, Low, Empty, Unavailable). Missing, in the 3 styles: no permission, approximate location, no connection, stale data, no stations nearby, loading, fewer than N stations, and the controls (refresh, operator icon). | Design work ×3 | UI implementation | In design (partly delivered 2026-11-26: controls and E1 in 3 styles; E2–E11, P1, P2 pending) → [design-brief-figma.md](design-brief-figma.md#delivery-status) |
| Q-012 | Success measurement and analytics: Play Console only, Crashlytics or usage analytics. | Privacy, data-safety form, NFRs | PRD (metrics) | Resolved → D-026 |
| Q-013 | If a shown station goes out of service or disappears from the feed during an automatic refresh, what is shown? | Widget content | — | Resolved → D-031 |
| Q-014 | The feed names stations like `"2 - Metro Callao"`; the designs show "Plaza Elíptica". Strip the `"N - "` prefix? | Display | — | Resolved → D-032 |
| Q-015 | How often is `station_information` (~560 KB) downloaded again? | Data usage | — | Resolved → D-033 |
| Q-016 | Performance target for manual refresh. | NFR | — | Resolved → D-034 |
| Q-017 | Format of the data age. | Display | — | Resolved → D-035 |
| Q-018 | What if no app can open navigation? | Interaction | — | Resolved → D-036 |
| Q-019 | Maximum wait for a feed request before it is considered failed. | Errors | — | Resolved → D-037 |
| Q-020 | Numeric targets for PRD metrics M-1 to M-3. | PRD | — | Resolved → D-038 |
| Q-021 | The 2026-11-26 designs add a summary footer ("3 stations · within 1 km", "Data unavailable") in the expanded widget and a status label ("Available" / "Few bikes" / "No bikes") in the compact one. Are they requirements? Exact copy and ES translation? Also the E8 error message has no defined copy: provisional "Couldn't load stations" / "No se pudieron cargar las estaciones" (`errorNoData` in `lib/l10n/`). | Widget content, i18n strings | UI implementation | Open |
| Q-022 | Which tool covers UI and end-to-end tests on Android (home-screen widget, permission dialogs, app screens)? Selenium/Playwright were suggested but target web browsers. | Testing strategy, CI | Testing skill, NFR | Resolved → D-041 |
| Q-023 | Domain edge cases not covered by the SRS, implemented provisionally in `lib/domain/` [P]: (a) state precedence: permission → loading → no snapshot → no stations → stations; (b) no snapshot, no refresh running and no recorded failure (e.g. process died during the first load) shows S8 with Refresh; (c) a failed refresh after "No stations nearby" keeps S7 and adds the notice; (d) distances above 1 km have no display format (the radius is configurable). | Widget states, distance format | UI implementation | Open |
| Q-024 | Android application id (permanent once on Google Play), e.g. `io.github.cristian1a.biciradar`. | Play publication, `android/` project | Creating `android/` | Resolved → D-042 |
| Q-025 | Data layer details not covered by the SRS, implemented provisionally in `lib/data/` [P]: (a) the Android package of the BiciMAD app is unknown: the GBFS feed has no `rental_apps`, so `operatorAppPackage` is null until confirmed on Google Play; (b) malformed station entries are skipped and the rest of the feed is used, while a malformed document fails as "Service unavailable"; (c) a manual refresh always re-reads the discovery document (~4 KB) to pick up moved feeds, and automatic refreshes reuse the stored URLs; (d) feeds are read in English (`en`); station names are the same in every language. | Operator icon (FR-INT-04), error handling, data usage | Operator icon | Open |
