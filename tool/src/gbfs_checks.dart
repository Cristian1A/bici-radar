/// Checks of live GBFS 2.3 documents against the spec and the app's parser,
/// used by `tool/gbfs_smoke.dart`.
///
/// Pure functions over decoded JSON, tested offline with the fixtures in
/// `test/fixtures/gbfs/`. Thresholds here are diagnostics for developers, not
/// product rules: the widget's rules live in `lib/` (srs.md).
library;

import 'package:bici_radar/data/gbfs_parser.dart';
import 'package:bici_radar/domain/station.dart' show silentAfter;

enum Level { ok, info, warn, fail }

class Finding {
  const Finding(this.level, this.check, this.message);

  final Level level;
  final String check;
  final String message;

  Map<String, Object?> toJson() => {
    'level': level.name,
    'check': check,
    'message': message,
  };

  @override
  String toString() => '[${level.name.toUpperCase()}] $check: $message';
}

/// A feed older than this is reported as a warning (diagnostic only).
const Duration feedAgeWarning = Duration(minutes: 5);

/// A station whose `last_reported` is older than this is silent: the app
/// does not select it (D-046).
const Duration silentStationAfter = silentAfter;

/// Feeds the app needs from discovery (FR-DAT-01).
const requiredFeeds = ['station_information', 'station_status'];

/// GBFS 2.3 required fields (station_status also requires
/// `num_docks_available` except for virtual stations).
const requiredInfoFields = ['station_id', 'name', 'lat', 'lon'];
const requiredStatusFields = [
  'station_id',
  'num_bikes_available',
  'is_installed',
  'is_renting',
  'is_returning',
  'last_reported',
];

List<Finding> checkDiscovery(Object? json, {required String language}) {
  const check = 'discovery';
  final doc = _obj(json);
  if (doc == null) {
    return [const Finding(Level.fail, check, 'not a JSON object')];
  }
  final out = [_version(check, doc)];
  final data = _obj(doc['data']);
  if (data == null || data.isEmpty) {
    return out..add(const Finding(Level.fail, check, 'no data.<lang>'));
  }
  out.add(Finding(Level.info, check, 'languages: ${data.keys.join(', ')}'));
  if (!data.containsKey(language)) {
    out.add(Finding(Level.warn, check, 'language "$language" missing'));
  }
  final feeds = _obj(data[language] ?? data.values.first)?['feeds'];
  final urls = <String, String>{
    if (feeds is List)
      for (final f in feeds)
        if (f is Map && f['name'] is String && f['url'] is String)
          f['name'] as String: f['url'] as String,
  };
  out.add(Finding(Level.info, check, 'feeds: ${urls.keys.join(', ')}'));
  for (final r in requiredFeeds) {
    if (!urls.containsKey(r)) {
      out.add(Finding(Level.fail, check, 'required feed "$r" missing'));
    }
  }
  final notHttps = [
    for (final e in urls.entries)
      if (!e.value.startsWith('https://')) e.key,
  ];
  out.add(
    notHttps.isEmpty
        ? const Finding(Level.ok, check, 'every feed URL is HTTPS')
        : Finding(Level.fail, check, 'non-HTTPS feeds: $notHttps'),
  );
  try {
    parseDiscovery(json, language: language);
    out.add(const Finding(Level.ok, check, 'app parser accepts it'));
  } on GbfsFormatException catch (e) {
    out.add(Finding(Level.fail, check, 'app parser rejects it: ${e.message}'));
  }
  return out;
}

/// `last_updated`, `ttl` and `version` of any GBFS document.
List<Finding> checkEnvelope(
  String feed,
  Object? json, {
  required DateTime now,
}) {
  final doc = _obj(json);
  if (doc == null) {
    return [Finding(Level.fail, feed, 'not a JSON object')];
  }
  final out = [_version(feed, doc)];
  final lastUpdated = doc['last_updated'];
  final ttl = doc['ttl'];
  if (lastUpdated is int) {
    final age = now.difference(_epoch(lastUpdated));
    out.add(
      Finding(
        age > feedAgeWarning ? Level.warn : Level.ok,
        feed,
        'last_updated ${age.inSeconds} s ago'
        '${ttl is int ? ', ttl $ttl s' : ''}',
      ),
    );
    if (age < const Duration(minutes: -1)) {
      out.add(Finding(Level.warn, feed, 'last_updated is in the future'));
    }
  } else {
    out.add(Finding(Level.fail, feed, 'last_updated missing or not an int'));
  }
  if (ttl is! int) {
    out.add(Finding(Level.fail, feed, 'ttl missing or not an integer'));
  }
  return out;
}

