import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/aniyomi/aniyomi_image_provider.dart';
import '../../core/mihon/mihon_image_provider.dart';
import '../../core/models/media_item.dart';
import '../../core/reading/tts/tts_state.dart';
import '../../core/ui/image_fade.dart';
import 'aura_tokens.dart';

/// Shared network/native/editorial-fallback cover renderer with decode-size
/// capping (`memCacheWidth`) so scrolling stays at 120fps.
class AuraCoverImage extends StatelessWidget {
  const AuraCoverImage({
    super.key,
    required this.title,
    this.imageUrl,
    this.headers,
    this.itemId,
    this.widthHint = 160,
    this.borderRadius = 14,
  });

  final String title;
  final String? imageUrl;
  final Map<String, String>? headers;
  final String? itemId;
  final double widthHint;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final memW = (widthHint * dpr).round().clamp(120, 900);
    final url = imageUrl;

    Widget content;
    final aniRaw = headers?['x-ani-src'];
    final mihonRaw = headers?['x-mihon-src'];
    final aniId = aniRaw != null ? int.tryParse(aniRaw) : null;
    final mihonId = mihonRaw != null ? int.tryParse(mihonRaw) : null;

    if (url == null || url.isEmpty) {
      content = _EditorialFallbackCover(title: title, itemId: itemId);
    } else if (aniId != null || mihonId != null) {
      content = Image(
        image: ResizeImage(
          aniId != null ? AniyomiImage(aniId, url) : MihonImage(mihonId!, url),
          width: memW,
        ),
        fit: BoxFit.cover,
        frameBuilder: imageFadeIn,
        errorBuilder: (_, _, _) =>
            _EditorialFallbackCover(title: title, itemId: itemId),
      );
    } else {
      content = CachedNetworkImage(
        imageUrl: url,
        httpHeaders: headers,
        memCacheWidth: memW,
        fit: BoxFit.cover,
        fadeInDuration: const Duration(milliseconds: 160),
        placeholder: (_, _) =>
            _EditorialFallbackCover(title: title, itemId: itemId),
        errorWidget: (_, _, _) =>
            _EditorialFallbackCover(title: title, itemId: itemId),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: content,
    );
  }
}

class _EditorialFallbackCover extends StatelessWidget {
  const _EditorialFallbackCover({required this.title, this.itemId});

  final String title;
  final String? itemId;

