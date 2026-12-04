import 'package:http/http.dart' as http;

import 'update_manifest.dart';

/// Fetches the public `update.json` manifest and downloads the APK.
///
/// Uses GitHub Raw (not the rate-limited REST API). Performs a conditional GET
/// with an in-memory ETag so repeated checks are cheap and avoid re-downloading
/// unchanged manifests.
class ManifestClient {
  ManifestClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// The public manifest URL (GitHub Raw, main branch).
  static const String manifestUrl =
      'https://raw.githubusercontent.com/SangPyi1001/DomainExtrasctor/main/update.json';

  String? _etag;
  UpdateManifest? _cached;

  /// Fetches and parses the manifest.
  ///
  /// Returns the cached value on HTTP 304, throws [UpdateException] on network
  /// or HTTP errors, malformed JSON, or invalid fields.
  Future<UpdateManifest> fetch() async {
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
      'If-None-Match': ?_etag,
    };

    final http.Response resp;
    try {
      resp = await _client.get(Uri.parse(manifestUrl), headers: headers);
    } catch (_) {
      throw const UpdateException(
        'Could not reach the update server. Check your connection.',
      );
    }

    if (resp.statusCode == 304 && _cached != null) {
      return _cached!;
    }
    if (resp.statusCode == 404) {
      throw const UpdateException('No update manifest is published yet.');
    }
    if (resp.statusCode != 200) {
      throw UpdateException(
        'Update server returned HTTP ${resp.statusCode}. Try again later.',
      );
    }

    _etag = resp.headers['etag'];
    final UpdateManifest manifest = UpdateManifest.parse(resp.body);
    _cached = manifest;
    return manifest;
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
