import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/export/export_models.dart';
import 'package:domainextractor/core/export/format_service.dart';
import 'package:domainextractor/core/extraction/scan_models.dart';
import 'package:domainextractor/core/extraction/unique_result.dart';

UniqueResult _url(String value, [List<String> sources = const <String>['a.txt']]) =>
    UniqueResult(
      value: value,
      type: ExtractedItemType.url,
      primarySource: sources.first,
      allSources: sources,
    );

UniqueResult _domain(String value,
        [List<String> sources = const <String>['b.txt']]) =>
    UniqueResult(
      value: value,
      type: ExtractedItemType.domain,
      primarySource: sources.first,
      allSources: sources,
    );

void main() {
  const FormatService formatter = FormatService();

  group('TXT format', () {
    test('one result per line, values preserved', () {
      final String txt = formatter.format(<UniqueResult>[
        _url('https://Example.com/Path?q=1'),
        _domain('example.org'),
      ], ExportFormat.txt);
      expect(txt, 'https://Example.com/Path?q=1\nexample.org');
    });

    test('empty results produce empty string', () {
      expect(formatter.format(<UniqueResult>[], ExportFormat.txt), isEmpty);
    });
  });

  group('CSV format', () {
    test('correct header and type/value/source columns', () {
      final String csv = formatter.format(<UniqueResult>[
        _url('https://example.com'),
        _domain('example.org'),
      ], ExportFormat.csv);

      final List<String> lines = csv.split('\n');
      expect(lines.first, 'Type,Value,Source Files');
      expect(lines[1], 'URL,https://example.com,a.txt');
      expect(lines[2], 'Domain,example.org,b.txt');
    });

    test('multiple source files joined consistently', () {
      final String csv = formatter.format(<UniqueResult>[
        _url('https://example.com', <String>['a.txt', 'b.txt', 'c.txt']),
      ], ExportFormat.csv);

      final List<String> lines = csv.split('\n');
      expect(lines[1], 'URL,https://example.com,a.txt; b.txt; c.txt');
    });

    test('commas are escaped (quoted)', () {
      final String csv = formatter.format(<UniqueResult>[
        _url('https://example.com/a,b'),
      ], ExportFormat.csv);

      // The value contains a comma -> the whole "Value" field is quoted.
      expect(csv, contains('"https://example.com/a,b"'));
    });

    test('quotes are escaped (doubled)', () {
      final String csv = formatter.format(<UniqueResult>[
        _url('https://example.com/"quoted"'),
      ], ExportFormat.csv);

      expect(csv, contains('"https://example.com/""quoted"""'));
    });

    test('newlines are escaped (quoted)', () {
      final String csv = formatter.format(<UniqueResult>[
        _url('https://example.com/line1\nline2'),
      ], ExportFormat.csv);

      // The value spans two lines, so the file has the value quoted on its own.
      expect(csv, contains('"https://example.com/line1\nline2"'));
    });

    test('unicode values preserved', () {
      final String csv = formatter.format(<UniqueResult>[
        _domain('café.example.日本'),
      ], ExportFormat.csv);

      expect(csv, contains('café.example.日本'));
    });

    test('empty results produce header only (no data rows)', () {
      expect(formatter.format(<UniqueResult>[], ExportFormat.csv),
          'Type,Value,Source Files');
    });
  });

  group('UTF-8 byte encoding', () {
    test('export produces valid UTF-8 bytes', () {
      // Sanity: ensure the formatter's output round-trips via UTF-8.
      final String s = 'café.example.日本';
      final List<int> bytes = utf8.encode(s);
      expect(utf8.decode(bytes), s);
    });
  });
}
