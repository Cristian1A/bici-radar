# SRS — BiciRadar (MVP)

> Version 0.4 · 2026-11-30 · Status: draft for review. All analyst proposals from v0.1 are confirmed (D-031 to D-039). v0.4 applies D-044 to D-049 (feed URLs, data time, silent stations, standard GBFS fields, overflow, data licence).
> **Legend:** each requirement states its origin: a confirmed decision `D-xxx`, a technical finding `TF-xxx` or another requirement.
> Priority (MoSCoW within the MVP): **M** (Must), **S** (Should).

## 1. Definitions

| Term | Definition |
|---|---|
| **Network** | A public bike system defined by configuration (name, GBFS discovery URL, area and operator app). Only BiciMAD in the MVP. |
| **In-service station** | A station with `is_installed = true` and `is_renting = true` in `station_status` and, when the feed provides `status`, `status = "IN_SERVICE"` (D-010, D-047). |
| **Silent station** | A station that is not virtual and whose `last_reported` is more than 60 min before the refresh time; `last_reported: 0` or absent is unknown, not silent (D-046). |
| **Data time** | The older of the snapshot's download time and the `station_status` `last_updated`; a `last_updated` later than the download time is ignored (D-045). |
| **N** | Maximum number of stations in a widget: 1 compact, 3 expanded. |
| **Radius** | Maximum distance for a station to count as nearby: 1,000 m (D-009), defined as a configurable value. |
| **Shown set** | The stations selected in the last manual refresh with a valid location. |
| **Snapshot** | The last good data (stations, availability and fetch time) stored on the device. |
| **Manual refresh** | Update requested by the user: gets the location and data, and selects the shown set again. |
| **Automatic refresh** | Periodic system update: only updates the shown set's availability, without location. |
| **Stale data** | A snapshot whose data time is more than 15 min old (D-013, D-045). |

## 2. Functional requirements

### 2.1 Location (LOC)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-LOC-01 | The system obtains the device location only during a manual refresh or the first load after configuring a widget. | D-002 | M |
| FR-LOC-02 | The system neither requests nor uses the background location permission (`ACCESS_BACKGROUND_LOCATION`). | D-002 | M |
| FR-LOC-03 | The system requires the precise location permission. If only approximate location is granted, it is treated as no permission. | D-022 | M |
| FR-LOC-04 | When requesting location, the system waits at most 10 s. | D-029 | M |
| FR-LOC-05 | If there is no location after 10 s, the system uses the system's last known location if it is 5 min old or less. | D-029 | M |
| FR-LOC-06 | If no valid location is available under FR-LOC-04 and FR-LOC-05, the system keeps the shown set and shows the notice "Couldn't get your location". | D-029 | M |

### 2.2 Data (DAT)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-DAT-01 | The system gets the network's data from the GBFS discovery URL in its configuration. | D-008, D-018, D-044 | M |
| FR-DAT-02 | The system joins `station_information` and `station_status` by `station_id`. | TF-001 | M |
| FR-DAT-03 | The system downloads `station_information` again only if the local copy is older than 24 h or `station_status` contains a `station_id` missing from the local copy. | D-033 | S |
| FR-DAT-04 | After each successful refresh (manual or automatic), the system stores the snapshot with its fetch time. | D-013, D-028 | M |
| FR-DAT-05 | Automatic refresh downloads only `station_status`, plus the discovery document when FR-DAT-07 requires it. | D-007, D-033, D-044 | S |
| FR-DAT-06 | The system stores the feed URLs read from discovery, with the time they were read, and reuses them in manual and automatic refreshes. | D-044 | M |
| FR-DAT-07 | The system reads the discovery document again only when no feed URLs are stored; when a feed answers HTTP 404 or an invalid document (at most once per refresh, then that feed is retried with the new URLs); or, in a manual refresh, when the stored URLs are more than 24 h old. HTTP errors other than 404, timeouts and connection failures never trigger it. | D-044 | M |
| FR-DAT-08 | If reading the discovery document fails while feed URLs are stored, the system keeps and uses them. | D-044 | M |
| FR-DAT-09 | The system stores the `station_status` `last_updated` with the snapshot, and computes the data time from it (§1). | D-045 | M |
| FR-DAT-10 | Available bikes are `num_bikes_available`; overflow bikes (`num_bikes_overflow`) are not counted. | D-048 | M |