List<Finding> checkStationInformation(Object? json) {
  const feed = 'station_information';
  final rows = _rows(json);
  if (rows == null) {
    return [const Finding(Level.fail, feed, 'no data.stations list')];
  }
  final out = <Finding>[
    Finding(Level.info, feed, '${rows.length} stations'),
    ..._requiredFields(feed, rows, requiredInfoFields),
    ..._duplicates(feed, rows),
  ];
  final virtual = rows.where((r) => r['is_virtual_station'] == true).length;
  if (virtual > 0) {
    out.add(Finding(Level.info, feed, '$virtual virtual stations'));
  }
  out.add(
    _parserCompat(
      feed,
      rows.length,
      () => parseStationInformation(json).length,
    ),
  );
  return out;
}

List<Finding> checkStationStatus(Object? json, {required DateTime now}) {
  const feed = 'station_status';
  final rows = _rows(json);
  if (rows == null) {
    return [const Finding(Level.fail, feed, 'no data.stations list')];
  }
  final out = <Finding>[
    Finding(Level.info, feed, '${rows.length} stations'),
    ..._requiredFields(feed, rows, requiredStatusFields),
    ..._duplicates(feed, rows),
  ];
  final withoutDocks = rows
      .where((r) => r['num_docks_available'] == null)
      .length;
  if (withoutDocks > 0) {
    out.add(
      Finding(Level.warn, feed, '$withoutDocks without num_docks_available'),
    );
  }

  // `status` is a PBSC extension, not GBFS: D-010 depends on it (Q-028).
  final statuses = <String, int>{};
  for (final r in rows) {
    final s = '${r['status'] ?? '<absent>'}';
    statuses[s] = (statuses[s] ?? 0) + 1;
  }
  out.add(Finding(Level.info, feed, 'status (non-standard field): $statuses'));

  final inService = rows.where(_inService).toList();
  final zero = inService.where((r) => r['num_bikes_available'] == 0).length;
  out.add(
    Finding(
      Level.info,
      feed,
      '${inService.length} in service, $zero with 0 bikes',
    ),
  );

  final overflowHidden = inService
      .where(
        (r) =>
            r['num_bikes_available'] == 0 && _int(r['num_bikes_overflow']) > 0,
      )
      .length;
  if (overflowHidden > 0) {
    out.add(
      Finding(
        Level.warn,
        feed,
        '$overflowHidden in service with 0 bikes but num_bikes_overflow > 0 '
        '(not counted, D-048)',
      ),
    );
  }

  final reportedZero = rows.where((r) => r['last_reported'] == 0).length;
  if (reportedZero > 0) {
    out.add(
      Finding(
        Level.warn,
        feed,
        '$reportedZero with last_reported = 0 (exempt, D-046)',
      ),
    );
  }
  final silent = inService.where((r) {
    final t = r['last_reported'];
    return t is int && t > 0 && now.difference(_epoch(t)) > silentStationAfter;
  }).length;
  out.add(
    Finding(
      silent > 0 ? Level.warn : Level.ok,
      feed,
      '$silent in service with last_reported older than '
      '${silentStationAfter.inMinutes} min (not selected, D-046)',
    ),
  );

  final negative = rows
      .where(
        (r) =>
            _int(r['num_bikes_available']) < 0 ||
            _int(r['num_docks_available']) < 0,
      )
      .length;
  if (negative > 0) {
    out.add(Finding(Level.warn, feed, '$negative with negative counts'));
  }
  out.add(
    _parserCompat(
      feed,
      rows.length,
      () => parseStationStatus(json).stations.length,
    ),
  );
  return out;
}

/// Cross-feed coherence: same ids, counts within capacity, time skew.
List<Finding> checkConsistency(Object? information, Object? status) {
  const check = 'consistency';
  final info = _rows(information);
  final stat = _rows(status);
  if (info == null || stat == null) return const [];
  final infoIds = {for (final r in info) '${r['station_id']}'};
  final statIds = {for (final r in stat) '${r['station_id']}'};
  final onlyStatus = statIds.difference(infoIds);
  final onlyInfo = infoIds.difference(statIds);
  final out = <Finding>[
    if (onlyStatus.isEmpty && onlyInfo.isEmpty)
      Finding(Level.ok, check, 'same ${infoIds.length} ids in both feeds')
    else
      Finding(
        Level.warn,
        check,
        'only in station_status: ${_sample(onlyStatus)}; '
        'only in station_information: ${_sample(onlyInfo)}',
      ),
  ];
  final capacity = {for (final r in info) '${r['station_id']}': r['capacity']};
  final over = stat.where((r) {
    final c = capacity['${r['station_id']}'];
    return c is int &&
        _int(r['num_bikes_available']) + _int(r['num_docks_available']) > c;
  }).length;
  if (over > 0) {
    out.add(Finding(Level.warn, check, '$over with bikes + docks > capacity'));
  }
  final a = _obj(information)?['last_updated'];
  final b = _obj(status)?['last_updated'];
  if (a is int && b is int) {
    out.add(
      Finding(Level.info, check, 'last_updated skew: ${(a - b).abs()} s'),
    );
  }
  return out;
}

