/// The aggregated outcome of a scan operation.
///
/// This model is intentionally lightweight for now and will be expanded in
/// later stages as the extraction engine is implemented.
class ScanResult {
  const ScanResult({
    this.filesScanned = 0,
    this.totalUrlsFound = 0,
    this.totalUniqueDomains = 0,
    this.totalDuplicatesRemoved = 0,
  });

  final int filesScanned;
  final int totalUrlsFound;
  final int totalUniqueDomains;
  final int totalDuplicatesRemoved;
}
