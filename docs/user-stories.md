# User stories — BiciRadar (MVP)

> Version 0.2 · 2026-11-25 · MoSCoW priority within the MVP · Business value: High / Medium / Low
> Each acceptance criterion `AC-xx.y` has a test case `TC-xx.y` (see [traceability.md](traceability.md)).
> The traceability tool parses the `### US-xx`, `**Epic:**`, `**AC-…**` and `**Requirements:**` lines: keep their format.

## Epics

| ID | Epic |
|---|---|
| EP-01 | Installation and configuration |
| EP-02 | See nearby stations |
| EP-03 | Data refresh |
| EP-04 | Actions from the widget |
| EP-05 | Errors and edge cases |
| EP-06 | Quality, privacy and publication |

---

## EP-01 · Installation and configuration

### US-01 · Understand the app after installing it
- **Epic:** EP-01 · **Priority:** Must · **Value:** Medium
- **As a** user who just installed BiciRadar, **I want** the app to explain what it does and how to add the widget, **so that** I can start using it without getting lost.
- **Acceptance criteria:**
  - **AC-01.1** — Given I open the app for the first time, when it loads, then I see a welcome, instructions to add the widget, the location permission status, the data-source credits and a link to the privacy policy.
  - **AC-01.2** — Given I have not granted precise location, when I open the app, then the permission status says it is missing and offers an action to grant it.
  - **AC-01.3** — Given the app screen, when I read the credits, then they say "Data: EMT Madrid (BiciMAD) · CC BY-NC 2.0 · modified" (in my language) and link to the licence.
- **Dependencies:** —
- **Requirements:** FR-APP-01, NFR-LEG-01, NFR-LEG-03

### US-02 · Choose size and style when adding the widget
- **Epic:** EP-01 · **Priority:** Must · **Value:** High
- **As a** user, **I want** to choose between a compact or expanded widget and one of the three visual styles, **so that** it fits my home screen.
- **Acceptance criteria:**
  - **AC-02.1** — Given the launcher's widget picker, when I look for BiciRadar, then I find two widgets: 2×2 and 4×2.
  - **AC-02.2** — Given I place a widget, when the configuration opens, then I can choose Turquoise Motion, Urban Signal or Quiet Mobility with a preview, and Turquoise Motion is preselected.
  - **AC-02.3** — Given two widgets with different styles, when they update, then each keeps its own style.
  - **AC-02.4** — Given a placed widget, when I try to resize it, then the launcher does not allow it.
- **Dependencies:** Q-011 (complete designs in the 3 styles)
- **Requirements:** FR-CFG-01, FR-CFG-02, FR-CFG-03, FR-CFG-04, FR-CFG-05, FR-DSP-12

### US-03 · Grant location while configuring the widget
- **Epic:** EP-01 · **Priority:** Must · **Value:** High
- **As a** user, **I want** to be asked for location when I add the widget, **so that** I understand why it is needed and see data right away.
- **Acceptance criteria:**
  - **AC-03.1** — Given I have not granted location, when I confirm the configuration, then I am asked for the precise location permission.
  - **AC-03.2** — Given I grant precise location, when the configuration finishes, then the widget performs its first load with my location.
  - **AC-03.3** — Given the app requests permissions, when I review the declared permissions, then background location is not among them.
- **Dependencies:** US-02, Q-003
- **Requirements:** FR-PER-01, FR-LOC-01, FR-LOC-02, FR-LOC-03

### US-04 · Recover from missing permission
- **Epic:** EP-01 · **Priority:** Must · **Value:** High
- **As a** user who denied or limited location, **I want** the widget to tell me what is missing and take me to fix it, **so that** I am not left with a useless widget.
- **Acceptance criteria:**
  - **AC-04.1** — Given there is no location permission, when I look at the widget, then it shows "Tap to turn on location".
  - **AC-04.2** — Given I granted only approximate location, when I look at the widget, then it shows "Turn on precise location" and no stations.
  - **AC-04.3** — Given the widget in a permission state, when I tap it, then the app opens in the permission flow.
  - **AC-04.4** — Given the permission is permanently denied, when I tap the grant action, then the app's system settings open.
- **Dependencies:** US-01
- **Requirements:** FR-PER-02, FR-PER-03, FR-PER-04, FR-INT-05, FR-LOC-03

