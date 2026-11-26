# Design brief (Figma) — missing states and screens

> Resolves Q-005 and Q-011. Based on the SRS (§6, widget state model) and the decisions `D-xxx` cited.

## Delivery status

Updated 2026-11-26 from the exports in `assets/` (`<Style>/Compact/<State>.png`, `<Style>/Expanded/<State>/<N> station(s).png`).

| Item | Status |
|---|---|
| Remove "LIVE" / "NEARBY" / "OFFLINE" | Done (3 styles) |
| Refresh and operator icons in the header | Done (3 styles) |
| Tappable affordance on rows (chevron) | Done (3 styles) |
| Traffic light per station, number always visible | Done (3 styles); contrast of the dots on Turquoise still to be measured |
| Relative age ("Now", "7 min ago", "2 h ago") | Done |
| Long names | Wrap to 2 lines in Urban and Quiet; Turquoise untested with Spanish copy |
| E1 expanded with 1 and 2 stations | Done (3 styles, every state) |
| E2 one row "Unavailable" | **Pending**. The current "Unavailable" export dims every row ("Data unavailable"), which is the state E8 replaces |
| E3–E11 | **Pending** |
| P1, P2 | **Pending** |
| Spanish versions (E5, E9, E10 at least) | **Pending** |
| Components and colour tokens | Not verifiable from PNG exports |

New elements not in the brief: summary footer in the expanded widget and status label in the compact one (see Q-021).

### Follow-up prompt (only what is missing)

```text
Continue the BiciRadar widget design system. The 3 styles (Turquoise Motion, Urban Signal, Quiet Mobility) already have header controls, row chevrons, traffic light, relative age and the expanded layouts with 1, 2 and 3 stations. Keep all of that as is.

Add, in all 3 styles and both sizes (compact 2x2, expanded 4x2):
E2 one row "Unavailable" (no figures), other rows normal
E3 loading: data stays, refresh icon shows activity
E4 stale data >15 min: dimmed, age emphasized
E5-E7 last data + one shared notice component: "No connection" / "Service unavailable" / "Couldn't get your location"
E8 error, no data ever: message + big Refresh (replaces the all-dashes "Unavailable")
E9 "No stations nearby" (not a failure)
E10 "Tap to turn on location" (whole widget = button)
E11 "Turn on precise location" (same)

Spanish versions of at least E5, E9, E10 (Sin conexión, Sin estaciones cercanas, Toca para activar la ubicación). Test Turquoise long names in Spanish.

App screens (neutral, Turquoise-based): P1 widget setup (style picker with live preview, precise location request, confirm); P2 home (welcome, how to add the widget, permission status, data credits, privacy link).

Native Android widget constraints: flat layers, no blur, system fonts, simple vector icons. Frames named Style/Size/State. Turquoise first.
```

## Short prompt (≤ 2,000 characters)

For tools with a character limit. The full brief below has the details.

```text
Complete the BiciRadar Android widget design system (BiciMAD bike availability). Keep the 3 existing styles (Turquoise Motion default, Urban Signal, Quiet Mobility); every state must exist in all 3, in both fixed sizes: compact 2x2 (1 station) and expanded 4x2 (up to 3, sorted by distance).

Fix existing frames:
- Remove "LIVE", "NEARBY" and "OFFLINE" labels.
- Add a Refresh icon and a BiciMAD app icon in the header.
- Station rows are tappable (open Maps): subtle affordance, no extra buttons.
- Traffic light per station: red 0 bikes, orange 1-3, green 4+. Bike count always visible, WCAG AA.
- Age as "Now / 7 min ago / 2 h ago".
- Long names ("Avenida de los Poblados"): truncate or 2 lines.

New states:
E1 expanded with only 1 and 2 stations (gaps look intentional)
E2 one row "Unavailable"
E3 loading (data stays, refresh icon active)
E4 stale data >15 min (dimmed)
E5-E7 last data + shared notice: "No connection" / "Service unavailable" / "Couldn't get your location"
E8 error, no data ever: message + big Refresh
E9 "No stations nearby" (not a failure)
E10 "Tap to turn on location" (whole widget = button)
E11 "Turn on precise location" (same)

App screens (neutral, Turquoise-based):
P1 widget setup: style picker with live preview + precise location request + confirm
P2 home: welcome, how to add the widget, permission status, data credits, privacy link

Spanish copy is longer, test with it: bicis, anclajes libres, Sin conexión, Sin estaciones cercanas, Toca para activar la ubicación.

Constraints: native Android widgets: flat layers, no blur, system fonts, simple vector icons.
Deliver: frames named Style/Size/State, components with variants, colour tokens per style. Turquoise first, then the others. No dark mode.
```

---

## Full prompt

