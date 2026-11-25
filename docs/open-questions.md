# Open questions — BiciRadar

Statuses: **Open** · **In design** · **Resolved → D-xxx** · **Dropped**.

| ID | Question | Impact | Blocks | Status |
|---|---|---|---|---|
| Q-001 | If fewer than N stations are within 1 km (e.g. 2 in the expanded widget), show only those 2 or fill with farther stations? | Widget content in outlying areas | SRS (selection FRs) | Resolved → D-012 |
| Q-002 | Licence and terms of use of the GBFS feed: what attribution do they require? | Credits screen and Play publication | Publication | Open: secondary sources say the source and the update date must be cited; official text still missing (TF-003) |
| Q-003 | Exact mechanism to request location from a widget tap with Flutter, `home_widget` and Geolocator | Feasibility of manual refresh | Technical design | Open (TF-004): validate with a prototype |
| Q-004 | Age threshold for stale data | "Outdated data" state | SRS | Resolved → D-013 |
| Q-005 | The designs have no Refresh, Maps or operator controls. Where and how do they go, especially in 2×2? | Visual design | UI implementation | In design → [design-brief-figma.md](design-brief-figma.md) |
| Q-006 | Are the Maps and BiciMAD actions per station or global? Is BiciMAD in the MVP? | Story scope | SRS | Resolved → D-014, D-019 |
| Q-007 | Multi-network strategy: what is prepared in the MVP (architecture) and what is deferred (detection by location, several networks at once)? Does the operator button depend on the network? | Architecture, extensibility NFR, header UX | SRS (NFR) | Resolved (MVP) → D-018, D-019. Detection by location: future release |
| Q-008 | Distance: straight line or real walking route (OSM or Google)? | Accuracy, external dependencies, cost | SRS (distance FR) | Resolved → D-021 |
| Q-009 | Do BiciNRivas and BiBo (Boadilla) publish GBFS feeds or another open API? | Feasibility of the multi-network vision | Future releases | Partly resolved → TF-005 (Rivas yes; BiBo URL pending) |
| Q-010 | Where is the visual style chosen: in the app (for all widgets) or per widget when adding it? | App scope and configuration flow | SRS and stories | Resolved → D-027 |
| Q-011 | The designs only cover 4 states (High, Low, Empty, Unavailable). Missing, in the 3 styles: no permission, approximate location, no connection, stale data, no stations nearby, loading, fewer than N stations, and the controls (refresh, operator icon). | Design work ×3 | UI implementation | In design → [design-brief-figma.md](design-brief-figma.md) |
| Q-012 | Success measurement and analytics: Play Console only, Crashlytics or usage analytics. | Privacy, data-safety form, NFRs | PRD (metrics) | Resolved → D-026 |
| Q-013 | If a shown station goes out of service or disappears from the feed during an automatic refresh, what is shown? | Widget content | — | Resolved → D-031 |
| Q-014 | The feed names stations like `"2 - Metro Callao"`; the designs show "Plaza Elíptica". Strip the `"N - "` prefix? | Display | — | Resolved → D-032 |
| Q-015 | How often is `station_information` (~560 KB) downloaded again? | Data usage | — | Resolved → D-033 |
| Q-016 | Performance target for manual refresh. | NFR | — | Resolved → D-034 |
| Q-017 | Format of the data age. | Display | — | Resolved → D-035 |
| Q-018 | What if no app can open navigation? | Interaction | — | Resolved → D-036 |
| Q-019 | Maximum wait for a feed request before it is considered failed. | Errors | — | Resolved → D-037 |
| Q-020 | Numeric targets for PRD metrics M-1 to M-3. | PRD | — | Resolved → D-038 |
