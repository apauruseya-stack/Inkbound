import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/lnreader/novel_cloudflare.dart';

void main() {
  tearDown(() => NovelCloudflare.clear());

  group('NovelCloudflare block states', () {
    test('needsSolve sets pendingUrl and clears properly', () {
      NovelCloudflare.needsSolve('https://www.webnovel.com/stories/novel');
      expect(
        NovelCloudflare.pendingUrl,
        'https://www.webnovel.com/stories/novel',
      );
      expect(NovelCloudflare.blockKind, NovelBlockKind.cloudflare);
      expect(NovelCloudflare.isGeoBlocked, isFalse);

      NovelCloudflare.clear();
      expect(NovelCloudflare.pendingUrl, isNull);
      expect(NovelCloudflare.blockKind, isNull);
    });

    test('needsGeoBlock records geo block without setting Cloudflare solver URL', () {
      NovelCloudflare.needsGeoBlock('https://blocked.example/popular');
      expect(NovelCloudflare.pendingUrl, isNull);
      expect(NovelCloudflare.isGeoBlocked, isTrue);
      expect(NovelCloudflare.blockedUrl, 'https://blocked.example/popular');
    });

    test('needsNetworkNote records network block when nothing else is set', () {
      NovelCloudflare.needsNetworkNote('https://timeout.example/popular');
      expect(NovelCloudflare.pendingUrl, isNull);
      expect(NovelCloudflare.isNetworkBlocked, isTrue);
      expect(NovelCloudflare.blockedUrl, 'https://timeout.example/popular');
    });
  });

  group('isGeoBlockedResponse', () {
    test('recognizes HTTP 451 and Cloudflare Error 1009/1020', () {
      expect(NovelCloudflare.isGeoBlockedResponse(451, 'Legal block'), isTrue);
      expect(
        NovelCloudflare.isGeoBlockedResponse(
          403,
          '<html><body>Cloudflare Error 1009 - The owner of this website has banned the country or region</body></html>',
        ),
        isTrue,
      );
      expect(
        NovelCloudflare.isGeoBlockedResponse(
          403,
          '<html><body>Sorry, you have been blocked - Cloudflare Ray ID</body></html>',
        ),
        isTrue,
      );
      expect(
        NovelCloudflare.isGeoBlockedResponse(403, 'Just a moment...'),
        isFalse,
      );
    });
  });

  group('rewriteUrlWithOverrides', () {
    test('rewrites matching host including www difference and Referer/Origin', () {
      final res = NovelCloudflare.rewriteUrlWithOverrides(
        url: 'https://www.novelfull.com/latest-release-novel?page=2',
        headers: {
          'Referer': 'https://novelfull.com/',
          'Origin': 'https://www.novelfull.com',
          'Accept': 'text/html',
        },
        entries: const [
          (site: 'https://novelfull.com', overrideUrl: 'https://novelfull.live'),
          (site: 'https://other.example', overrideUrl: 'https://other.live'),
        ],
      );

      expect(res.url, 'https://novelfull.live/latest-release-novel?page=2');
      expect(res.headers['Referer'], 'https://novelfull.live/');
      expect(res.headers['Origin'], 'https://novelfull.live');
      expect(res.headers['Accept'], 'text/html');
    });

    test('leaves unrelated URLs unchanged', () {
      final res = NovelCloudflare.rewriteUrlWithOverrides(
        url: 'https://api.example.org/list',
        headers: const {'Accept': 'application/json'},
        entries: const [
          (site: 'https://novelfull.com', overrideUrl: 'https://novelfull.live'),
        ],
      );

      expect(res.url, 'https://api.example.org/list');
      expect(res.headers, {'Accept': 'application/json'});
    });
  });
}
