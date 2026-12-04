import 'package:flutter/foundation.dart';

import '../../core/extraction/scan_models.dart';
import '../../core/extraction/unique_result.dart';

/// Shared holder for the results of the most recent scan.
///
/// Keeps the de-duplicated [UniqueResult] set plus scan metadata so the Home
/// and Results screens can both react to new scan data without a
/// state-management package. Follows the same [ChangeNotifier] pattern as
/// [ScanSourceController].
class ResultsController extends ChangeNotifier {
  List<UniqueResult> _results = <UniqueResult>[];
  int _filesScanned = 0;
  List<ScanIssue> _issues = <ScanIssue>[];

  /// The de-duplicated unique results (URLs and domains).
  List<UniqueResult> get results => List<UniqueResult>.unmodifiable(_results);

  /// The number of files successfully read during the last scan.
  int get filesScanned => _filesScanned;

  /// Non-fatal issues encountered during the last scan.
  List<ScanIssue> get issues => List<ScanIssue>.unmodifiable(_issues);

  /// Whether any results are currently present.
  bool get hasResults => _results.isNotEmpty;

  /// Convenience counts over the unique set.
  int get urlCount => _results.where((UniqueResult r) => r.isUrl).length;
  int get domainCount => _results.where((UniqueResult r) => r.isDomain).length;
  int get totalCount => _results.length;

  /// Replaces the current results with [results] and related metadata.
  void update({
    required List<UniqueResult> results,
    required int filesScanned,
    required List<ScanIssue> issues,
  }) {
    _results = List<UniqueResult>.of(results);
    _filesScanned = filesScanned;
    _issues = List<ScanIssue>.of(issues);
    notifyListeners();
  }

  /// Clears all results and metadata.
  void clear() {
    _results = <UniqueResult>[];
    _filesScanned = 0;
    _issues = <ScanIssue>[];
    notifyListeners();
  }
}
