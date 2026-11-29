import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/lnreader/lnreader_headers.dart';

void main() {
  group('mergeLnReaderHeaders', () {
    test('includes fallback User-Agent when includeDefaultUserAgent is true', () {
      final merged = mergeLnReaderHeaders(
        const {'Referer': 'https://example.test/'},
        includeDefaultUserAgent: true,
      );

      expect(
        merged['User-Agent'],
        lnreaderBrowserDefaultHeaders['User-Agent'],
      );
      expect(merged['Referer'], 'https://example.test/');
      expect(merged['Accept'], '*/*');
    });

    test(
      'omits fallback User-Agent on Android when plugin does not specify one',
      () {
        final merged = mergeLnReaderHeaders(
          const {'Referer': 'https://m.webnovel.com/'},
          includeDefaultUserAgent: false,
        );

        expect(merged.containsKey('User-Agent'), isFalse);
        expect(merged['Referer'], 'https://m.webnovel.com/');
        expect(merged['Accept'], '*/*');
      },
    );

    test(
      'preserves WebNovel explicit Windows NT User-Agent even when fallback is omitted',
      () {
        const webnovelUa =
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
        final merged = mergeLnReaderHeaders(
          const {'User-Agent': webnovelUa},
          includeDefaultUserAgent: false,
        );

        expect(merged['User-Agent'], webnovelUa);
      },
    );

    test('overrides default headers case-insensitively without duplicates', () {
      final merged = mergeLnReaderHeaders(
        const {'user-agent': 'CustomAgent/1.0', 'accept': 'text/html'},
        includeDefaultUserAgent: true,
      );

      expect(merged['user-agent'], 'CustomAgent/1.0');
      expect(merged.containsKey('User-Agent'), isFalse);
      expect(merged['accept'], 'text/html');
      expect(merged.containsKey('Accept'), isFalse);
    });
  });
}
