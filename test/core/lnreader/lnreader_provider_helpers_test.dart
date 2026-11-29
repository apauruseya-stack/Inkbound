import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/lnreader/lnreader_provider.dart';

void main() {
  group('parseLnReaderGenres', () {
    test('extracts trimmed non-empty strings from a List', () {
      expect(
        parseLnReaderGenres([' Action ', '', 'Fantasy', 123, '  ']),
        ['Action', 'Fantasy'],
      );
    });

    test('splits comma-separated string genres like Webnovel returns', () {
      expect(
        parseLnReaderGenres('Fantasy, Action , , Adventure, '),
        ['Fantasy', 'Action', 'Adventure'],
      );
    });

    test('returns empty list for null or unsupported types', () {
      expect(parseLnReaderGenres(null), isEmpty);
      expect(parseLnReaderGenres(42), isEmpty);
      expect(parseLnReaderGenres(' , '), isEmpty);
    });
  });
}
