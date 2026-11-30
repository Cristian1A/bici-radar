/// Live smoke test of the BiciMAD GBFS feeds, run on demand:
///
/// ```bash
/// dart run tool/gbfs_smoke.dart            # human-readable report
/// dart run tool/gbfs_smoke.dart --json     # machine-readable
/// dart run tool/gbfs_smoke.dart --no-flows # endpoints only, fewer requests
/// dart run tool/gbfs_smoke.dart | tee report.txt   # to keep a copy
/// ```
///
/// With the snap install of Flutter, redirecting stdout to a file (`> f`)
/// loses the output: the snap confinement blocks the write. Pipe instead.
///
/// Checks the real endpoints (HTTP status, redirects, headers, GBFS 2.3
/// structure, freshness, ids across feeds) and whether the app's parser
/// accepts them, then runs the app's own refresh flows to count requests and
/// bytes. Not part of `flutter test` and not used by CI: BiciMAD being down
/// must not break the build.
///
/// It never writes the app's storage (it uses an in-memory store) and never
/// uses the user's location: the flows use a fixed public point, Puerta del
/// Sol (NFR-PRIV-01).
///
/// Exit code: 0 without failures, 1 if any check fails, 2 on bad arguments.
library;

import 'dart:convert';
import 'dart:io';

import 'package:bici_radar/data/gbfs_client.dart';
import 'package:bici_radar/data/network_config.dart';
import 'package:bici_radar/data/refresh_service.dart';
import 'package:bici_radar/data/snapshot_store.dart';
import 'package:bici_radar/domain/selection.dart';
import 'package:bici_radar/domain/station.dart';

import 'src/gbfs_checks.dart';
import 'src/metered_client.dart';

/// Public landmark used as origin for the flows (not a user location).
const puertaDelSol = GeoPoint(40.4169, -3.7035);

Future<void> main(List<String> args) async {
  final unknown = args.where(
    (a) => !{'--json', '--no-flows', '-h', '--help'}.contains(a),
  );
  if (unknown.isNotEmpty || args.contains('-h') || args.contains('--help')) {
    stderr.writeln(
      'usage: dart run tool/gbfs_smoke.dart [--json] [--no-flows]',
    );
    exitCode = unknown.isEmpty ? 0 : 2;
    return;
  }
  final report = await run(
    network: bicimad,
    flows: !args.contains('--no-flows'),
  );
  if (args.contains('--json')) {
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(report.toJson()));
  } else {
    report.printTo(stdout);
  }
  exitCode = report.findings.any((f) => f.level == Level.fail) ? 1 : 0;
}

class SmokeReport {
  final List<Finding> findings = [];
  final List<RequestRecord> endpoints = [];
  final Map<String, Object?> conditional = {};
  final Map<String, Map<String, Object?>> flows = {};
  final List<OverflowCandidate> overflow = [];

  Map<String, Object?> toJson() => {
    'checked_at': DateTime.now().toUtc().toIso8601String(),
    'findings': [for (final f in findings) f.toJson()],
    'endpoints': [for (final e in endpoints) e.toJson()],
    'conditional_requests': conditional,
    'flows': flows,
    'overflow_candidates': [for (final o in overflow) o.toJson()],
  };

  void printTo(IOSink out) {
    out.writeln(
      'BiciMAD GBFS smoke test — ${DateTime.now().toUtc().toIso8601String()}\n',
    );
    out.writeln('Endpoints');
    for (final e in endpoints) {
      out.writeln(
        '  ${e.status}  ${e.finalUrl}\n'
        '       redirects ${e.redirects} · ${e.elapsed.inMilliseconds} ms · '
        'wire ${_kb(e.wireBytes)} · decoded ${_kb(e.decodedBytes)} · '
        '${e.headers.entries.map((h) => '${h.key}: ${h.value}').join(' · ')}',
      );
    }
    out.writeln('\nConditional requests on station_status');
    conditional.forEach((k, v) => out.writeln('  $k → $v'));
    if (overflow.isNotEmpty) {
      out.writeln(
        '\nStations to check on site: 0 bikes but overflow bikes (D-048)',
      );
      for (final o in overflow) {
        out.writeln('  $o');
      }
    }
    out.writeln('\nChecks');
    for (final f in findings) {
      out.writeln('  $f');
    }
    if (flows.isNotEmpty) {
      out.writeln('\nApp flows (GbfsClient + RefreshService, in-memory store)');
      flows.forEach((name, m) {
        out.writeln(
          '  $name: ${m['requests']} requests ${m['feeds']} · '
          'wire ${_kb(m['wire_bytes']! as int)} · decoded ${_kb(m['decoded_bytes']! as int)} · '
          '${m['ms']} ms · ${m['result']}',
        );
      });
    }
    final fails = findings.where((f) => f.level == Level.fail).length;
    final warns = findings.where((f) => f.level == Level.warn).length;
    out.writeln('\n$fails failures, $warns warnings');
  }
}

Future<SmokeReport> run({
  required NetworkConfig network,
  required bool flows,
}) async {
  final report = SmokeReport();
  final client = MeteredClient();
  try {
    await _endpoints(network, client, report);
  } on Object catch (e) {
    report.findings.add(Finding(Level.fail, 'network', 'request failed: $e'));
  } finally {
    report.endpoints.addAll(client.records);
    client.close();
  }
  if (flows) await _flows(network, report);
  return report;
}

