import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:watch_app/core/provider/cs_dns.dart';

/// Live on-device verification for in-app DoH (`CsDns`) and Android Conscrypt
/// compatibility with [DpiBypassSocketFactory] / [FragmentingSocket] in
/// `NovelHttp.kt`.
Future<void> main() async {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const novelHttp = MethodChannel('zangetsu/novel_http');

  tearDown(() async {
    await CsDns.set(CsDns.off);
  });

  testWidgets('CsDns persists choice and NovelHttp completes TLS via DpiBypassSocketFactory', (
    tester,
  ) async {
    await CsDns.set(CsDns.cloudflare);
    expect(await CsDns.get(), CsDns.cloudflare);

    final res = await novelHttp.invokeMapMethod<String, dynamic>('request', {
      'url': 'https://example.com/',
      'method': 'GET',
      'headers': const <String, String>{},
      'body': null,
      'forceDpiBypass': true,
    });

    expect(res, isNotNull);
    expect(res!['status'], 200);
    expect(res['body'] as String, contains('Example Domain'));
    expect(res['geoBlocked'], isFalse);
  });

  testWidgets('Webnovel request succeeds through Cloudflare DoH + DPI bypass', (
    tester,
  ) async {
    await CsDns.set(CsDns.cloudflare);

    final res = await novelHttp.invokeMapMethod<String, dynamic>('request', {
      'url': 'https://www.webnovel.com/stories/novel?orderBy=1&pageIndex=1',
      'method': 'GET',
      'headers': const <String, String>{
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      },
      'body': null,
      'forceDpiBypass': true,
    });

    expect(res, isNotNull);
    expect(res!['status'], 200);
    expect((res['body'] as String).length, greaterThan(1000));
  });
}
