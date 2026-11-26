import 'dart:convert';

import 'package:bici_radar/data/gbfs_client.dart';
import 'package:bici_radar/data/network_config.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures.dart';

/// A fake BiciMAD server serving the real fixtures. Records every request so
/// tests can check what was downloaded (NFR-DATA-01) and that no request
/// carries the user's location (NFR-PRIV-01).
class FakeFeed {
  final List<Uri> requests = [];

  /// When set, every request fails this way instead of answering.
  Future<http.Response> Function(http.Request)? failWith;

  /// Overrides the body of `station_status`.
  String? statusBody;

  late final http.Client httpClient = MockClient((request) async {
    requests.add(request.url);
    if (failWith case final f?) return f(request);
    final path = request.url.path;
    if (request.url == bicimad.discoveryUrl) {
      return _json(fixtureText('gbfs.json'));
    }
    if (path.endsWith('/station_information')) {
      return _json(fixtureText('station_information.json'));
    }
    if (path.endsWith('/station_status')) {
      return _json(statusBody ?? fixtureText('station_status.json'));
    }
    return http.Response('not found', 404);
  });

  GbfsClient client({Duration timeout = const Duration(seconds: 15)}) =>
      GbfsClient(network: bicimad, httpClient: httpClient, timeout: timeout);

  List<String> get feedsRequested => [
    for (final u in requests)
      u == bicimad.discoveryUrl ? 'discovery' : u.pathSegments.last,
  ];

  static http.Response _json(String body) => http.Response.bytes(
    utf8.encode(body),
    200,
    headers: {'content-type': 'application/json'},
  );
}
