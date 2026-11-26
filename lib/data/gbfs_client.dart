/// HTTP access to a network's GBFS feeds (FR-DAT-01).
///
/// Requests never carry the user's location: they are plain GETs of public
/// feeds (NFR-PRIV-01). Only HTTPS is used (NFR-SEC-02).
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/station.dart';
import '../domain/widget_state.dart';
import 'gbfs_parser.dart';
import 'network_config.dart';

/// A feed request failed. [failure] is the notice to show (FR-ERR-01,
/// FR-ERR-02).
class FeedException implements Exception {
  const FeedException(this.failure, this.reason);

  final RefreshFailure failure;
  final String reason;

  @override
  String toString() => 'FeedException(${failure.name}): $reason';
}

class GbfsClient {
  GbfsClient({
    required this.network,
    required http.Client httpClient,
    this.timeout = const Duration(seconds: 15),
  }) : _http = httpClient;

  final NetworkConfig network;
  final http.Client _http;

  /// A request is failed after this long (D-037).
  final Duration timeout;

  /// Reads the discovery document.
  Future<GbfsFeeds> fetchFeeds() async => _parse(
    await _get(network.discoveryUrl),
    (json) => parseDiscovery(json, language: network.feedLanguage),
  );

  /// Downloads `station_information` (about 560 KB for BiciMAD, D-033).
  Future<List<StationInfo>> fetchStationInformation(GbfsFeeds feeds) async =>
      _parse(await _get(feeds.stationInformation), parseStationInformation);

  /// Downloads `station_status`.
  Future<Map<String, Availability>> fetchStationStatus(GbfsFeeds feeds) async =>
      _parse(await _get(feeds.stationStatus), parseStationStatus);

  Future<String> _get(Uri url) async {
    if (url.scheme != 'https') {
      throw FeedException(
        RefreshFailure.serviceUnavailable,
        'refusing non-HTTPS URL',
      );
    }
    final http.Response response;
    try {
      response = await _http
          .get(url, headers: const {'Accept': 'application/json'})
          .timeout(timeout);
    } on TimeoutException {
      throw FeedException(
        RefreshFailure.serviceUnavailable,
        'no response after ${timeout.inSeconds} s',
      );
    } on http.ClientException catch (e) {
      // DNS failure, refused or dropped connection: the device is offline or
      // cannot reach the server.
      throw FeedException(RefreshFailure.noConnection, e.message);
    }
    if (response.statusCode != 200) {
      throw FeedException(
        RefreshFailure.serviceUnavailable,
        'HTTP ${response.statusCode}',
      );
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  T _parse<T>(String body, T Function(Object? json) parse) {
    try {
      return parse(jsonDecode(body));
    } on FormatException catch (e) {
      throw FeedException(RefreshFailure.serviceUnavailable, e.message);
    } on GbfsFormatException catch (e) {
      throw FeedException(RefreshFailure.serviceUnavailable, e.message);
    }
  }
}
