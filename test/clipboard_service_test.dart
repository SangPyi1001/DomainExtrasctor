import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/export/clipboard_service.dart';

/// In-memory clipboard writer for tests.
class _FakeClipboard implements ClipboardWriter {
  String? written;

  @override
  Future<void> writeText(String text) async {
    written = text;
  }
}

/// A clipboard writer that always throws, to verify failure handling.
class _FailingClipboard implements ClipboardWriter {
  @override
  Future<void> writeText(String text) async {
    throw Exception('clipboard unavailable');
  }
}

void main() {
  group('ClipboardService', () {
    test('copySingle writes exact value', () async {
      final _FakeClipboard clipboard = _FakeClipboard();
      final ClipboardService service =
          ClipboardService(writer: clipboard);

      final bool ok = await service.copySingle('https://Example.com/Path');

      expect(ok, isTrue);
      expect(clipboard.written, 'https://Example.com/Path');
    });

    test('copyAll writes one value per line in order', () async {
      final _FakeClipboard clipboard = _FakeClipboard();
      final ClipboardService service =
          ClipboardService(writer: clipboard);

      final bool ok = await service.copyAll(
          <String>['https://a.com', 'https://b.com', 'example.org']);

      expect(ok, isTrue);
      expect(clipboard.written, 'https://a.com\nhttps://b.com\nexample.org');
    });

    test('copyAll with empty list returns false and writes nothing', () async {
      final _FakeClipboard clipboard = _FakeClipboard();
      final ClipboardService service =
          ClipboardService(writer: clipboard);

      final bool ok = await service.copyAll(<String>[]);

      expect(ok, isFalse);
      expect(clipboard.written, isNull);
    });

    test('copySingle with empty value returns false', () async {
      final _FakeClipboard clipboard = _FakeClipboard();
      final ClipboardService service =
          ClipboardService(writer: clipboard);

      final bool ok = await service.copySingle('');

      expect(ok, isFalse);
      expect(clipboard.written, isNull);
    });

    test('copyAll returns false when the writer throws', () async {
      final ClipboardService service =
          ClipboardService(writer: _FailingClipboard());

      final bool ok = await service.copyAll(<String>['https://a.com']);

      expect(ok, isFalse);
    });

    test('copySingle returns false when the writer throws', () async {
      final ClipboardService service =
          ClipboardService(writer: _FailingClipboard());

      final bool ok = await service.copySingle('https://a.com');

      expect(ok, isFalse);
    });
  });
}