### US-05 · Change the style of a placed widget
- **Epic:** EP-01 · **Priority:** Should · **Value:** Low
- **As a** user on Android 12 or later, **I want** to change a widget's style without removing it, **so that** I can try another style easily.
- **Acceptance criteria:**
  - **AC-05.1** — Given a widget on Android 12+, when I open its options in the launcher and choose another style, then the widget redraws in that style and keeps its data.
- **Dependencies:** US-02
- **Requirements:** FR-CFG-06

---

## EP-02 · See nearby stations

### US-06 · See the nearest station in the compact widget
- **Epic:** EP-02 · **Priority:** Must · **Value:** High
- **As a** user who wants to pick up a bike, **I want** the compact widget to show the nearest in-service station with its bikes, docks and distance, **so that** I can decide at a glance whether to go.
- **Acceptance criteria:**
  - **AC-06.1** — Given several in-service stations within 1 km, when the 2×2 widget loads, then it shows only the nearest in a straight line.
  - **AC-06.2** — Given the station shown, when I look at it, then I see the name without the numeric prefix, available bikes as the primary figure, free docks and the distance rounded to 10 m.
  - **AC-06.3** — Given the nearest station is out of service, when the widget loads, then it shows the next in-service station within 1 km.
  - **AC-06.4** — Given the nearest in-service station has 0 bikes, when the widget loads, then it is shown anyway (in red).
  - **AC-06.5** — Given the nearest in-service station has not reported for more than 60 min and is not virtual, when the widget loads, then the next selectable station within 1 km is shown instead.
  - **AC-06.6** — Given a station with 0 docked bikes and overflow bikes, when it is shown, then it shows 0 bikes.
- **Dependencies:** US-03
- **Requirements:** FR-DAT-01, FR-DAT-02, FR-DAT-10, FR-SEL-01, FR-SEL-02, FR-SEL-03, FR-SEL-04, FR-SEL-05, FR-SEL-07, FR-SEL-10, FR-DSP-01, FR-DSP-02, FR-DSP-03, FR-DSP-04

### US-07 · See the three nearest stations in the expanded widget
- **Epic:** EP-02 · **Priority:** Must · **Value:** High
- **As a** user, **I want** to see up to three nearby stations sorted by distance, **so that** I have alternatives if the first one is empty.
- **Acceptance criteria:**
  - **AC-07.1** — Given 5 in-service stations within 1 km, when the 4×2 widget loads, then it shows the 3 nearest sorted by ascending distance.
  - **AC-07.2** — Given only 2 in-service stations within 1 km, when the 4×2 widget loads, then it shows only those 2 and none farther away.
- **Dependencies:** US-06
- **Requirements:** FR-SEL-05, FR-SEL-06, FR-DSP-01

### US-08 · Read availability by colour
- **Epic:** EP-02 · **Priority:** Must · **Value:** High
- **As a** user in a hurry, **I want** a colour code per station, **so that** I know without reading numbers whether it is worth going.
- **Acceptance criteria:**
  - **AC-08.1** — Given a station with 0 bikes, when it is shown, then its indicator is red.
  - **AC-08.2** — Given a station with 1, 2 or 3 bikes, when it is shown, then its indicator is orange.
  - **AC-08.3** — Given a station with 4 or more bikes, when it is shown, then its indicator is green.
  - **AC-08.4** — Given any station, when it is shown, then the bike count is visible besides the colour.
- **Dependencies:** US-06
- **Requirements:** FR-DSP-05, NFR-ACC-01

### US-09 · Know there are no stations nearby
- **Epic:** EP-02 · **Priority:** Must · **Value:** Medium
- **As a** user outside the BiciMAD area, **I want** the widget to tell me there are no stations nearby, **so that** I do not mistake an empty widget for a failure.
- **Acceptance criteria:**
  - **AC-09.1** — Given no in-service station is 1 km away or less, when the widget loads, then it shows "No stations nearby".
- **Dependencies:** US-06
- **Requirements:** FR-SEL-08

---

## EP-03 · Data refresh

