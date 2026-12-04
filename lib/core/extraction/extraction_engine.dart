import 'package:path/path.dart' as p;

import '../models/scan_source.dart';
import 'domain_extractor.dart';
import 'extraction_result.dart';
import 'file_reader.dart';
import 'scan_models.dart';
import 'source_discovery.dart';
import 'url_extractor.dart';
import 'url_match.dart';

/// The domain/URL extraction engine.
///
/// Orchestrates the full pipeline while keeping each concern independent:
///   1. [SourceDiscovery] — resolve selected files/folders into concrete files.
///   2. [FileReader]      — read each file safely.
///   3. [UrlExtractor]    — extract HTTP/HTTPS URLs.
///   4. [DomainExtractor] — extract bare domains (excluding URL hosts).
///
/// This class is independent of Flutter UI and can be unit-tested in isolation.
class ExtractionEngine {
  ExtractionEngine({
    SourceDiscovery? discovery,
    FileReader? reader,
    UrlExtractor? urlExtractor,
    DomainExtractor? domainExtractor,
  }) : _discovery = discovery ?? const SourceDiscovery(),
       _reader = reader ?? const FileReader(),
       _urlExtractor = urlExtractor ?? UrlExtractor(),
       _domainExtractor = domainExtractor ?? DomainExtractor();

  final SourceDiscovery _discovery;
  final FileReader _reader;
  final UrlExtractor _urlExtractor;
  final DomainExtractor _domainExtractor;

  /// Extracts URLs and domains from [sources].
  ///
  /// Returns an [ExtractionResult] with raw (non-deduplicated) items and any
  /// issues. Files/folders that cannot be accessed are reported as issues
  /// rather than crashing the whole run.
  Future<ExtractionResult> extract(List<ScanSource> sources) async {
    final List<ExtractedItem> items = <ExtractedItem>[];
    final List<ScanIssue> issues = <ScanIssue>[];
    int filesScanned = 0;

    // 1. Discover the concrete list of files.
    final DiscoveryResult discovery = await _discovery.discover(sources);
    issues.addAll(discovery.issues);

    // 2. Process each discovered file.
    for (final String path in discovery.paths) {
      final ReadResult? read = await _reader.read(path);
      if (read == null || read.content == null) {
        issues.addAll(read?.issues ?? const <ScanIssue>[]);
        continue;
      }

      final String content = read.content!;
      if (read.issues.isNotEmpty) {
        issues.addAll(read.issues);
      }

      filesScanned++;

      // 3. Extract URLs first (with exact hostname spans).
      final List<UrlMatch> urlMatches = _urlExtractor.extractWithSpans(content);
      for (final UrlMatch match in urlMatches) {
        items.add(
          ExtractedItem(
            value: match.value,
            type: ExtractedItemType.url,
            sourceFile: p.basename(path),
          ),
        );
      }

      // 4. Extract bare domains, excluding only the hostname span of each URL.
      final List<String> domains = _domainExtractor.extract(
        content,
        excludedUrlMatches: urlMatches,
      );
      for (final String domain in domains) {
        items.add(
          ExtractedItem(
            value: domain,
            type: ExtractedItemType.domain,
            sourceFile: p.basename(path),
          ),
        );
      }
    }

    return ExtractionResult(
      items: items,
      issues: issues,
      filesScanned: filesScanned,
    );
  }
}