You are the designer of **BiciRadar**, an Android widget that shows BiciMAD bike availability at the nearest stations. Three visual styles already exist in Figma — **Turquoise Motion** (default), **Urban Signal** and **Quiet Mobility** — with 4 states each (High, Low, Empty, Unavailable) in two sizes. Users will be able to choose each widget's style, so **all three styles must cover every state**. Keep each style's identity; your job is to complete the system, not to redesign it.

### Formats (fixed, not resizable)
- **Compact 2×2** (reference 200×200): **1 station** with name, bikes (primary figure, the largest), free docks and distance.
- **Expanded 4×2** (reference 424×200): **up to 3 stations** sorted by distance.
- Use the system corner radius (Android 12+) and inner padding that works on launchers with different grids.

### Changes to existing elements (all 3 styles)
1. **Remove** "LIVE", "LIVE · NEARBY" and "OFFLINE" as fixed labels. The widget is not real time.
2. **Add the Refresh button** (icon) in every state.
3. **Add the operator app icon** (BiciMAD) in the header. Keep it generic: it may be another network in the future.
4. **Each station row/column is tappable** (opens the walking route in Maps). Give it a subtle tappable affordance, without adding buttons.
5. **Per-station traffic light:** red = 0 bikes, orange = 1–3, green = 4 or more. The **number is always visible**: colour must never be the only indicator. WCAG AA contrast in all three styles.
6. **Data age** in relative format: "Now", "7 min ago", "2 h ago".
7. **Long names:** "Avenida de los Poblados", "Glorieta de Embajadores". Decide whether they truncate with "…" or wrap to 2 lines.

### Missing states (design in 3 styles × 2 sizes)
| # | State | What is shown |
|---|---|---|
| E1 | **Expanded with 1 and with 2 stations** | Fewer than 3 stations within 1 km. Do not fill the gaps; they must look intentional, not broken. |
| E2 | **Station "Unavailable"** | One row goes out of service: it shows "Unavailable" instead of figures. The other rows stay normal. |
| E3 | **Loading** | Refresh in progress. Previous data stays visible and the refresh icon shows activity. |
| E4 | **Stale data** | Not updated for more than 15 min: data visible but clearly "aged" (dimmed or another signal), with the age emphasized. |
| E5 | **No connection** | Last data visible with its time, plus the notice "No connection". |
| E6 | **Service unavailable** | Like E5, with the notice "Service unavailable". |
| E7 | **Couldn't get location** | Like E5, with the notice "Couldn't get your location". |
| E8 | **Error without data** | There was never any data: error message and a prominent Refresh button. (Replaces the current "Unavailable" with dashes.) |
| E9 | **No stations nearby** | No station within 1 km: clear message that does not look like a failure. |
| E10 | **No location permission** | "Tap to turn on location". The whole widget is a single button. |
| E11 | **Approximate location** | "Turn on precise location". The whole widget is a single button. |

Notices E5–E7 must share one component (e.g. a band or a notice footer) and must not cover the primary figure.

### App screens (one neutral style, consistent with Turquoise Motion)
- **P1 Widget configuration** (opens when the widget is added): picker for the 3 styles **with a preview** in the chosen size (Turquoise Motion preselected), a **precise location** request with one sentence explaining what it is used for, and a confirm button. Variant: permission already granted.
- **P2 App main screen** (the only one): welcome, how to add the widget (2–3 illustrated steps), permission status with an action ("Grant" / "Open settings"), data credits ("Data: Madrid City Council — BiciMAD, open data") and a privacy policy link.

### Copy (Spanish and English; design with the longest)
| Key | ES | EN |
|---|---|---|
| bikes | bicis / bici | bikes / bike |
| docks | anclajes libres | free docks |
| refresh | Refrescar | Refresh |
| no_connection | Sin conexión | No connection |
| service_down | Servicio no disponible | Service unavailable |
| no_location | No se pudo obtener la ubicación | Couldn't get your location |
| none_nearby | Sin estaciones cercanas | No stations nearby |
| no_permission | Toca para activar la ubicación | Tap to turn on location |
| approx | Activa la ubicación precisa | Turn on precise location |
| unavailable | No disponible | Unavailable |
| stale | Datos antiguos | Outdated data |
| age | Ahora · hace 7 min · hace 2 h | Now · 7 min ago · 2 h ago |

### Technical constraints
Native Android widgets (RemoteViews) have limits: **flat layers, no blur or complex shadows, system typography** (custom font support is limited) and simple vector icons. An element that is not feasible will be rasterized as an image, losing its touch targets: avoid that for anything tappable.

### Delivery
- One page per style. Frames named `<Style>/<2x2|4x2>/<State>` (e.g. `Urban/4x2/E5-NoConnection`), with the Spanish version of at least E5, E9 and E10.
- Components with variants (row state, traffic light, notice, header) and colour tokens per style, including the 3 traffic-light colours and the notice colour.
- **Order of work:** Turquoise Motion complete, review, then Urban Signal and Quiet Mobility reusing the same structure.
- **Out of scope:** dark mode, maps, favourites.