### US-10 · Refresh manually
- **Epic:** EP-03 · **Priority:** Must · **Value:** High
- **As a** user who has moved, **I want** to tap "Refresh" to get my location and fresh data, **so that** I see the stations where I am now.
- **Acceptance criteria:**
  - **AC-10.1** — Given the widget with data, when I tap "Refresh", then an in-progress indicator is shown.
  - **AC-10.2** — Given I have moved to another area, when I tap "Refresh" and the location is obtained, then the shown set is recomputed for the new location.
  - **AC-10.3** — Given GPS does not respond within 10 s and the last known location is 5 min old or less, when I refresh, then that location is used.
  - **AC-10.4** — Given GPS does not respond within 10 s and there is no recent known location, when I refresh, then the current set is kept and "Couldn't get your location" appears.
  - **AC-10.5** — Given 4G and GPS available, when I tap "Refresh", then the widget updates in ≤ 5 s at p90 (excluding the GPS wait).
  - **AC-10.6** — Given feed URLs stored less than 24 h ago, when I tap "Refresh", then the discovery document is not downloaded.
- **Dependencies:** US-06, Q-003
- **Requirements:** FR-INT-01, FR-DSP-09, FR-DSP-10, FR-LOC-01, FR-LOC-04, FR-LOC-05, FR-LOC-06, FR-SEL-09, FR-APP-02, FR-DAT-06, NFR-PERF-01

### US-11 · Automatic availability refresh
- **Epic:** EP-03 · **Priority:** Must · **Value:** High
- **As a** user, **I want** bike counts to update by themselves from time to time, **so that** I do not always have to refresh by hand.
- **Acceptance criteria:**
  - **AC-11.1** — Given a placed widget, when ~15 min pass (subject to system conditions), then bikes and docks of the shown set are updated.
  - **AC-11.2** — Given an automatic refresh, when it runs, then location is not requested and the set of stations does not change.
  - **AC-11.3** — Given I remove all widgets, when I inspect scheduled work, then no automatic refresh remains.
  - **AC-11.4** — Given I reboot the device with widgets placed, when it starts, then the widget shows the last snapshot and the automatic refresh is still scheduled.
  - **AC-11.5** — Given an automatic refresh, when it runs, then it downloads only `station_status`.
  - **AC-11.6** — Given a station in the shown set goes out of service, when an automatic refresh runs, then its row shows "Unavailable".
  - **AC-11.7** — Given a non-virtual station in the shown set has not reported for more than 60 min, when an automatic refresh runs, then its row shows "Unavailable".
- **Dependencies:** US-06
- **Requirements:** FR-REF-01, FR-REF-02, FR-REF-03, FR-REF-04, FR-DAT-03, FR-DAT-04, FR-DAT-05, FR-DSP-14, NFR-BAT-01, NFR-BAT-02, NFR-DATA-01, NFR-REL-01, NFR-REL-02

### US-12 · Know how old the data is
- **Epic:** EP-03 · **Priority:** Must · **Value:** High
- **As a** user, **I want** to see the data's age and a warning when it is stale, **so that** I do not trust old figures.
- **Acceptance criteria:**
  - **AC-12.1** — Given a snapshot from 7 min ago, when I look at the widget, then it says "7 min ago".
  - **AC-12.2** — Given a snapshot older than 15 min, when I look at the widget, then the stale-data signal is visible.
  - **AC-12.3** — Given any widget state, when I look at it, then there is no "LIVE" label or real-time indication.
  - **AC-12.4** — Given data downloaded now from a feed whose `last_updated` is 20 min old, when I look at the widget, then the age and the stale signal follow the feed time.
- **Dependencies:** US-06
- **Requirements:** FR-DSP-06, FR-DSP-07, FR-DSP-08, FR-DAT-09

---

## EP-04 · Actions from the widget

### US-13 · Walk to a station
- **Epic:** EP-04 · **Priority:** Must · **Value:** High
- **As a** user, **I want** to tap a station and get the walking route, **so that** I can get there without searching a map.
- **Acceptance criteria:**
  - **AC-13.1** — Given a station in the widget, when I tap its row, then the maps app opens with walking navigation to its coordinates.
  - **AC-13.2** — Given a device without a maps app, when I tap a row, then the route opens in the browser.
- **Dependencies:** US-06
- **Requirements:** FR-INT-02, FR-INT-03

### US-14 · Open the operator's app
- **Epic:** EP-04 · **Priority:** Should · **Value:** Medium
- **As a** user about to pick up a bike, **I want** to open the BiciMAD app from the widget, **so that** I can unlock it quickly.
- **Acceptance criteria:**
  - **AC-14.1** — Given the BiciMAD app is installed, when I tap the operator icon, then the BiciMAD app opens.
  - **AC-14.2** — Given the BiciMAD app is not installed, when I tap the icon, then its Google Play page opens.
