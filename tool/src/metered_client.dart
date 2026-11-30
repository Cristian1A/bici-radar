/// An `http.Client` over `dart:io` that records every request: final URL,
/// redirects, status, time, selected headers and bytes on the wire versus
/// decoded. Used by `tool/gbfs_smoke.dart` to measure the app's real traffic.
///
/// It asks for gzip and decompresses itself (the default `dart:io` client
/// does the same, but hides the compressed size).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:http/http.dart' as http;

class RequestRecord {
  RequestRecord({
    required this.url,
    required this.finalUrl,
    required this.redirects,
    required this.status,
    required this.wireBytes,
    required this.decodedBytes,
    required this.elapsed,
    required this.headers,
  });

  final Uri url;
  final Uri finalUrl;
  final int redirects;
  final int status;
  final int wireBytes;
  final int decodedBytes;
  final Duration elapsed;

  /// Only the headers relevant to caching and compression.
  final Map<String, String> headers;

  Map<String, Object?> toJson() => {
    'url': '$url',
    'final_url': '$finalUrl',
    'redirects': redirects,
    'status': status,
    'wire_bytes': wireBytes,
    'decoded_bytes': decodedBytes,
    'ms': elapsed.inMilliseconds,
    'headers': headers,
  };
}

const recordedHeaders = [
  'content-type',
  'content-encoding',
  'cache-control',
  'etag',
  'last-modified',
  'age',
  'expires',
];

class MeteredClient extends http.BaseClient {
  MeteredClient({HttpClient? inner})
    : _io = (inner ?? HttpClient())..autoUncompress = false;

  final HttpClient _io;
  final List<RequestRecord> records = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    try {
      return await _send(request);
    } on SocketException catch (e) {
      // Same contract as package:http's IOClient, so GbfsClient classifies
      // the failure as in the app ("No connection").
      throw http.ClientException(e.message, request.url);
    } on HttpException catch (e) {
      throw http.ClientException(e.message, request.url);
    }
  }

  Future<http.StreamedResponse> _send(http.BaseRequest request) async {
    final watch = Stopwatch()..start();
    final ioRequest = await _io.openUrl(request.method, request.url);
    request.headers.forEach(ioRequest.headers.set);
    ioRequest.headers.set(HttpHeaders.acceptEncodingHeader, 'gzip');
    if (request case http.Abortable(:final abortTrigger?)) {
      unawaited(abortTrigger.then((_) => ioRequest.abort()));
    }
    final response = await ioRequest.close();
    final raw = await response.fold<BytesBuilder>(
      BytesBuilder(copy: false),
      (b, chunk) => b..add(chunk),
    );
    final wire = raw.length;
    final gzipped = response.headers.value('content-encoding') == 'gzip';
    final body = gzipped ? gzip.decode(raw.takeBytes()) : raw.takeBytes();
    final finalUrl = response.redirects.isEmpty
        ? request.url
        : response.redirects.last.location;
    records.add(
      RequestRecord(
        url: request.url,
        finalUrl: finalUrl,
        redirects: response.redirects.length,
        status: response.statusCode,
        wireBytes: wire,
        decodedBytes: body.length,
        elapsed: watch.elapsed,
        headers: {
          for (final h in recordedHeaders) h: ?response.headers.value(h),
        },
      ),
    );
    return _Response(
      http.ByteStream.fromBytes(body),
      response.statusCode,
      url: finalUrl,
      request: request,
      headers: {'content-type': ?response.headers.value('content-type')},
    );
  }

  @override
  void close() => _io.close(force: true);
}

class _Response extends http.StreamedResponse
    implements http.BaseResponseWithUrl {
  _Response(
    super.stream,
    super.statusCode, {
    required this.url,
    super.request,
    super.headers,
  });

  @override
  final Uri url;
}
