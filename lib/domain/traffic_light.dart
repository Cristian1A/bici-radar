/// Availability colour of a station (FR-DSP-05, D-006).
enum TrafficLight { red, orange, green }

/// Red with 0 bikes, orange with 1–3, green with 4 or more.
///
/// Absolute thresholds, independent of station capacity (D-006). The bike
/// count is always shown next to the colour (NFR-ACC-01).
TrafficLight trafficLight({required int bikes}) {
  if (bikes <= 0) return TrafficLight.red;
  if (bikes <= 3) return TrafficLight.orange;
  return TrafficLight.green;
}