### 2.3 Station selection (SEL)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-SEL-01 | The system discards stations that are not in service (§1). | D-010, D-047 | M |
| FR-SEL-02 | The system computes the straight-line geodesic distance between the user's location and each station. | D-021 | M |
| FR-SEL-03 | The system discards stations farther than the radius. | D-009 | M |
| FR-SEL-04 | The system sorts stations by ascending distance. | D-009 | M |
| FR-SEL-05 | The system selects at most N stations according to the widget size. | D-003, D-009 | M |
| FR-SEL-06 | If fewer than N in-service stations are within the radius, the system shows only those, without filling with farther stations. | D-012 | M |
| FR-SEL-07 | Stations with 0 available bikes are selected like any other. | D-010 | M |
| FR-SEL-08 | If no in-service station is within the radius, the widget shows the "No stations nearby" state. | D-009 | M |
| FR-SEL-09 | The shown set only changes on a manual refresh with a valid location. | D-002, D-007 | M |
| FR-SEL-10 | The system discards silent stations (§1) on a manual refresh. | D-046 | M |

### 2.4 Display (DSP)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-DSP-01 | For each station, the widget shows the name, available bikes, free docks and distance. | Handoff §4, D-005 | M |
| FR-DSP-02 | Available bikes are the figure with the highest visual hierarchy for each station. | D-005 | M |
| FR-DSP-03 | The station name is shown without the feed's numeric prefix `"<n> - "`. | D-032 | S |
| FR-DSP-04 | Distance is shown in metres rounded to 10 m ("240 m"). A distance of 1,000 m is shown as "1 km". | D-021 | M |
| FR-DSP-05 | Each station has a colour indicator: red with 0 bikes, orange with 1–3, green with 4 or more. | D-004, D-006 | M |
| FR-DSP-06 | The widget shows the age of the data time (§1): "Now" if < 1 min, "N min ago" if < 60 min, "N h ago" otherwise (localized). | Handoff §4, D-035, D-045 | M |
| FR-DSP-07 | If the data is stale (§1), the widget shows a visual signal distinct from the normal state. | D-013, D-045 | M |
| FR-DSP-08 | The widget shows no "LIVE" label or any real-time indication. | D-004 | M |
| FR-DSP-09 | The widget has a visible "Refresh" control. | D-014 | M |
| FR-DSP-10 | During a manual refresh, the widget shows an in-progress indicator. | D-039 | S |
| FR-DSP-11 | The widget header has an icon giving access to the network operator's app. | D-019 | S |
| FR-DSP-12 | The widget is rendered in the visual style chosen for that instance (Turquoise Motion, Urban Signal or Quiet Mobility). | D-024, D-027 | M |
| FR-DSP-13 | Text is shown in Spanish if the system language is Spanish, and in English otherwise. | D-015 | M |
| FR-DSP-14 | If a station in the shown set is out of service, silent (§1) or missing from the feed during an automatic refresh, its row shows the "Unavailable" state. | D-031, D-046 | S |

### 2.5 Interaction (INT)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-INT-01 | Tapping "Refresh" starts a manual refresh. | D-014 | M |
| FR-INT-02 | Tapping a station row opens walking navigation to its coordinates in the device's maps app. | D-014 | M |
| FR-INT-03 | If no app can open navigation, the route opens in the web browser. | D-036 | S |
| FR-INT-04 | Tapping the operator icon opens its app if installed; otherwise its Google Play page. | D-019 | S |
| FR-INT-05 | Tapping the widget in the "No permission" or "Approximate location" state opens the app's permission flow. | D-020, D-022 | M |