Future<void> _endpoints(
  NetworkConfig network,
  MeteredClient client,
  SmokeReport report,
) async {
  final now = DateTime.now().toUtc();
  final f = report.findings;

  final discovery = await _getJson(
    client,
    network.discoveryUrl,
    'discovery',
    f,
  );
  final rec = client.records.last;
  if (rec.redirects > 0) {
    f.add(
      Finding(
        Level.info,
        'discovery',
        '${rec.redirects} redirects → ${rec.finalUrl}',
      ),
    );
  }
  if (discovery == null) return;
  f.addAll(checkEnvelope('discovery', discovery, now: now));
  f.addAll(checkDiscovery(discovery, language: network.feedLanguage));

  final urls = _feedUrls(discovery, network.feedLanguage);
  Object? info;
  Object? status;
  for (final name in [
    'system_information',
    'station_information',
    'station_status',
  ]) {
    final url = urls[name];
    if (url == null) continue;
    final json = await _getJson(client, url, name, f);
    if (json == null) continue;
    f.addAll(checkEnvelope(name, json, now: DateTime.now().toUtc()));
    if (name == 'system_information') {
      final data = (json as Map)['data'];
      final licence = [
        for (final k in [
          'license_id',
          'license_url',
          'attribution_organization_name',
          'attribution_url',
        ])
          if (data is Map && data[k] != null) '$k=${data[k]}',
      ];
      f.add(
        Finding(
          licence.isEmpty ? Level.warn : Level.info,
          name,
          licence.isEmpty
              ? 'no licence or attribution fields (Q-002)'
              : licence.join(', '),
        ),
      );
    }
    if (name == 'station_information') {
      info = json;
      f.addAll(checkStationInformation(json));
    }
    if (name == 'station_status') {
      status = json;
      f.addAll(checkStationStatus(json, now: DateTime.now().toUtc()));
    }
  }
  f.addAll(checkConsistency(info, status));
  report.overflow.addAll(overflowCandidates(info, status));

  if (urls['station_status'] case final url?) {
    for (final (label, headers) in [
      (
        'If-Modified-Since',
        {'If-Modified-Since': HttpDate.format(DateTime.now())},
      ),
      ('If-None-Match', {'If-None-Match': '"probe"'}),
    ]) {
      await client.get(url, headers: headers);
      final r = client.records.removeLast();
      report.conditional[label] = 'HTTP ${r.status}, ${r.wireBytes} bytes';
    }
  }
}

Future<void> _flows(NetworkConfig network, SmokeReport report) async {
  final store = SnapshotStore(MemoryKeyValueStore(), networkId: network.id);
  Future<void> flow(
    String name,
    Future<String> Function(RefreshService s) body,
  ) async {
    final client = MeteredClient();
    final service = RefreshService(
      client: GbfsClient(network: network, httpClient: client),
      store: store,
    );
    final watch = Stopwatch()..start();
    final result = await body(service);
    client.close();
    report.flows[name] = {
      'requests': client.records.length,
      'feeds': [for (final r in client.records) r.url.pathSegments.last],
      'wire_bytes': client.records.fold<int>(0, (s, r) => s + r.wireBytes),
      'decoded_bytes': client.records.fold<int>(
        0,
        (s, r) => s + r.decodedBytes,
      ),
      'ms': watch.elapsedMilliseconds,
      'result': result,
    };
  }

  String describe(WidgetData d) => d.lastFailure != null
      ? 'failure ${d.lastFailure!.name}'
      : '${d.snapshot?.stations.length ?? 0} stations selected';

  Future<String> manual(RefreshService s) async => describe(
    await s.manualRefresh(
      widgetId: 1,
      origin: puertaDelSol,
      size: WidgetSize.expanded,
      now: DateTime.now().toUtc(),
    ),
  );

  await flow('manual (first run)', manual);
  await flow('manual (cached station_information)', manual);
  await flow(
    'automatic',
    (s) async => describe(
      (await s.automaticRefresh(
        widgetIds: [1],
        now: DateTime.now().toUtc(),
      ))[1]!,
    ),
  );
  for (final entry in report.flows.entries) {
    if ('${entry.value['result']}'.startsWith('failure')) {
      report.findings.add(
        Finding(Level.fail, 'flow', '${entry.key}: ${entry.value['result']}'),
      );
    }
  }
}

Future<Object?> _getJson(
  MeteredClient client,
  Uri url,
  String name,
  List<Finding> f,
) async {
  final response = await client.get(
    url,
    headers: const {'Accept': 'application/json'},
  );
  if (response.statusCode != 200) {
    f.add(Finding(Level.fail, name, 'HTTP ${response.statusCode}'));
    return null;
  }
  final r = client.records.last;
  if (r.finalUrl.scheme != 'https') {
    f.add(Finding(Level.fail, name, 'final URL is not HTTPS: ${r.finalUrl}'));
  }
  try {
    return jsonDecode(utf8.decode(response.bodyBytes));
  } on FormatException catch (e) {
    f.add(Finding(Level.fail, name, 'invalid JSON: ${e.message}'));
    return null;
  }
}

Map<String, Uri> _feedUrls(Object? discovery, String language) {
  final data = (discovery as Map)['data'] as Map;
  final lang = (data[language] ?? data.values.first) as Map;
  return {
    for (final f in lang['feeds'] as List)
      if (f is Map && f['name'] is String && f['url'] is String)
        f['name'] as String: Uri.parse(f['url'] as String),
  };
}

String _kb(int bytes) => '${(bytes / 1024).toStringAsFixed(1)} KB';