  @override
  Widget build(BuildContext context) {
    final palette =
        AuraShowcaseData.coverPalettes[itemId] ??
        _paletteFromTitle(title);
    // A quiet monogram instead of the title. The poster's caption already
    // names the book, so printing it inside the cover too read as a
    // duplicate — and made every cover-less title announced twice by
    // screen readers.
    final initial = _initialOf(title);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final monogram = (constraints.maxWidth * 0.42)
                .clamp(26.0, 92.0)
                .toDouble();
            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  right: -18,
                  top: -18,
                  child: Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 18,
                        height: 3,
                        decoration: BoxDecoration(
                          color: AuraTokens.amber.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Text(
                        initial,
                        maxLines: 1,
                        // Decorative: sized off the cover, not the OS font
                        // scale, so it can never outgrow the poster.
                        textScaler: TextScaler.noScaling,
                        style: AuraTokens.display(monogram).copyWith(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// First alphanumeric character of [title] — "The Trial…" still gets "T",
  /// and a title made only of punctuation degrades to "?" rather than a gap.
  static String _initialOf(String title) {
    for (final rune in title.trim().runes) {
      final char = String.fromCharCode(rune);
      if (RegExp('[A-Za-z0-9]').hasMatch(char)) return char.toUpperCase();
    }
    return '?';
  }

  static List<Color> _paletteFromTitle(String title) {
    final hash = title.codeUnits.fold<int>(0, (a, b) => a + b);
    const palettes = [
      [Color(0xFF232844), Color(0xFF0E1019)],
      [Color(0xFF3E1F2E), Color(0xFF130B12)],
      [Color(0xFF1A343D), Color(0xFF0A1317)],
      [Color(0xFF332619), Color(0xFF120D09)],
    ];
    return palettes[hash % palettes.length];
  }
}

/// Safe-area sticky frosted header — guarantees status bar icons (clock,
/// battery, signal) NEVER collide with scrolling book covers.
class AuraGlassHeader extends StatelessWidget {
  const AuraGlassHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.scrolled = false,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final bool scrolled;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    return RepaintBoundary(
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: scrolled ? 22 : 12,
            sigmaY: scrolled ? 22 : 12,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.fromLTRB(16, topPad + 8, 16, 10),
            decoration: BoxDecoration(
              color: AuraTokens.bg.withValues(alpha: scrolled ? 0.84 : 0.62),
              border: Border(
                bottom: BorderSide(
                  color: scrolled
                      ? AuraTokens.glassBorder
                      : Colors.white.withValues(alpha: 0.04),
                  width: 0.8,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AuraTokens.label(11, AuraTokens.amber),
                        ),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AuraTokens.display(22),
                      ),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular translucent icon pill used in the Aura sticky header.
class AuraHeaderIconButton extends StatelessWidget {
  const AuraHeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badgeDot = false,
    this.accent = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool badgeDot;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // 48dp touch target; the visible circle stays 38 so the header's
        // rhythm is unchanged. The slack on each side also supplies the gap
        // between neighbouring circles.
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent
                    ? AuraTokens.indigoSoft
                    : Colors.white.withValues(alpha: 0.07),
                shape: BoxShape.circle,
                border: Border.all(
                  color: accent
                      ? AuraTokens.indigo.withValues(alpha: 0.45)
                      : AuraTokens.glassBorder,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: accent ? AuraTokens.indigo : AuraTokens.textPrimary,
                  ),
                  if (badgeDot)
                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AuraTokens.amber,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Apple Books + Spotify "Jump Back In" Bento Card for the user's primary
/// active novel. Shows cover, chapter telemetry, progress rail, and dual
/// Read + Listen triggers.
class AuraNowReadingBento extends StatefulWidget {
  const AuraNowReadingBento({
    super.key,
    required this.title,
    required this.chapterLabel,
    required this.progress,
    required this.onContinue,
    required this.onListen,
    this.coverUrl,
    this.headers,
    this.itemId,
    this.subtitle,
  });

  final String title;
  final String chapterLabel;
  final double progress;
  final VoidCallback onContinue;
  final VoidCallback onListen;
  final String? coverUrl;
  final Map<String, String>? headers;
  final String? itemId;
  final String? subtitle;

  @override
  State<AuraNowReadingBento> createState() => _AuraNowReadingBentoState();
}

class _AuraNowReadingBentoState extends State<AuraNowReadingBento> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.progress.clamp(0.0, 1.0);
    final pct = (p * 100).round();

    return RepaintBoundary(
      child: GestureDetector(
        onTap: widget.onContinue,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF191D30), Color(0xFF10121D)],
              ),
              border: Border.all(color: AuraTokens.glassBorderBright),
              boxShadow: [
                BoxShadow(
                  color: AuraTokens.indigo.withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                // 3D book cover with subtle shadow
                Container(
                  width: 78,
                  height: 114,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: AuraCoverImage(
                    title: widget.title,
                    imageUrl: widget.coverUrl,
                    headers: widget.headers,
                    itemId: widget.itemId,
                    widthHint: 90,
                    borderRadius: 12,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AuraTokens.sage,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'NOW READING',
                            style: AuraTokens.label(10.5, AuraTokens.sage)
                                .copyWith(
                                  letterSpacing: 0.9,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const Spacer(),
                          Text(
                            '$pct%',
                            style: AuraTokens.tabular(12, AuraTokens.amber),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AuraTokens.cardTitle(16.5),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.subtitle != null
                            ? '${widget.chapterLabel} · ${widget.subtitle}'
                            : widget.chapterLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AuraTokens.label(12, AuraTokens.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: p > 0 ? p : 0.08,
                          minHeight: 4,
                          backgroundColor: Colors.white.withValues(alpha: 0.10),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AuraTokens.amber,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: widget.onContinue,
                              child: Container(
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(17),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.menu_book_rounded,
                                      size: 15,
                                      color: Colors.black,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Continue',
                                      style: AuraTokens.label(
                                        12.5,
                                        Colors.black,
                                      ).copyWith(fontWeight: FontWeight.w800),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: widget.onListen,
                            child: Container(
                              height: 34,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AuraTokens.indigoSoft,
                                borderRadius: BorderRadius.circular(17),
                                border: Border.all(
                                  color: AuraTokens.indigo.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.headphones_rounded,
                                    size: 15,
                                    color: Color(0xFFB5B0FF),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Listen',
                                    style: AuraTokens.label(
                                      12.5,
                                      const Color(0xFFD5D2FF),
                                    ).copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact editorial Hero Spotlight carousel — showcases up to 10 curated
/// spotlight titles (`#1 SPOTLIGHT` .. `#10 SPOTLIGHT`), auto-rotating cleanly
/// with tactile horizontal swipe, animated indicator pills, score, genres,
/// hook, and instant Read / Bookmark actions.
class AuraHeroSpotlight extends StatefulWidget {
  const AuraHeroSpotlight({
    super.key,
    MediaItem? item,
    List<MediaItem>? items,
    bool inList = false,
    bool Function(MediaItem item)? isItemInList,
    VoidCallback? onRead,
    void Function(MediaItem item)? onReadItem,
    VoidCallback? onToggleList,
    void Function(MediaItem item)? onToggleItem,
    this.synopsis,
    this.synopsisFor,
    this.loadSynopsis,
    this.autoPlayInterval = const Duration(seconds: 5),
  }) : assert(item != null || (items != null && items.length > 0)),
       _singleItem = item,
       _items = items,
       _inList = inList,
       _isItemInList = isItemInList,
       _onRead = onRead,
       _onReadItem = onReadItem,
       _onToggleList = onToggleList,
       _onToggleItem = onToggleItem;

  /// How many novels the hero rail pages through.
  static const int maxSpotlights = 10;

  final MediaItem? _singleItem;
  final List<MediaItem>? _items;
  final bool _inList;
  final bool Function(MediaItem item)? _isItemInList;
  final VoidCallback? _onRead;
  final void Function(MediaItem item)? _onReadItem;
  final VoidCallback? _onToggleList;
  final void Function(MediaItem item)? _onToggleItem;
  final String? synopsis;
  final String? Function(MediaItem item)? synopsisFor;
  final Future<String?> Function(MediaItem item)? loadSynopsis;
  final Duration autoPlayInterval;

  List<MediaItem> get resolvedItems {
    final list = _items ?? [_singleItem!];
    if (list.length <= maxSpotlights) return list;
    return list.take(maxSpotlights).toList(growable: false);
  }

  @override
  State<AuraHeroSpotlight> createState() => _AuraHeroSpotlightState();
}

class _AuraHeroSpotlightState extends State<AuraHeroSpotlight> {
  static const int _virtualBase = 100000;

  late PageController _pc;
  late List<MediaItem> _pages;
  int _index = 0;
  int _pageViewRevision = 0;
  Timer? _timer;
  final Map<String, Future<String?>> _synopsisFutures = {};

  int get _count => _pages.length;

  int get _realIndex => _count == 0 ? 0 : _index % _count;

  int get _startIndex =>
      _count == 0 ? 0 : _virtualBase - (_virtualBase % _count);

  static String _itemKey(MediaItem m) => '${m.sourceId}:${m.id}';

  static bool _sameItems(List<MediaItem> a, List<MediaItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].sourceId != b[i].sourceId) return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _pages = widget.resolvedItems;
    _index = _count > 1 ? _startIndex : 0;
    _pc = PageController(initialPage: _index);
    _startTimer();
  }

  @override
  void didUpdateWidget(AuraHeroSpotlight oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.resolvedItems;
    if (!_sameItems(_pages, next)) {
      final oldPc = _pc;
      _pages = next;
      _index = _count > 1 ? _startIndex : 0;
      _synopsisFutures.clear();
      _pageViewRevision++;
      _pc = PageController(initialPage: _index);
      WidgetsBinding.instance.addPostFrameCallback((_) => oldPc.dispose());
      _startTimer();
    } else if (oldWidget.autoPlayInterval != widget.autoPlayInterval) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    if (_count > 1 && widget.autoPlayInterval > Duration.zero) {
      _timer = Timer.periodic(widget.autoPlayInterval, (_) => _advance());
    }
  }

  void _advance() {
    if (!mounted || !_pc.hasClients || _count <= 1) return;
    _pc.nextPage(
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
    );
  }

  void _jumpToSlot(int slot) {
    if (!_pc.hasClients || _count <= 1) return;
    final currentSlot = _realIndex;
    if (slot == currentSlot) return;
    final delta = slot - currentSlot;
    final target = _index + delta;
    _pc.animateToPage(
      target,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
    _startTimer();
  }

  Future<String?>? _futureFor(MediaItem item) {
    final loader = widget.loadSynopsis;
    if (loader == null) return null;
    final existing = widget.synopsisFor?.call(item);
    if (existing != null && existing.trim().isNotEmpty) return null;
    return _synopsisFutures.putIfAbsent(_itemKey(item), () => loader(item));
  }

  @override
  Widget build(BuildContext context) {
    if (_count == 0) return const SizedBox.shrink();

    if (_count == 1) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _buildCard(context, _pages.first, 0),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 230,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is ScrollStartNotification && n.dragDetails != null) {
                _timer?.cancel();
              } else if (n is ScrollEndNotification) {
                _startTimer();
              }
              return true;
            },
            child: PageView.builder(
              key: ValueKey(_pageViewRevision),
              controller: _pc,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final slot = i % _count;
                final item = _pages[slot];
                return AnimatedBuilder(
                  animation: _pc,
                  builder: (context, child) {
                    var off = 0.0;
                    if (_pc.hasClients && _pc.position.haveDimensions) {
                      off = (_pc.page ?? _index.toDouble()) - i;
                    }
                    final dist = off.abs().clamp(0.0, 1.0);
                    final scale = (1.0 - dist * 0.04).clamp(0.96, 1.0);
                    final opacity = (1.0 - dist * 0.22).clamp(0.78, 1.0);
                    return Transform.scale(
                      scale: scale,
                      child: Opacity(opacity: opacity, child: child),
                    );
                  },
                  child: _buildCard(context, item, slot),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _count; i++)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _jumpToSlot(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 4,
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      width: i == _realIndex ? 22 : 6,
                      height: 5,
                      decoration: BoxDecoration(
                        color: i == _realIndex
                            ? AuraTokens.amber
                            : Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              Text(
                '${_realIndex + 1}/$_count',
                style: AuraTokens.tabular(10.5, AuraTokens.textTertiary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCard(BuildContext context, MediaItem item, int slot) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final score = item.score != null
        ? (item.score! / 10.0).toStringAsFixed(1)
        : '9.6';
    final genres = item.genres.isNotEmpty
        ? item.genres.take(2).join(' · ')
        : 'Featured Novel';
    final inList = widget._isItemInList?.call(item) ?? widget._inList;
    void onRead() => (widget._onReadItem ?? (_) => widget._onRead?.call())(item);
    void onToggleList() =>
        (widget._onToggleItem ?? (_) => widget._onToggleList?.call())(item);

    final syncSynopsis = widget.synopsisFor?.call(item) ?? widget.synopsis;
    final asyncFuture = _futureFor(item);

    Widget buildHook(String? resolvedSynopsis) {
      final candidate = (resolvedSynopsis != null &&
              resolvedSynopsis.trim().isNotEmpty)
          ? resolvedSynopsis
          : (syncSynopsis != null && syncSynopsis.trim().isNotEmpty)
          ? syncSynopsis
          : null;
      final hook = candidate ??
          (item.sourceId == 'aura_demo'
              ? AuraShowcaseData.synopsisFor(item.id)
              : 'Tap to explore chapters, bookmark progress, or launch studio audiobook narration.');
      return Text(
        hook,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AuraTokens.label(
          12,
          AuraTokens.textSecondary,
        ).copyWith(
          fontWeight: FontWeight.w400,
          height: 1.32,
        ),
      );
    }

    return GestureDetector(
      onTap: onRead,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 2, 16, 14),
        height: 214,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AuraTokens.glassBorderBright),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Blurred ambient background from cover
              AuraCoverImage(
                title: item.title,
                imageUrl: item.banner ?? item.cover,
                headers: item.coverHeaders,
                itemId: item.id,
                widthHint: 360,
                borderRadius: 0,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [Color(0x7507080D), Color(0xF5090B12)],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(narrow ? 12 : 16),
                child: Row(
                  children: [
                    // Editorial text + CTAs
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AuraTokens.amberSoft,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AuraTokens.amber.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 12,
                                        color: AuraTokens.amber,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          '#${slot + 1} SPOTLIGHT',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AuraTokens.label(
                                            10,
                                            AuraTokens.amber,
                                          ).copyWith(
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.6,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.star_rounded,
                                size: 14,
                                color: AuraTokens.amber,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                score,
                                style: AuraTokens.tabular(
                                  12,
                                  AuraTokens.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.englishTitle ?? item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AuraTokens.display(narrow ? 17 : 20),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            genres,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AuraTokens.label(
                              11.5,
                              AuraTokens.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: asyncFuture != null
                                ? FutureBuilder<String?>(
                                    future: asyncFuture,
                                    builder: (context, snap) =>
                                        buildHook(snap.data),
                                  )
                                : buildHook(null),
                          ),
                          Row(
                            children: [
                              Flexible(
                                child: GestureDetector(
                                  onTap: onRead,
                                  child: Container(
                                    height: 36,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: narrow ? 11 : 16,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AuraTokens.amber,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.play_arrow_rounded,
                                          size: 18,
                                          color: Colors.black,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            'Read Now',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AuraTokens.label(
                                              12.5,
                                              Colors.black,
                                            ).copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: onToggleList,
                                child: Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: inList
                                        ? AuraTokens.sageSoft
                                        : Colors.white.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: inList
                                          ? AuraTokens.sage.withValues(
                                              alpha: 0.5,
                                            )
                                          : AuraTokens.glassBorderBright,
                                    ),
                                  ),
                                  child: Icon(
                                    inList
                                        ? Icons.bookmark_added_rounded
                                        : Icons.bookmark_add_outlined,
                                    size: 18,
                                    color: inList
                                        ? AuraTokens.sage
                                        : AuraTokens.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: narrow ? 10 : 14),
                    // Floating 3D cover tile
                    Container(
                      width: narrow ? 88 : 108,
                      height: narrow ? 132 : 162,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.55),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: AuraCoverImage(
                        title: item.title,
                        imageUrl: item.cover,
                        headers: item.coverHeaders,
                        itemId: item.id,
                        widthHint: 120,
                        borderRadius: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Crisp section header with clean typography and subtle pill action.
class AuraSectionHeader extends StatelessWidget {
  const AuraSectionHeader({
    super.key,
    required this.title,
    this.badge,
    this.onSeeAll,
    this.leading,
  });

  final String title;
  final String? badge;
  final VoidCallback? onSeeAll;

  /// Optional identity mark before the title (a source's logo on Home rows).
  /// Decorative: the title already names what the row is, so it is excluded
  /// from the semantics tree rather than announced twice.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // A fixed 48dp row keeps the title's rhythm exactly as before, while
      // giving the "See all" pill a full-height touch target without making
      // the pill itself any bigger.
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  if (leading != null) ...[
                    ExcludeSemantics(child: leading!),
                    const SizedBox(width: 9),
                  ],
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AuraTokens.sectionTitle(),
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AuraTokens.amberSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badge!,
                        style: AuraTokens.label(10, AuraTokens.amber).copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onSeeAll != null) ...[
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSeeAll,
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AuraTokens.glassBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'See all',
                            style: AuraTokens.label(
                              11.5,
                              AuraTokens.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 15,
                            color: AuraTokens.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Clean 2:3 poster card — zero badge clutter, single optional star score,
/// subtle optical border, and crisp press feedback.
class AuraPosterCard extends StatefulWidget {
  const AuraPosterCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onLongPress,
    this.width = 122,
    this.showTitle = true,
  });

  final MediaItem item;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double width;
  final bool showTitle;

  @override
  State<AuraPosterCard> createState() => _AuraPosterCardState();
}

class _AuraPosterCardState extends State<AuraPosterCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final score = widget.item.score;
    final posterBox = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AuraTokens.glassBorderBright),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AuraCoverImage(
              title: widget.item.title,
              imageUrl: widget.item.cover,
              headers: widget.item.coverHeaders,
              itemId: widget.item.id,
              widthHint: widget.width,
              borderRadius: 14,
            ),
            if (score != null && score > 0)
              Positioned(
                top: 7,
                right: 7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 11,
                        color: AuraTokens.amber,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        (score / 10.0).toStringAsFixed(1),
                        style: AuraTokens.tabular(10.5, Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    // Slightly lighter than the section headings: the covers should carry the
    // page, not a wall of bold captions.
    final titleStyle = AuraTokens.cardTitle(
      12.5,
    ).copyWith(fontWeight: FontWeight.w600);
    // Always reserve two lines for the caption. Cards in a row share one fixed
    // height, so a title that wraps to two lines would otherwise eat a line
    // out of its own cover and leave it shorter than its neighbours' — the
    // row then reads as ragged posters instead of one even grid.
    final titleSlot =
        2 *
        MediaQuery.textScalerOf(context).scale(titleStyle.fontSize!) *
        (titleStyle.height ?? 1.2);

    return RepaintBoundary(
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: SizedBox(
            width: widget.width,
            child: widget.showTitle
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: posterBox),
                      const SizedBox(height: 7),
                      SizedBox(
                        height: titleSlot,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Text(
                            widget.item.englishTitle ?? widget.item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: titleStyle,
                          ),
                        ),
                      ),
                    ],
                  )
                : posterBox,
          ),
        ),
      ),
    );
  }
}

/// Netflix-style Top-10 editorial card: monumental outlined numeral tucked
/// cleanly behind a fixed-aspect poster with a soft cast shadow and locked
/// bottom baseline.
class AuraRankedCard extends StatelessWidget {
  const AuraRankedCard({
    super.key,
    required this.rank,
    required this.item,
    required this.onTap,
    this.onLongPress,
  });

  final int rank;
  final MediaItem item;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  static const double _posterWidth = 114;
  static const double _posterHeight = 166;

  @override
  Widget build(BuildContext context) {
    final isOne = rank == 1;
    final isDoubleDigit = rank >= 10;
    final leftGutter = isOne ? 30.0 : (isDoubleDigit ? 58.0 : 46.0);
    final overlap = isOne ? 28.0 : (isDoubleDigit ? 30.0 : 32.0);
    final totalWidth = leftGutter + _posterWidth;
    const fontSize = 122.0;
    final letterSpacing = isDoubleDigit ? -12.0 : -4.0;

    final numberStyleBase = TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: const ['Roboto', 'sans-serif'],
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      fontVariations: const [FontVariation.weight(900)],
      height: 0.78,
      letterSpacing: letterSpacing,
    );

    final strokeShader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFFEAEFF8),
        Color(0xFFA7B1C6),
        Color(0xFF5D657A),
      ],
      stops: [0.0, 0.56, 1.0],
    ).createShader(const Rect.fromLTWH(0, 0, 120, 110));

    Widget numeral = Stack(
      children: [
        Text(
          '$rank',
          maxLines: 1,
          softWrap: false,
          style: numberStyleBase.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = isDoubleDigit ? 4.8 : 4.2
              ..strokeJoin = StrokeJoin.round
              ..shader = strokeShader,
          ),
        ),
        Text(
          '$rank',
          maxLines: 1,
          softWrap: false,
          style: numberStyleBase.copyWith(
            color: AuraTokens.bg,
          ),
        ),
      ],
    );

    if (isDoubleDigit) {
      numeral = Transform.scale(
        scaleX: 0.78,
        scaleY: 1.0,
        alignment: Alignment.bottomRight,
        child: numeral,
      );
    }

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        width: totalWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: totalWidth,
              height: _posterHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: _posterWidth - overlap,
                    bottom: -2,
                    child: Semantics(
                      label: 'Rank $rank',
                      container: true,
                      excludeSemantics: true,
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: numeral,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: _posterWidth,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.9),
                            blurRadius: 16,
                            spreadRadius: 1,
                            offset: const Offset(-7, 2),
                          ),
                        ],
                      ),
                      child: AuraPosterCard(
                        item: item,
                        width: _posterWidth,
                        showTitle: false,
                        onTap: onTap,
                        onLongPress: onLongPress,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Flexible(
              fit: FlexFit.loose,
              child: Padding(
                padding: EdgeInsets.only(left: leftGutter),
                child: SizedBox(
                  width: _posterWidth,
                  child: Text(
                    item.englishTitle ?? item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AuraTokens.cardTitle(12.5),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Spotify/Apple Music-style floating mini audiobook player capsule above
/// the Liquid Glass navigation dock.
class AuraMiniAudioBar extends StatefulWidget {
  const AuraMiniAudioBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.progress,
    required this.playing,
    required this.onTogglePlay,
    required this.onNext,
    required this.onTap,
    required this.onClose,
    this.ttsStatus,
  });

  final String title;
  final String subtitle;
  final double progress;
  final bool playing;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onTap;
  final VoidCallback onClose;
  final TtsStatus? ttsStatus;

  @override
  State<AuraMiniAudioBar> createState() => _AuraMiniAudioBarState();
}

class _AuraMiniAudioBarState extends State<AuraMiniAudioBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _eqCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.playing) _eqCtrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant AuraMiniAudioBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_eqCtrl.isAnimating) {
      _eqCtrl.repeat(reverse: true);
    } else if (!widget.playing && _eqCtrl.isAnimating) {
      _eqCtrl.stop();
    }
  }

  @override
  void dispose() {
    _eqCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xD8151828),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AuraTokens.indigo.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                      child: Row(
                        children: [
                          // Equalizer / audiobook badge
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AuraTokens.indigoSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: AnimatedBuilder(
                              animation: _eqCtrl,
                              builder: (_, _) {
                                final v = _eqCtrl.value;
                                return Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    _eqBar(widget.playing ? 8 + 10 * v : 7),
                                    const SizedBox(width: 2.5),
                                    _eqBar(
                                      widget.playing
                                          ? 16 - 8 * math.sin(v * math.pi)
                                          : 12,
                                    ),
                                    const SizedBox(width: 2.5),
                                    _eqBar(widget.playing ? 18 - 10 * v : 9),
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AuraTokens.cardTitle(13),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  widget.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AuraTokens.label(
                                    11,
                                    AuraTokens.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: widget.onTogglePlay,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              widget.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          IconButton(
                            onPressed: widget.onNext,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.skip_next_rounded,
                              color: AuraTokens.textSecondary,
                              size: 22,
                            ),
                          ),
                          IconButton(
                            onPressed: widget.onClose,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AuraTokens.textTertiary,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                    LinearProgressIndicator(
                      value: widget.progress.clamp(0.0, 1.0),
                      minHeight: 2.5,
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AuraTokens.indigo,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _eqBar(double height) => Container(
    width: 3,
    height: height,
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFB5B0FF),
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

/// iOS 26 Liquid Glass inspired 4-tab floating navigation capsule.
class AuraLiquidDock extends StatelessWidget {
  const AuraLiquidDock({
    super.key,
    required this.activeIndex,
    required this.onSelect,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;

  static const _items = [
    (Icons.home_rounded, Icons.home_outlined, 'Home'),
    (Icons.bookmarks_rounded, Icons.bookmarks_outlined, 'Library'),
    (Icons.explore_rounded, Icons.explore_outlined, 'Discover'),
    (Icons.extension_rounded, Icons.extension_outlined, 'Sources'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, bottom + 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.50),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: AuraTokens.glassFill,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AuraTokens.glassBorderBright),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < _items.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 2,
                          ),
                          decoration: BoxDecoration(
                            color: activeIndex == i
                                ? AuraTokens.amberSoft
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                activeIndex == i ? _items[i].$1 : _items[i].$2,
                                size: 21,
                                color: activeIndex == i
                                    ? AuraTokens.amber
                                    : AuraTokens.textSecondary,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _items[i].$3,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: activeIndex == i
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: activeIndex == i
                                      ? AuraTokens.amber
                                      : AuraTokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
