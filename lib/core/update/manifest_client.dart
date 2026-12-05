import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'update_manifest.dart';

/// Fetches the public `update.json` manifest and downloads the APK.
///
/// Uses GitHub Raw (not the rate-limited REST API). Every fetch is a fresh,
/// cache-busted request (no in-memory or CDN reuse) so an explicit "Check for
/// updates" always reflects the latest published manifest.
class ManifestClient {
  /// Request timeout for manifest fetches.
  final Duration timeout;

  ManifestClient({
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// The public manifest URL (GitHub Raw, main branch).
  static const String manifestUrl =
      'https://raw.githubusercontent.com/SangPyi1001/DomainExtrasctor/main/update.json';

  /// Fetches and parses the manifest with cache-busting and a timeout.
  ///
  /// Adds a `cb` query parameter plus `no-cache`/`no-store` request headers to
  /// reduce the chance of receiving a CDN-cached copy (GitHub Raw's Fastly CDN
  /// otherwise caches for ~5 minutes). This is a best-effort freshness hint;
  /// it does NOT guarantee the CDN returns a non-cached response.
  /// Throws [UpdateException] on network/timeout/HTTP/parse errors.
  Future<UpdateManifest> fetch() async {
    final Uri uri = Uri.parse(manifestUrl).replace(
      queryParameters: <String, String>{
        'cb': DateTime.now().millisecondsSinceEpoch.toString(),
      },
    );

    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
      'Cache-Control': 'no-cache, no-store, max-age=0',
      'Pragma': 'no-cache',
    };

    final http.Response resp;
    try {
      resp = await _client.get(uri, headers: headers).timeout(timeout);
    } on UpdateException {
      rethrow;
    } catch (_) {
      throw const UpdateException(
        'Could not reach the update server. Check your connection.',
      );
    }

    if (kDebugMode) {
      debugPrint('OTA manifest fetch: HTTP ${resp.statusCode}');
    }

    if (resp.statusCode == 404) {
      throw const UpdateException('No update manifest is published yet.');
    }
    if (resp.statusCode != 200) {
      throw UpdateException(
        'Update server returned HTTP ${resp.statusCode}. Try again later.',
      );
    }

    return UpdateManifest.parse(resp.body);
  }

  /// Downloads [url] (the APK) reporting progress via [onProgress] (0.0..1.0).
  Future<List<int>> download(
    String url, {
    void Function(double progress)? onProgress,
  }) async {
    final http.Request request = http.Request('GET', Uri.parse(url));
    final http.StreamedResponse streamed;
    try {
      streamed = await _client.send(request);
    } catch (_) {
      throw const UpdateException('Download failed: network error.');
    }

    if (streamed.statusCode != 200) {
      throw UpdateException('Download failed: HTTP ${streamed.statusCode}.');
    }

    final int? total = streamed.contentLength;
    final List<int> bytes = <int>[];
    int received = 0;
    await for (final List<int> chunk in streamed.stream) {
      bytes.addAll(chunk);
      received += chunk.length;
      if (total != null && total > 0 && onProgress != null) {
        onProgress(received / total);
      }
    }
    if (onProgress != null) onProgress(1.0);

    if (bytes.isEmpty) {
      throw const UpdateException('Downloaded APK is empty.');
    }
    return bytes;
  }
}
