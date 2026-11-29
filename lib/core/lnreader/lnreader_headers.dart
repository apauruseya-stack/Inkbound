/// Browser-like default headers for LNReader plugin requests — mirrors
/// LNReader's own `makeInit` (`src/plugins/helpers/fetch.ts`).
///
/// Accept-Encoding is intentionally left out: `dart:io` and OkHttp already send
/// `gzip` and auto-decompress it, whereas declaring `deflate` here can hand
/// back a body `dart:io` won't decode.
const Map<String, String> lnreaderBrowserDefaultHeaders = {
  'User-Agent':
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
  'Accept': '*/*',
  'Accept-Language': 'en-US,en;q=0.9',
  'Sec-Fetch-Mode': 'cors',
  'Connection': 'keep-alive',
  'Cache-Control': 'max-age=0',
};

/// Merges [lnreaderBrowserDefaultHeaders] under [pluginHeaders] case-insensitively.
///
/// When [includeDefaultUserAgent] is `false` (used on Android before calling
/// native `NovelHttp`), the generic fallback `'User-Agent'` is omitted unless
/// [pluginHeaders] explicitly provides one. That lets `NovelHttp` supply the
/// device's real WebView User-Agent (matching BoringSSL TLS) for generic
/// requests while preserving a plugin's own explicit `User-Agent` (e.g.
/// WebNovel's desktop Windows Chrome UA, without which `www.webnovel.com`
/// redirects to `https://m.webnovel.com/category` and breaks scraping).
Map<String, String> mergeLnReaderHeaders(
  Map<dynamic, dynamic>? pluginHeaders, {
  bool includeDefaultUserAgent = true,
}) {
  final merged = <String, String>{};
  for (final entry in lnreaderBrowserDefaultHeaders.entries) {
    if (!includeDefaultUserAgent && entry.key.toLowerCase() == 'user-agent') {
      continue;
    }
    merged[entry.key] = entry.value;
  }

  if (pluginHeaders == null || pluginHeaders.isEmpty) {
    return merged;
  }

  for (final entry in pluginHeaders.entries) {
    final key = entry.key.toString();
    final lower = key.toLowerCase();
    final value = entry.value?.toString() ?? '';
    merged.removeWhere((existingKey, _) => existingKey.toLowerCase() == lower);
    merged[key] = value;
  }
  return merged;
}
