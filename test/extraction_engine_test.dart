import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/extraction/domain_extractor.dart';
import 'package:domainextractor/core/extraction/url_extractor.dart';
import 'package:domainextractor/core/extraction/url_match.dart';

void main() {
  group('UrlExtractor', () {
    final UrlExtractor extractor = UrlExtractor();

    test('extracts http and https URLs', () {
      final List<String> urls = extractor.extract(
        'Visit http://example.com and https://secure.example.org/path',
      );
      expect(urls, contains('http://example.com'));
      expect(urls, contains('https://secure.example.org/path'));
    });

    test('extracts URLs with ports, query, and fragments', () {
      final List<String> urls = extractor.extract(
        'https://example.com:8080/api?q=1&x=2#section',
      );
      expect(urls, contains('https://example.com:8080/api?q=1&x=2#section'));
    });

    test('trims trailing punctuation', () {
      final List<String> urls = extractor.extract(
        'See (https://example.com). And https://foo.com, then done.',
      );
      expect(urls, contains('https://example.com'));
      expect(urls, contains('https://foo.com'));
      expect(urls.any((String u) => u.endsWith(')')), isFalse);
      expect(urls.any((String u) => u.endsWith(',')), isFalse);
    });

    test('does not extract malformed strings', () {
      final List<String> urls = extractor.extract('nothing to see here');
      expect(urls, isEmpty);
    });

    test('reports exact host offsets', () {
      const String text = 'x https://sub.example.com:8080/path y';
      final List<UrlMatch> matches = extractor.extractWithSpans(text);
      expect(matches, hasLength(1));

      final UrlMatch m = matches.first;
      expect(m.value, 'https://sub.example.com:8080/path');
      expect(m.host, 'sub.example.com');
      expect(text.substring(m.start, m.end), m.value);
      expect(text.substring(m.hostStart, m.hostEnd), 'sub.example.com');
    });

    test('reports host offsets for userinfo and IPv6 URLs', () {
      const String text =
          'https://user:pass@example.com/path and http://[::1]:8080/x';
      final List<UrlMatch> matches = extractor.extractWithSpans(text);
      expect(matches, hasLength(2));

      expect(matches[0].host, 'example.com');
      expect(matches[0].value, 'https://user:pass@example.com/path');
      expect(matches[1].host, '[::1]');
    });

    // ---- IPv6 bracket handling regression tests A–D ----

    test('A: IPv6 URL without path preserves closing bracket', () {
      const String text = 'https://[::1]';
      final List<UrlMatch> matches = extractor.extractWithSpans(text);
      expect(matches, hasLength(1));

      final UrlMatch m = matches.first;
      expect(m.value, 'https://[::1]');
      expect(m.host, '[::1]');
      expect(text.substring(m.start, m.end), 'https://[::1]');
      expect(text.substring(m.hostStart, m.hostEnd), '[::1]');
      // Accessing host must not throw.
      expect(m.host, isA<String>());
    });

    test('B: IPv6 URL with port preserves URL and host (port excluded)', () {
      const String text = 'https://[2001:db8::1]:8080';
      final List<UrlMatch> matches = extractor.extractWithSpans(text);
      expect(matches, hasLength(1));

      final UrlMatch m = matches.first;
      expect(m.value, 'https://[2001:db8::1]:8080');
      expect(m.host, '[2001:db8::1]');
      expect(text.substring(m.hostStart, m.hostEnd), '[2001:db8::1]');
    });

    test('C: IPv6 URL with path preserves URL and host offsets', () {
      const String text = 'https://[2001:db8::1]:8080/api';
      final List<UrlMatch> matches = extractor.extractWithSpans(text);
      expect(matches, hasLength(1));

      final UrlMatch m = matches.first;
      expect(m.value, 'https://[2001:db8::1]:8080/api');
      expect(m.host, '[2001:db8::1]');
      expect(text.substring(m.start, m.end), 'https://[2001:db8::1]:8080/api');
      expect(text.substring(m.hostStart, m.hostEnd), '[2001:db8::1]');
    });

    test('D: IPv6 URL surrounded by punctuation trims surrounding chars', () {
      const String text = 'Visit (https://[::1]).';
      final List<UrlMatch> matches = extractor.extractWithSpans(text);
      expect(matches, hasLength(1));

      final UrlMatch m = matches.first;
      expect(m.value, 'https://[::1]');
      expect(m.host, '[::1]');
    });
  });

  group('DomainExtractor', () {
    final DomainExtractor extractor = DomainExtractor();
    final UrlExtractor urlExtractor = UrlExtractor();

    test('extracts simple and multi-label domains', () {
      final List<String> domains = extractor.extract(
        'example.com and sub.example.com and example.co.uk',
      );
      expect(domains, contains('example.com'));
      expect(domains, contains('sub.example.com'));
      expect(domains, contains('example.co.uk'));
    });

    test('does not extract email addresses', () {
      final List<String> domains = extractor.extract(
        'contact us at joe@example.com',
      );
      expect(domains, isNot(contains('example.com')));
    });

    test('does not extract IP addresses', () {
      final List<String> domains = extractor.extract('server at 192.168.1.1');
      expect(domains, isEmpty);
    });

    test('does not extract ordinary words', () {
      final List<String> domains = extractor.extract(
        'this is a sentence. period',
      );
      expect(domains, isEmpty);
    });

    // ---- Required regression tests A–E ----

    test('A: preserves standalone domain that also appears in a URL', () {
      const String text =
          'https://example.com/path\n\nVisit example.com for more information.';
      final List<UrlMatch> urlMatches = urlExtractor.extractWithSpans(text);
      final List<String> domains = extractor.extract(
        text,
        excludedUrlMatches: urlMatches,
      );
      expect(
        urlMatches.map((UrlMatch m) => m.value),
        contains('https://example.com/path'),
      );
      expect(domains, contains('example.com'));
    });

    test('B: query-param domain not wrongly excluded; standalone preserved', () {
      const String text =
          'Redirect to https://site.org/?next=example.com and learn at example.com';
      final List<UrlMatch> urlMatches = urlExtractor.extractWithSpans(text);
      final List<String> domains = extractor.extract(
        text,
        excludedUrlMatches: urlMatches,
      );
      // The URL host 'site.org' must not be emitted as a bare domain.
      expect(domains, isNot(contains('site.org')));
      // The standalone 'example.com' is preserved.
      expect(domains, contains('example.com'));
    });

    test('C: subdomain URL host not emitted as a bare domain', () {
      const String text = 'See https://sub.example.com/path here.';
      final List<UrlMatch> urlMatches = urlExtractor.extractWithSpans(text);
      final List<String> domains = extractor.extract(
        text,
        excludedUrlMatches: urlMatches,
      );
      expect(domains, isNot(contains('sub.example.com')));
      expect(domains, isNot(contains('example.com')));
    });

    test('D: userinfo and port do not break hostname identification', () {
      const String text = 'https://user:password@example.com:8080/path';
      final List<UrlMatch> urlMatches = urlExtractor.extractWithSpans(text);
      final List<String> domains = extractor.extract(
        text,
        excludedUrlMatches: urlMatches,
      );
      expect(urlMatches.first.host, 'example.com');
      expect(domains, isNot(contains('example.com')));
      expect(domains, isEmpty);
    });

    test(
      'E: two URLs with different hosts excluded at their own positions',
      () {
        const String text =
            'https://alpha.com/a and https://beta.com/b (visit alpha.com)';
        final List<UrlMatch> urlMatches = urlExtractor.extractWithSpans(text);
        final List<String> domains = extractor.extract(
          text,
          excludedUrlMatches: urlMatches,
        );
        expect(
          urlMatches.map((UrlMatch m) => m.host),
          containsAll(<String>['alpha.com', 'beta.com']),
        );
        // In-URL hosts are excluded; the standalone 'alpha.com' at the end is kept.
        expect(domains, contains('alpha.com'));
        expect(domains, isNot(contains('beta.com')));
      },
    );
  });
}
