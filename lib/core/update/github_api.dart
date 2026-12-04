import 'dart:convert';

import 'package:http/http.dart' as http;

/// A single release asset from the GitHub Releases API.
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.size,
  });

  final String name;
  final String downloadUrl;
  final int size;
}

/// The parsed "latest release" from the GitHub Releases API.
class ReleaseInfo {
  const ReleaseInfo({
    required this.tagName,
    required this.name,
    required this.body,
    required this.publishedAt,
    required this.assets,
  });

  final String tagName;
  final String name;
  final String body;
  final DateTime? publishedAt;
  final List<ReleaseAsset> assets;

  /// The APK asset (`.apk`), or null if none exists.
  ReleaseAsset? get apkAsset {
    for (final ReleaseAsset a in assets) {
      if (a.name.toLowerCase().endsWith('.apk')) return a;
    }
    return null;
  }

  /// The checksums asset (`.txt` / `checksums`), or null.
  ReleaseAsset? get checksumAsset {
    for (final ReleaseAsset a in assets) {
      final String n = a.name.toLowerCase();
      if (n.contains('checksum') ||
          n.endsWith('.sha256') ||
          n.endsWith('.txt')) {
        return a;
      }
    }
    return null;
  }
}

/// Thin client for the public GitHub Releases REST API.
class GitHubApi {
  // Allow injecting a transport for testing.
  GitHubApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _apiBase =
      'https://api.github.com/repos/SangPyi1001/DomainExtrasctor';

  /// Fetches the latest **non-draft, non-prerelease** published release.
  ///
  /// Returns `null` when there is no published release or the API returns 404.
  Future<ReleaseInfo?> latestRelease() async {
    final Uri uri = Uri.parse('$_apiBase/releases/latest');
    final http.Response resp = await _client.get(uri);

    if (resp.statusCode == 404) return null;
    if (resp.statusCode != 200) {
      throw UpdateException('GitHub API error: HTTP ${resp.statusCode}');
    }

    final Map<String, dynamic> json =
        jsonDecode(resp.body) as Map<String, dynamic>;

    final bool draft = json['draft'] == true;
    final bool prerelease = json['prerelease'] == true;
    if (draft || prerelease) return null;

    final List<dynamic> assetList =
        (json['assets'] as List<dynamic>?) ?? const <dynamic>[];
    final List<ReleaseAsset> assets = assetList
        .map(
          (dynamic a) => ReleaseAsset(
            name: (a['name'] as String?) ?? '',
            downloadUrl: (a['browser_download_url'] as String?) ?? '',
            size: (a['size'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList(growable: false);

    return ReleaseInfo(
      tagName: (json['tag_name'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      publishedAt: json['published_at'] != null
          ? DateTime.tryParse(json['published_at'] as String)
          : null,
      assets: assets,
    );
  }

  /// Downloads bytes from [url], reporting progress via [onProgress] (0.0..1.0).
  Future<List<int>> download(
    String url, {
    void Function(double progress)? onProgress,
  }) async {
    final http.Request request = http.Request('GET', Uri.parse(url));
    final http.StreamedResponse streamed = await _client.send(request);
    if (streamed.statusCode != 200) {
      throw UpdateException('Download failed: HTTP ${streamed.statusCode}');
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
    return bytes;
  }
}

/// A user-facing update failure.
class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}