### 2.6 Automatic refresh (REF)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-REF-01 | While at least one widget exists, the system schedules an automatic refresh with a nominal 15 min interval. | D-007 | M |
| FR-REF-02 | Automatic refresh updates the shown set's availability without obtaining location. | D-007 | M |
| FR-REF-03 | When no widget remains, the system cancels the automatic refresh. | D-039 | M |
| FR-REF-04 | After a device reboot, the automatic refresh is scheduled again if widgets exist. | D-039 | M |

### 2.7 Errors (ERR)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-ERR-01 | If a refresh fails for lack of connectivity, the widget keeps the snapshot and shows the notice "No connection". | D-028 | M |
| FR-ERR-02 | If the feed returns an HTTP error, takes longer than 15 s or returns unparseable data, the widget keeps the snapshot and shows the notice "Service unavailable". | D-028, D-037 | M |
| FR-ERR-03 | If a refresh fails and no snapshot exists, the widget shows an error state with the "Refresh" control. | D-028 | M |
| FR-ERR-04 | A failed refresh does not change the time of the snapshot shown. | D-013, D-028 | M |

### 2.8 Widget configuration (CFG)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-CFG-01 | The system offers two widgets: compact 2×2 and expanded 4×2. | D-003, D-023 | M |
| FR-CFG-02 | Neither widget can be resized. | D-023 | M |
| FR-CFG-03 | Adding a widget opens a configuration screen. | D-027 | M |
| FR-CFG-04 | The configuration screen lets the user choose one of the 3 styles, with preview, with Turquoise Motion preselected. | D-024, D-027 | M |
| FR-CFG-05 | The chosen style applies only to that widget instance. | D-027 | M |
| FR-CFG-06 | On Android 12 or later, the configuration can be reopened from the widget's options in the launcher. | D-027 | S |

### 2.9 Permissions (PER)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-PER-01 | If precise location is not granted, the configuration screen requests it. | D-027 | M |
| FR-PER-02 | If the permission is permanently denied, the app offers to open the app's system settings. | D-020 | M |
| FR-PER-03 | Without location permission, the widget shows the "Tap to turn on location" state. | D-020 | M |
| FR-PER-04 | With only approximate location, the widget shows the "Turn on precise location" state. | D-022 | M |

### 2.10 App (APP)

| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-APP-01 | The app has a single screen with: welcome, instructions to add the widget, location permission status with an action to grant it, data-source credits and a privacy policy link. | D-011, D-027, NFR-LEG-01 | M |
| FR-APP-02 | When the app opens with precise location granted and widgets placed, the system performs a manual refresh. | D-002 | S |

## 3. Non-functional requirements