- **Dependencies:** US-06
- **Requirements:** FR-DSP-11, FR-INT-04

---

## EP-05 · Errors and edge cases

### US-15 · Keep seeing data when the network fails
- **Epic:** EP-05 · **Priority:** Must · **Value:** High
- **As a** user, **I want** the widget to keep the last data and warn me when it could not update it, **so that** I have approximate information instead of nothing.
- **Acceptance criteria:**
  - **AC-15.1** — Given previous data and no connectivity, when a refresh fails, then the data is kept with its original time and "No connection" appears.
  - **AC-15.2** — Given previous data and a feed that errors, takes longer than 15 s or returns invalid data, when a refresh fails, then the data is kept and "Service unavailable" appears.
  - **AC-15.3** — Given no previous data, when a refresh fails, then an error state with "Refresh" is shown.
  - **AC-15.4** — Given a feed URL that answers HTTP 404 or an invalid document, when a refresh runs, then the discovery document is read again once and the feed is retried with the new URL.
  - **AC-15.5** — Given a feed that answers a server error, times out or has no connection, when a refresh runs, then the discovery document is not read again and the notice is shown.
- **Dependencies:** US-10, US-11
- **Requirements:** FR-ERR-01, FR-ERR-02, FR-ERR-03, FR-ERR-04, FR-DAT-07, FR-DAT-08

### US-16 · Use the widget in my language
- **Epic:** EP-05 · **Priority:** Must · **Value:** Medium
- **As a** resident or visitor, **I want** the text in Spanish or English, **so that** I understand it.
- **Acceptance criteria:**
  - **AC-16.1** — Given the system language is Spanish, when I look at the widget and the app, then all text is in Spanish.
  - **AC-16.2** — Given the system language is not Spanish, when I look at the widget and the app, then all text is in English.
- **Dependencies:** —
- **Requirements:** FR-DSP-13, NFR-I18N-01

---

## EP-06 · Quality, privacy and publication

### US-17 · Location privacy
- **Epic:** EP-06 · **Priority:** Must · **Value:** High
- **As a** user, **I want** my location never to leave the phone, **so that** I can trust the app.
- **Acceptance criteria:**
  - **AC-17.1** — Given a refresh, when network traffic is inspected, then no request contains the user's coordinates.
  - **AC-17.2** — Given a forced crash, when the Crashlytics report is reviewed, then it contains no coordinates.
  - **AC-17.3** — Given the Play listing, when the data-safety section is reviewed, then it only declares crash diagnostics, not linked to identity.
  - **AC-17.4** — Given the app's network traffic, when it is inspected, then every connection uses HTTPS.
- **Dependencies:** —
- **Requirements:** NFR-PRIV-01, NFR-PRIV-02, NFR-PRIV-03, NFR-SEC-02, NFR-LEG-02

### US-18 · Prepare for other networks
- **Epic:** EP-06 · **Priority:** Should · **Value:** Medium
- **As the** product owner, **I want** the bike network to be configuration rather than code, **so that** BiciNRivas or other GBFS networks can be added later with little effort.
- **Acceptance criteria:**
  - **AC-18.1** — Given a test configuration that replaces BiciMAD with BiciNRivas's GBFS feed, when the app runs with a location in Rivas, then it shows Rivas stations without changing selection or display logic.
  - **AC-18.2** — Given the APK's code, when it is reviewed, then it contains no third-party credentials or API keys (except Firebase's public configuration).
  - **AC-18.3** — Given the distance module, when it is replaced by an alternative implementation in tests, then selection works without other changes.
  - **AC-18.4** — Given a GBFS network whose `station_status` has no `status` field, when the widget loads, then stations with `is_installed` and `is_renting` true are shown.
- **Dependencies:** —
- **Requirements:** NFR-EXT-01, NFR-EXT-02, NFR-SEC-01

### US-19 · Basic accessibility and compatibility
- **Epic:** EP-06 · **Priority:** Should · **Value:** Medium
- **As a** user with a screen reader or an older phone, **I want** to be able to use the widget, **so that** I am not left out.
- **Acceptance criteria:**
  - **AC-19.1** — Given TalkBack is on, when I go through the widget, then every control and station row is announced with an understandable description.
  - **AC-19.2** — Given a device with Android 8.0, when I install the app and add both widgets, then US-02 to US-15 work.
- **Dependencies:** —
- **Requirements:** NFR-ACC-02, NFR-COMP-01