/// In-service stations with 0 bikes but overflow bikes, to check on site
/// whether those bikes can be rented (D-048).
class OverflowCandidate {
  const OverflowCandidate({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    required this.overflow,
  });

  final String id;
  final String name;
  final num lat;
  final num lon;
  final int overflow;

  Map<String, Object?> toJson() => {
    'station_id': id,
    'name': name,
    'lat': lat,
    'lon': lon,
    'num_bikes_overflow': overflow,
  };

  @override
  String toString() => '$id  $name  ($lat, $lon)  overflow $overflow';
}

List<OverflowCandidate> overflowCandidates(
  Object? information,
  Object? status,
) {
  final info = {
    for (final r in _rows(information) ?? const <Map<String, Object?>>[])
      '${r['station_id']}': r,
  };
  return [
    for (final r in _rows(status) ?? const <Map<String, Object?>>[])
      if (_inService(r) &&
          r['num_bikes_available'] == 0 &&
          _int(r['num_bikes_overflow']) > 0)
        if (info['${r['station_id']}'] case final i?)
          OverflowCandidate(
            id: '${r['station_id']}',
            name: '${i['name']}',
            lat: i['lat'] is num ? i['lat']! as num : 0,
            lon: i['lon'] is num ? i['lon']! as num : 0,
            overflow: _int(r['num_bikes_overflow']),
          ),
  ];
}

// --- helpers ----------------------------------------------------------------

Map<String, Object?>? _obj(Object? v) => v is Map<String, Object?> ? v : null;

List<Map<String, Object?>>? _rows(Object? json) {
  final stations = _obj(_obj(json)?['data'])?['stations'];
  return stations is List
      ? stations.whereType<Map<String, Object?>>().toList()
      : null;
}

int _int(Object? v) => v is int ? v : 0;

/// Same rule as the app (D-047): `status` only counts when present.
bool _inService(Map<String, Object?> r) =>
    r['is_installed'] == true &&
    r['is_renting'] == true &&
    (r['status'] == null || r['status'] == 'IN_SERVICE');

DateTime _epoch(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

String _sample(Set<String> ids) =>
    ids.isEmpty ? 'none' : '${ids.length} (${ids.take(5).join(', ')})';

Finding _version(String feed, Map<String, Object?> doc) {
  final v = doc['version'];
  return v == '2.3'
      ? Finding(Level.ok, feed, 'GBFS version 2.3')
      : Finding(Level.warn, feed, 'GBFS version "$v" (the app expects 2.3)');
}

List<Finding> _requiredFields(
  String feed,
  List<Map<String, Object?>> rows,
  List<String> fields,
) {
  final missing = <String, int>{
    for (final f in fields)
      if (rows.where((r) => r[f] == null).length case final n when n > 0) f: n,
  };
  return [
    if (missing.isEmpty)
      Finding(Level.ok, feed, 'every station has the GBFS 2.3 required fields')
    else
      Finding(Level.fail, feed, 'stations missing required fields: $missing'),
  ];
}

List<Finding> _duplicates(String feed, List<Map<String, Object?>> rows) {
  final seen = <String>{};
  final dup = <String>{
    for (final r in rows)
      if (!seen.add('${r['station_id']}')) '${r['station_id']}',
  };
  return [
    if (dup.isNotEmpty)
      Finding(Level.warn, feed, 'repeated station_id: ${_sample(dup)}'),
  ];
}

Finding _parserCompat(String feed, int raw, int Function() parse) {
  try {
    final parsed = parse();
    return parsed == raw
        ? Finding(Level.ok, feed, 'app parser reads all $raw stations')
        : Finding(
            Level.warn,
            feed,
            'app parser skips ${raw - parsed} of $raw stations',
          );
  } on GbfsFormatException catch (e) {
    return Finding(Level.fail, feed, 'app parser rejects it: ${e.message}');
  }
}