| ID | Category | Requirement | Origin | Prio |
|---|---|---|---|---|
| NFR-PERF-01 | Performance | At p90, on 4G and excluding the GPS wait, a manual refresh completes in ≤ 5 s. | D-034 | S |
| NFR-DATA-01 | Mobile data | An automatic refresh transfers only `station_status`. | D-033 | S |
| NFR-BAT-01 | Battery | The system does not use location outside a manual refresh or the first load (see FR-LOC-01). | D-002 | M |
| NFR-BAT-02 | Battery | No periodic work is scheduled while no widget is placed. | D-039 | M |
| NFR-PRIV-01 | Privacy | The user's location is never sent to any server. | D-002, D-008 | M |
| NFR-PRIV-02 | Privacy | Crash reports contain no location coordinates. | D-026 | M |
| NFR-PRIV-03 | Privacy | The app only collects crash diagnostics, not linked to the user's identity. | D-026 | M |
| NFR-SEC-01 | Security | The APK contains no third-party credentials or API keys (except Firebase's public configuration). | D-008, D-021 | M |
| NFR-SEC-02 | Security | All network communication uses HTTPS. | D-039 | M |
| NFR-COMP-01 | Compatibility | The app works on Android 8.0 (API 26) or later. | D-016 | M |
| NFR-I18N-01 | Language | All visible text is available in Spanish and English. | D-015 | M |
| NFR-EXT-01 | Extensibility | Adding another GBFS network only requires adding its configuration, without changing selection or display logic. | D-018 | M |
| NFR-EXT-02 | Extensibility | Distance computation sits behind a replaceable interface. | D-021 | S |
| NFR-REL-01 | Reliability | After process death or a device reboot, the widget shows the last snapshot and never renders blank. | D-039 | M |
| NFR-REL-02 | Reliability | The automatic refresh survives a device reboot. | D-039 | M |
| NFR-ACC-01 | Accessibility | The traffic light is never the only indicator: the bike count is always visible. | D-039 | M |
| NFR-ACC-02 | Accessibility | Controls and station rows have screen-reader descriptions. | D-039 | S |
| NFR-LEG-01 | Legal | The app attributes the data as CC BY-NC 2.0 requires: "Data: EMT Madrid (BiciMAD) · CC BY-NC 2.0 · modified" (localized), linked to the licence. | D-049 | M |
| NFR-LEG-03 | Legal | The app has no ads, paid version or in-app purchases while it uses CC BY-NC data. | D-049, D-001 | M |
| NFR-LEG-02 | Legal | The Play data-safety form and the privacy policy reflect NFR-PRIV-01 to 03. | D-001 | M |

## 4. External interfaces

| ID | Interface | Use | Reference |
|---|---|---|---|
| IF-01 | BiciMAD GBFS discovery, as published by EMT Madrid: `https://madrid.publicbikesystem.net/customer/gbfs/v2/gbfs.json` | Locate the feeds | TF-001, TF-003, D-044 |
| IF-02 | GBFS 2.3 `station_information` | Static station data | TF-001 |
| IF-03 | GBFS 2.3 `station_status` | Availability | TF-001 |
| IF-04 | Android location services | Precise foreground location | D-002, D-022 |
| IF-05 | Maps app navigation intent | Walking route | D-014 |
| IF-06 | Operator app / Google Play | Open BiciMAD | D-019 |
| IF-07 | Firebase Crashlytics | Crash reports | D-026 |
| IF-08 | Android launcher widget host | Display and update the widget | D-023 |

## 5. Data requirements

| Entity | Attributes | Persistence |
|---|---|---|
| **Network** | id, name, GBFS discovery URL, area, operator app package | App configuration |
| **Station (static)** | station_id, name, lat, lon, capacity | Local cache (FR-DAT-03) |
| **Availability** | station_id, bikes available, free docks, in service | Inside the snapshot |
| **Snapshot** | fetch time, feed `last_updated`, shown set (station_id, distance, virtual, silent), availability (with `last_reported`) | Local, per widget or shared |
| **Feed URLs** | `station_information` and `station_status` URLs, time read from discovery | Local, per network |
| **Widget configuration** | widget id, size, style | Local |

The user's location is not stored beyond what is needed to compute distances for the refresh in progress.

## 6. Widget state model

| State | Condition | Shown |
|---|---|---|
| S1 No permission | No location permission | "Tap to turn on location" (FR-PER-03) |
| S2 Approximate location | Only approximate location | "Turn on precise location" (FR-PER-04) |
| S3 Loading | Manual refresh in progress | In-progress indicator (FR-DSP-10) |
| S4 Normal | Data time 15 min old or less | Stations and data age |
| S5 Stale | Data time more than 15 min old | S4 with stale signal (FR-DSP-07) |
| S6 With notice | Last refresh failed, snapshot exists | S4 or S5 with "No connection", "Service unavailable" or "Couldn't get your location" |
| S7 No stations nearby | No in-service station within the radius | "No stations nearby" (FR-SEL-08) |
| S8 Error without data | Refresh failed, no snapshot | Error and "Refresh" (FR-ERR-03) |

## 7. Operational constraints

- Automatic refresh relies on WorkManager: 15 min minimum interval, which Doze and battery saver can delay (TF-004).
- No guarantee of real-time updates (D-004).
- Some manufacturers may kill background work (PRD risk R-2).
