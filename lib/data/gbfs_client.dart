/// HTTP access to a network's GBFS feeds (FR-DAT-01).
///
/// Requests never carry the user's location: they are plain GETs of public
/// feeds (NFR-PRIV-01). Only HTTPS is used (NFR-SEC-02).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show TlsException;

import 'package:http/http.dart' as http;

import '../domain/widget_state.dart';
import 'gbfs_parser.dart';
import 'network_config.dart';

/// A feed request failed. [failure] is the notice to show (FR-ERR-01,
/// FR-ERR-02).
class FeedException implements Exception {
  const FeedException(this.failure, this.reason, {this.feedMoved = false});

  final RefreshFailure failure;
  final String reason;

  /// The feed URL may have moved: HTTP 404 or a body that is not the
  /// expected GBFS document. The discovery document is read again (FR-DAT-07,
  /// D-044). Server errors, timeouts and lost connections never set it.
  final bool feedMoved;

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
  Future<StationStatusFeed> fetchStationStatus(GbfsFeeds feeds) async =>
      _parse(await _get(feeds.stationStatus), parseStationStatus);

  Future<String> _get(Uri url) async {
    if (url.scheme != 'https') {
      throw FeedException(
        RefreshFailure.serviceUnavailable,
        'refusing non-HTTPS URL',
      );
    }
    // On timeout the request is also aborted, so a background refresh does
    // not keep downloading after giving up. Clients that cannot abort (e.g.
    // MockClient) still fail on time through `timeout`.
    final abort = Completer<void>();
    final http.Response response;
    try {
      response = await _send(url, abort.future).timeout(
        timeout,
        onTimeout: () {
          abort.complete();
          throw TimeoutException(null, timeout);
        },
      );
    } on TimeoutException {
      throw FeedException(
        RefreshFailure.serviceUnavailable,
        'no response after ${timeout.inSeconds} s',
      );
    } on http.ClientException catch (e) {
      // DNS failure, refused or dropped connection: the device is offline or
      // cannot reach the server.
      throw FeedException(RefreshFailure.noConnection, e.message);
    } on TlsException catch (e) {
      // Not wrapped by package:http. Usually a captive portal or a wrong
      // device clock rather than the operator's server (Q-026).
      throw FeedException(RefreshFailure.noConnection, 'TLS: ${e.message}');
    }
    if (response.statusCode != 200) {
      throw FeedException(
        RefreshFailure.serviceUnavailable,
        'HTTP ${response.statusCode}',
        feedMoved: response.statusCode == 404,
      );
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  Future<http.Response> _send(Uri url, Future<void> abortTrigger) async {
    final request = http.AbortableRequest(
      'GET',
      url,
      abortTrigger: abortTrigger,
    )..headers['Accept'] = 'application/json';
    final streamed = await _http.send(request);
    // Redirects are followed by the platform client (the BiciMAD discovery
    // URL redirects twice, TF-007): the final URL must be HTTPS too
    // (NFR-SEC-02).
    if (streamed case http.BaseResponseWithUrl(:final url)
        when url.hasScheme && url.scheme != 'https') {
      throw FeedException(
        RefreshFailure.serviceUnavailable,
        'redirected to a non-HTTPS URL',
      );
    }
    return http.Response.fromStream(streamed);
  }

  T _parse<T>(String body, T Function(Object? json) parse) {
    try {
      return parse(jsonDecode(body));
    } on FormatException catch (e) {
      throw FeedException(
        RefreshFailure.serviceUnavailable,
        e.message,
        feedMoved: true,
      );
    } on GbfsFormatException catch (e) {
      throw FeedException(
        RefreshFailure.serviceUnavailable,
        e.message,
        feedMoved: true,
      );
    }
  }
}
