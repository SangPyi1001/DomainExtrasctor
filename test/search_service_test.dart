import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/extraction/search_service.dart';
import 'package:domainextractor/core/extraction/unique_result.dart';
import 'package:domainextractor/core/extraction/scan_models.dart';

UniqueResult _url(String value) => UniqueResult(
  value: value,
  type: ExtractedItemType.url,
  primarySource: 'a.txt',
  allSources: <String>['a.txt'],
);

UniqueResult _domain(String value) => UniqueResult(
  value: value,
  type: ExtractedItemType.domain,
  primarySource: 'a.txt',
  allSources: <String>['a.txt'],
);

void main() {
  const SearchService search = SearchService();

  final List<UniqueResult> results = <UniqueResult>[
    _url('https://example.com/path'),
    _url('https://other.org'),
    _domain('example.com'),
    _domain('api.example.co.uk'),
  ];

  group('SearchService', () {
    test('finds matching URLs', () {
      final List<UniqueResult> found = search.search(
        results,
        'example.com/path',
      );
      expect(found, hasLength(1));
      expect(found.first.value, 'https://example.com/path');
    });

    test('finds matching domains', () {
      final List<UniqueResult> found = search.search(results, 'api.example');
      expect(found, hasLength(1));
      expect(found.first.value, 'api.example.co.uk');
    });

    test('is case-insensitive', () {
      final List<UniqueResult> found = search.search(results, 'EXAMPLE.COM');
      expect(
        found.map((UniqueResult r) => r.value),
        containsAll(<String>['https://example.com/path', 'example.com']),
      );
    });

    test('trims whitespace from query', () {
      final List<UniqueResult> found = search.search(
        results,
        '  example.com  ',
      );
      expect(found, isNotEmpty);
    });

    test('returns empty when no matches', () {
      final List<UniqueResult> found = search.search(results, 'zzz-nothing');
      expect(found, isEmpty);
    });

    test('clearing search (blank query) restores all results', () {
      final List<UniqueResult> found = search.search(results, '   ');
      expect(found, hasLength(results.length));
    });
  });
}
