/// What stopped a novel source fetch from returning content.
enum NovelBlockKind { cloudflare, geoBlocked, networkBlocked }

/// Remembers why a novel source's last fetch failed or hit a block.
///
/// Why a latch rather than an exception: an LNReader plugin is JavaScript and
/// catches its own fetch failures, so a rejected request surfaces as an empty
/// result list — nothing propagates out of the runtime for the UI to catch.
///
/// The prompt this drives is not cosmetic. Solving mints a `cf_clearance` under
/// the device's real User-Agent, which NovelHttp's cookie jar then sends; a
/// fresh install has no such cookie and stays blocked without it (verified —
/// with the right UA but no cookie, the source still fails). Likewise, a region
/// ban (Cloudflare Error 1009/1020, HTTP 451) or ISP SNI/DNS block needs an
/// actionable hint (DNS / custom domain / VPN) instead of a silent empty list.
///
/// In-memory on purpose: a clearance is short-lived, and a stale flag would
/// nag about a site that has since started working.
class NovelCloudflare {
  NovelCloudflare._();

  static String? _pendingUrl;
  static String? _blockedUrl;
  static NovelBlockKind? _blockKind;

  /// The page to open in the solver, or null when nothing is waiting.
  static String? get pendingUrl => _pendingUrl;

  /// What kind of block hit the last novel fetch, if any.
  static NovelBlockKind? get blockKind => _blockKind;

  /// URL associated with a geo or network block (distinct from [pendingUrl]).
  static String? get blockedUrl => _blockedUrl;

  static bool get isGeoBlocked => _blockKind == NovelBlockKind.geoBlocked;

  static bool get isNetworkBlocked =>
      _blockKind == NovelBlockKind.networkBlocked;

  static void needsSolve(String url) {
    _pendingUrl = url;
    _blockedUrl = url;
    _blockKind = NovelBlockKind.cloudflare;
  }

  static void needsGeoBlock(String url) {
    if (_blockKind != NovelBlockKind.cloudflare) {
      _blockedUrl = url;
      _blockKind = NovelBlockKind.geoBlocked;
    }
  }

  static void needsNetworkNote(String url) {
    if (_blockKind == null) {
      _blockedUrl = url;
      _blockKind = NovelBlockKind.networkBlocked;
    }
  }

  static void clear() {
    _pendingUrl = null;
    _blockedUrl = null;
    _blockKind = null;
  }

  /// True when an HTTP status/body represents a permanent regional/IP block
  /// (HTTP 451 or Cloudflare Error 1009/1020) rather than a solvable challenge.
  static bool isGeoBlockedResponse(int status, String body) {
    if (status == 451) return true;
    if (status != 403) return false;
    final lower = body.toLowerCase();
    if (!lower.contains('cloudflare')) return false;
    return lower.contains('error 1009') ||
        lower.contains('error 1020') ||
        lower.contains('banned the country or region') ||
        lower.contains('sorry, you have been blocked') ||
        lower.contains('you are unable to access') ||
        (lower.contains('access denied') && lower.contains('cf-error-code'));
  }

  /// True when a Dio fallback response is a solvable Cloudflare challenge.
  static bool isCfChallengeResponse({
    required int status,
    required String body,
    String? cfMitigated,
  }) {
    if (isGeoBlockedResponse(status, body)) return false;
    if (status != 403 && status != 503) return false;
    if ((cfMitigated ?? '').toLowerCase().contains('challenge')) return true;
    final b = body.toLowerCase();
    return b.contains('just a moment') ||
        b.contains('challenge-platform') ||
        b.contains('cf-chl') ||
        b.contains('checking your browser') ||
        b.contains('enable javascript and cookies');
  }

  /// Rewrites [url] (and matching `Referer` / `Origin` headers) when any entry
  /// in [entries] shares the request host (ignoring leading `www.`) and has a
  /// user-configured [overrideUrl].
  static ({String url, Map<String, String> headers}) rewriteUrlWithOverrides({
    required String url,
    required Map<String, String> headers,
    required Iterable<({String site, String? overrideUrl})> entries,
  }) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return (url: url, headers: headers);
    }
    final reqHost = _stripWww(uri.host);
    for (final entry in entries) {
      final rawOverride = entry.overrideUrl?.trim();
      if (rawOverride == null || rawOverride.isEmpty) continue;
      final siteUri = Uri.tryParse(entry.site);
      final ovrUri = Uri.tryParse(rawOverride);
      if (siteUri == null ||
          siteUri.host.isEmpty ||
          ovrUri == null ||
          ovrUri.host.isEmpty) {
        continue;
      }
      final siteHost = _stripWww(siteUri.host);
      if (reqHost != siteHost) continue;

      final rewrittenUri = Uri(
        scheme: ovrUri.hasScheme ? ovrUri.scheme : uri.scheme,
        userInfo: uri.userInfo.isNotEmpty ? uri.userInfo : null,
        host: ovrUri.host,
        port: ovrUri.hasPort ? ovrUri.port : null,
        path: uri.path,
        query: uri.hasQuery ? uri.query : null,
        fragment: uri.hasFragment ? uri.fragment : null,
      );

      final updatedHeaders = Map<String, String>.from(headers);
      for (final key in updatedHeaders.keys.toList()) {
        final lowerKey = key.toLowerCase();
        if (lowerKey != 'referer' && lowerKey != 'origin') continue;
        final hUri = Uri.tryParse(updatedHeaders[key] ?? '');
        if (hUri != null &&
            hUri.host.isNotEmpty &&
            _stripWww(hUri.host) == siteHost) {
          final newHeaderUri = Uri(
            scheme: ovrUri.hasScheme ? ovrUri.scheme : hUri.scheme,
            host: ovrUri.host,
            port: ovrUri.hasPort ? ovrUri.port : null,
            path: lowerKey == 'origin' ? '' : hUri.path,
            query: hUri.hasQuery ? hUri.query : null,
          );
          updatedHeaders[key] = newHeaderUri.toString();
        }
      }
      return (url: rewrittenUri.toString(), headers: updatedHeaders);
    }
    return (url: url, headers: headers);
  }

  static String _stripWww(String host) {
    final lower = host.toLowerCase();
    return lower.startsWith('www.') ? lower.substring(4) : lower;
  }
}
