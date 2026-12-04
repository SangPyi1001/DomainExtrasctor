import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/extraction/dedup_service.dart';
import 'package:domainextractor/core/extraction/filter_service.dart';
import 'package:domainextractor/core/extraction/scan_models.dart';
import 'package:domainextractor/core/extraction/unique_result.dart';

ExtractedItem url(String value, [String source = 'a.txt']) => ExtractedItem(
  value: value,
  type: ExtractedItemType.url,
  sourceFile: source,
);

ExtractedItem domain(String value, [String source = 'a.txt']) => ExtractedItem(
  value: value,
  type: ExtractedItemType.domain,
  sourceFile: source,
);

void main() {
  const DedupService dedup = DedupService();

  group('URL deduplication', () {
    test('identical URLs are deduplicated', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://example.com'),
        url('https://example.com'),
      ]);
      expect(results, hasLength(1));
      expect(results.first.value, 'https://example.com');
    });

    test('scheme and hostname case differences are handled', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://example.com'),
        url('HTTPS://EXAMPLE.COM'),
        url('https://Example.com/path'),
      ]);
      // Two unique: the bare host and the /path variant.
      expect(results, hasLength(2));
    });

    test('default ports are normalized (http:80, https:443)', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://example.com'),
        url('https://example.com:443'),
        url('http://example.com'),
        url('http://example.com:80'),
      ]);
      expect(
        results,
        hasLength(2),
      ); // https pair collapses, http pair collapses
    });

    test('non-default ports remain distinct', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://example.com:8080'),
        url('https://example.com:9090'),
      ]);
      expect(results, hasLength(2));
    });

    test('different paths remain separate', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://example.com/a'),
        url('https://example.com/b'),
      ]);
      expect(results, hasLength(2));
    });

    test('different query parameters remain separate', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://example.com/?x=1'),
        url('https://example.com/?x=2'),
      ]);
      expect(results, hasLength(2));
    });

    test('different fragments remain separate', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://example.com/#one'),
        url('https://example.com/#two'),
      ]);
      expect(results, hasLength(2));
    });

    test('A: malformed URL does not crash the service', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('not a url'),
        url('https://'),
        url('://missing-scheme'),
      ]);
      expect(results, hasLength(3));
    });

    test('B: malformed URLs with different casing remain separate', () {
      // Because the fallback no longer lowercases, a path/query casing
      // difference in an unparseable value must not be merged.
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('NotAUrl/Path'),
        url('NotAUrl/path'),
      ]);
      expect(results, hasLength(2));
    });

    test('C: identical malformed URLs are still deduplicated', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('not a url'),
        url('not a url'),
      ]);
      expect(results, hasLength(1));
      expect(results.first.value, 'not a url');
    });
  });

  group('Domain deduplication', () {
    test('identical domains are deduplicated', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        domain('example.com'),
        domain('example.com'),
      ]);
      expect(results, hasLength(1));
    });

    test('domain case differences are handled', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        domain('Example.com'),
        domain('example.com'),
        domain('EXAMPLE.COM'),
      ]);
      expect(results, hasLength(1));
      expect(results.first.value, 'Example.com'); // first occurrence preserved
    });

    test('different subdomains remain separate', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        domain('sub.example.com'),
        domain('example.com'),
        domain('other.example.com'),
      ]);
      expect(results, hasLength(3));
    });

    test('different TLDs remain separate', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        domain('example.com'),
        domain('example.org'),
      ]);
      expect(results, hasLength(2));
    });
  });

  group('Type separation', () {
    test('URL and bare domain with same host remain separate', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://example.com'),
        domain('example.com'),
      ]);
      expect(results, hasLength(2));
      expect(results[0].type, ExtractedItemType.url);
      expect(results[1].type, ExtractedItemType.domain);
    });
  });

  group('Source tracking', () {
    test('duplicate items from different files preserve all sources', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://example.com', 'a.txt'),
        url('https://example.com', 'b.txt'),
        url('https://example.com', 'c.txt'),
      ]);
      expect(results, hasLength(1));
      expect(
        results.first.allSources,
        containsAll(<String>['a.txt', 'b.txt', 'c.txt']),
      );
      expect(results.first.primarySource, 'a.txt');
    });

    test('first occurrence is preserved and ordering deterministic', () {
      final List<UniqueResult> results = dedup.deduplicate(<ExtractedItem>[
        url('https://first.com'),
        url('https://second.com'),
        url('https://first.com'),
      ]);
      expect(results, hasLength(2));
      expect(results[0].value, 'https://first.com');
      expect(results[1].value, 'https://second.com');

      // Repeat to confirm deterministic ordering.
      final List<UniqueResult> again = dedup.deduplicate(<ExtractedItem>[
        url('https://first.com'),
        url('https://second.com'),
        url('https://first.com'),
      ]);
      expect(
        again.map((UniqueResult r) => r.value).toList(),
        results.map((UniqueResult r) => r.value).toList(),
      );
    });
  });

  group('FilterService', () {
    const FilterService filterService = FilterService();
    final List<UniqueResult> all = dedup.deduplicate(<ExtractedItem>[
      url('https://example.com'),
      url('https://example.org'),
      domain('example.com'),
      domain('example.org'),
    ]);

    test('All returns all unique results', () {
      expect(filterService.filter(all, ResultFilter.all), hasLength(4));
    });

    test('URLs returns URLs only', () {
      final List<UniqueResult> urls = filterService.filter(
        all,
        ResultFilter.urls,
      );
      expect(urls, hasLength(2));
      expect(urls.every((UniqueResult r) => r.isUrl), isTrue);
    });

    test('Domains returns domains only', () {
      final List<UniqueResult> domains = filterService.filter(
        all,
        ResultFilter.domains,
      );
      expect(domains, hasLength(2));
      expect(domains.every((UniqueResult r) => r.isDomain), isTrue);
    });

    test('filtering does not modify the original list', () {
      final int before = all.length;
      filterService.filter(all, ResultFilter.urls);
      filterService.filter(all, ResultFilter.domains);
      expect(all.length, before);
    });

    test('empty input returns empty output', () {
      expect(
        filterService.filter(const <UniqueResult>[], ResultFilter.all),
        isEmpty,
      );
    });
  });
}
