import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/extraction/extraction_engine.dart';
import 'package:domainextractor/core/extraction/extraction_result.dart';
import 'package:domainextractor/core/extraction/scan_models.dart';
import 'package:domainextractor/core/models/scan_source.dart';

void main() {
  late Directory tempDir;
  late ExtractionEngine engine;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('domain_extractor_test');
    engine = ExtractionEngine();
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  File writeFile(String name, String content) {
    final File f = File('${tempDir.path}${Platform.pathSeparator}$name');
    f.writeAsStringSync(content);
    return f;
  }

  test('extracts URLs and domains from a selected file', () async {
    final File f = writeFile(
      'sample.txt',
      'Check https://example.com/page and also example.org\n'
          'plus http://foo.co.uk:8080/x?y=z',
    );

    final ExtractionResult result = await engine.extract(<ScanSource>[
      ScanSource(
        id: f.path,
        label: 'sample.txt',
        type: ScanSourceType.file,
        path: f.path,
      ),
    ]);

    expect(result.filesScanned, 1);
    expect(result.urlCount, 2);
    expect(result.domainCount, 1); // example.org (hosts inside URLs excluded)
    expect(
      result.items
          .where((ExtractedItem i) => i.type == ExtractedItemType.url)
          .map((ExtractedItem i) => i.value),
      containsAll(<String>[
        'https://example.com/page',
        'http://foo.co.uk:8080/x?y=z',
      ]),
    );
  });

  test('recursively discovers .txt and .py files in a folder', () async {
    final Directory sub = Directory(
      '${tempDir.path}${Platform.pathSeparator}sub',
    );
    sub.createSync();
    writeFile('a.txt', 'https://one.com');
    final File py = File('${sub.path}${Platform.pathSeparator}b.py');
    py.writeAsStringSync('https://two.org');
    // An unsupported file that must be ignored.
    writeFile('ignore.md', 'https://should-not-appear.com');

    final ExtractionResult result = await engine.extract(<ScanSource>[
      ScanSource(
        id: tempDir.path,
        label: tempDir.path.split(Platform.pathSeparator).last,
        type: ScanSourceType.folder,
        path: tempDir.path,
      ),
    ]);

    expect(result.filesScanned, 2);
    expect(result.urlCount, 2);
    expect(
      result.items.map((ExtractedItem i) => i.value),
      isNot(contains('https://should-not-appear.com')),
    );
  });

  test(
    'does not process the same file twice across file and folder selection',
    () async {
      final File f = writeFile('a.txt', 'https://dup.com');

      final ExtractionResult result = await engine.extract(<ScanSource>[
        ScanSource(
          id: f.path,
          label: 'a.txt',
          type: ScanSourceType.file,
          path: f.path,
        ),
        ScanSource(
          id: tempDir.path,
          label: tempDir.path.split(Platform.pathSeparator).last,
          type: ScanSourceType.folder,
          path: tempDir.path,
        ),
      ]);

      // Only one file exists; it must be read once.
      expect(result.filesScanned, 1);
      expect(result.urlCount, 1);
    },
  );

  test(
    'reports an issue for an inaccessible folder without crashing',
    () async {
      final String missing =
          '${tempDir.path}${Platform.pathSeparator}does_not_exist';

      final ExtractionResult result = await engine.extract(<ScanSource>[
        ScanSource(
          id: missing,
          label: 'does_not_exist',
          type: ScanSourceType.folder,
          path: missing,
        ),
      ]);

      expect(result.filesScanned, 0);
      expect(result.issues, isNotEmpty);
    },
  );
}
