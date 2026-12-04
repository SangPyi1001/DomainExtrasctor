import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/export/export_models.dart';
import 'package:domainextractor/core/export/export_service.dart';
import 'package:domainextractor/core/extraction/scan_models.dart';
import 'package:domainextractor/core/extraction/unique_result.dart';

UniqueResult _url(String value) => UniqueResult(
  value: value,
  type: ExtractedItemType.url,
  primarySource: 'a.txt',
  allSources: <String>['a.txt'],
);

UniqueResult _domain(String value) => UniqueResult(
  value: value,
  type: ExtractedItemType.domain,
  primarySource: 'b.txt',
  allSources: <String>['b.txt'],
);

void main() {
  final List<UniqueResult> all = <UniqueResult>[
    _url('https://example.com'),
    _url('https://other.org'),
    _domain('example.com'),
    _domain('example.org'),
  ];

  group('ExportService scope resolution', () {
    test('visible uses the visible list', () {
      final ExportService svc = ExportService(share: _noop);
      final List<UniqueResult> visible = all
          .where((UniqueResult r) => r.isUrl)
          .toList();
      final List<UniqueResult> resolved = svc.resolveScope(
        all,
        visible,
        ExportScope.visible,
      );
      expect(resolved, hasLength(2));
    });

    test('all returns everything', () {
      final ExportService svc = ExportService(share: _noop);
      expect(
        svc.resolveScope(all, <UniqueResult>[], ExportScope.all),
        hasLength(4),
      );
    });

    test('urls returns URLs only', () {
      final ExportService svc = ExportService(share: _noop);
      final List<UniqueResult> urls = svc.resolveScope(
        all,
        <UniqueResult>[],
        ExportScope.urls,
      );
      expect(urls, hasLength(2));
      expect(urls.every((UniqueResult r) => r.isUrl), isTrue);
    });

    test('domains returns domains only', () {
      final ExportService svc = ExportService(share: _noop);
      final List<UniqueResult> domains = svc.resolveScope(
        all,
        <UniqueResult>[],
        ExportScope.domains,
      );
      expect(domains, hasLength(2));
      expect(domains.every((UniqueResult r) => r.isDomain), isTrue);
    });
  });

  group('ExportService file naming', () {
    test('builds timestamped txt filename', () {
      final ExportService svc = ExportService(share: _noop);
      final String name = svc.buildFileName(
        ExportFormat.txt,
        now: DateTime(2026, 1, 2, 3, 4, 5),
      );
      expect(name, 'domain_extractor_20260102_030405.txt');
    });

    test('builds csv filename', () {
      final ExportService svc = ExportService(share: _noop);
      final String name = svc.buildFileName(
        ExportFormat.csv,
        now: DateTime(2026, 12, 31, 23, 59, 59),
      );
      expect(name, 'domain_extractor_20261231_235959.csv');
    });
  });

  group('ExportService export', () {
    test('exports bytes and correct filename via share callback', () async {
      Uint8List? captured;
      String? capturedName;

      final ExportService svc = ExportService(
        share: (Uint8List bytes, String name) async {
          captured = bytes;
          capturedName = name;
        },
      );

      final bool ok = await svc.export(
        <UniqueResult>[_url('https://example.com')],
        ExportFormat.txt,
        now: DateTime(2026, 1, 2, 3, 4, 5),
      );

      expect(ok, isTrue);
      expect(capturedName, 'domain_extractor_20260102_030405.txt');
      expect(utf8.decode(captured!), 'https://example.com');
    });

    test('empty export returns false and does not share', () async {
      int shareCalls = 0;
      final ExportService svc = ExportService(
        share: (Uint8List bytes, String name) async {
          shareCalls++;
        },
      );

      final bool ok = await svc.export(<UniqueResult>[], ExportFormat.txt);
      expect(ok, isFalse);
      expect(shareCalls, 0);
    });

    test('export returns false when sharing fails', () async {
      final ExportService svc = ExportService(
        share: (Uint8List bytes, String name) async {
          throw Exception('share failed');
        },
      );

      final bool ok = await svc.export(<UniqueResult>[
        _url('https://example.com'),
      ], ExportFormat.txt);
      expect(ok, isFalse);
    });
  });
}

Future<void> _noop(Uint8List bytes, String name) async {}
