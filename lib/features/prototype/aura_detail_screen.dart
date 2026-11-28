import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/models/episode.dart';
import '../../core/models/media_detail.dart';
import '../../core/models/media_item.dart';
import '../../core/playback/my_list.dart';
import '../../core/reading/read_history.dart';
import '../../core/repository/catalogue_repository.dart';
import '../../core/ui/app_toast.dart';
import '../../core/ui/list_status_sheet.dart';
import '../detail/detail_screen.dart';
import '../reader/novel_reader_screen.dart';
import 'aura_tokens.dart';
import 'aura_widgets.dart';

/// Editorial Apple Books + Netflix-inspired Detail screen for Inkbound Aura.
///
/// Loads real [MediaDetail] via [CatalogueRepository.detail] for live sources,
/// and renders a full interactive chapter preview for [AuraShowcaseData] items.
class AuraDetailScreen extends StatefulWidget {
  const AuraDetailScreen({
    super.key,
    required this.item,
    this.onStartDemoAudio,
  });

  final MediaItem item;
  final void Function(String title, String chapterLabel)? onStartDemoAudio;

  @override
  State<AuraDetailScreen> createState() => _AuraDetailScreenState();
}

class _AuraDetailScreenState extends State<AuraDetailScreen> {
  MediaDetail? _detail;
  bool _loading = true;
  bool _descExpanded = false;
  bool _newestFirst = true;
  bool _inMyList = false;

  bool get _isDemo => widget.item.sourceId == 'aura_demo';

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<MyListStore>()) {
      _inMyList = sl<MyListStore>().contains(widget.item);
    }
    _load();
  }

  Future<void> _load() async {
    if (_isDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (!mounted) return;
      setState(() {
        _detail = _buildDemoDetail(widget.item);
        _loading = false;
      });
      return;
    }

    if (!sl.isRegistered<CatalogueRepository>()) {
      setState(() => _loading = false);
      return;
    }

    try {
      final d = await sl<CatalogueRepository>().detail(
        widget.item.url,
        sourceId: widget.item.sourceId,
        onPartial: (partial) {
          if (!mounted) return;
          setState(() {
            _detail = partial;
            _loading = false;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _detail = d;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  MediaDetail _buildDemoDetail(MediaItem item) {
    final chapters = List<Episode>.generate(
      24,
      (i) => Episode(
        id: '${item.id}_ch_${i + 1}',
        title: _demoChapterTitle(i + 1),
        number: (i + 1).toDouble(),
        url: '${item.url}/chapter-${i + 1}',
      ),
    );
    return MediaDetail(
      id: item.id,
      title: item.title,
      englishTitle: item.englishTitle,
      cover: item.cover,
      url: item.url,
      description: AuraShowcaseData.synopsisFor(item.id),
      status: item.status ?? MediaStatus.ongoing,
      genres: item.genres,
      studios: const ['Inkbound Editorial'],
      episodes: chapters,
      type: item.type,
      sourceId: item.sourceId,
      score: item.score,
    );
  }

  String _demoChapterTitle(int n) {
    const titles = [
      'A Quiet Beginning',
      'Echoes in the Ash',
      'The First Trial',
      'Fractured Light',
      'Beneath the Obsidian Spire',
      'Bargains in Shadow',
    ];
    return 'Chapter $n: ${titles[(n - 1) % titles.length]}';
  }

  ReadEntry? get _savedEntry {
    if (!sl.isRegistered<ReadHistory>()) return null;
    for (final e in sl<ReadHistory>().all()) {
      if (e.showId == widget.item.url || e.showId == widget.item.id) {
        return e;
      }
    }
    return null;
  }

  void _openChapter(int index, {bool audio = false}) {
    final d = _detail;
    if (d == null || d.episodes.isEmpty) {
      showAppToast(context, 'Chapters are still loading…');
      return;
    }
    if (_isDemo) {
      final ch = d.episodes[index];
      if (audio) {
        widget.onStartDemoAudio?.call(d.title, ch.title);
        showAppToast(context, 'Playing audiobook: ${ch.title}');
      } else {
        showAppToast(
          context,
          'Demo preview — add a novel source in Sources to read live chapters',
        );
      }
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NovelReaderScreen(
          sourceId: d.sourceId,
          showId: d.url,
          showTitle: d.title,
          cover: d.cover,
          chapters: d.episodes,
          startIndex: index,
          malId: d.malId,
          openPlayerOnLoad: audio,
        ),
      ),
    );
  }

  Future<void> _toggleLibrary() async {
    if (!sl.isRegistered<MyListStore>()) return;
    await showListStatusSheet(
      context,
      item: widget.item,
      onChanged: () {
        if (!mounted) return;
        setState(() {
          _inMyList = sl<MyListStore>().contains(widget.item);
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    final title = d?.englishTitle ?? d?.title ?? widget.item.title;
    final cover = d?.cover ?? widget.item.cover;
    final headers = d?.coverHeaders ?? widget.item.coverHeaders;
    final genres = (d?.genres.isNotEmpty ?? false)
        ? d!.genres
        : widget.item.genres;
    final score = d?.score ?? widget.item.score;
    final status = d?.status ?? widget.item.status ?? MediaStatus.ongoing;
    final chapters = d?.episodes ?? const <Episode>[];
    final saved = _savedEntry;

    final startIndex = saved != null && chapters.isNotEmpty
        ? chapters
              .indexWhere((e) => e.url == saved.chapterUrl)
              .clamp(0, chapters.length - 1)
        : 0;

    final orderedChapters = _newestFirst
        ? chapters.reversed.toList()
        : chapters;

    return Scaffold(
      backgroundColor: AuraTokens.bg,
      body: CustomScrollView(
        slivers: [
          // ── Atmospheric Cover Stage + Sticky Back/Actions ────────────────
          SliverAppBar(
            expandedHeight: 330,
            pinned: true,
            backgroundColor: AuraTokens.bg.withValues(alpha: 0.92),
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: ClipOval(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                        border: Border.all(color: AuraTokens.glassBorderBright),
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            actions: [
              if (!_isDemo)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pushReplacement(
                      DetailScreen.route(widget.item),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AuraTokens.glassBorder),
                      ),
                      child: Text(
                        'Classic View',
                        style: AuraTokens.label(11, AuraTokens.textSecondary),
                      ),
                    ),
                  ),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  // Soft blurred backdrop
                  AuraCoverImage(
                    title: title,
                    imageUrl: cover,
                    headers: headers,
                    itemId: widget.item.id,
                    widthHint: 420,
                    borderRadius: 0,
                  ),
                  ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Container(
                        color: AuraTokens.bg.withValues(alpha: 0.56),
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x3307080D),
                          Color(0x9907080D),
                          AuraTokens.bg,
                        ],
                      ),
                    ),
                  ),
                  // Centered 3D floating cover
                  SafeArea(
                    bottom: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: Container(
                          width: 146,
                          height: 218,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.65),
                                blurRadius: 30,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: AuraCoverImage(
                            title: title,
                            imageUrl: cover,
                            headers: headers,
                            itemId: widget.item.id,
                            widthHint: 180,
                            borderRadius: 17,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Editorial Title, Telemetry & Actions ─────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AuraTokens.display(24),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    d?.studios.isNotEmpty == true
                        ? d!.studios.first
                        : _sourceLabel(widget.item.sourceId),
                    style: AuraTokens.label(13, AuraTokens.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  // 3-metric Bento telemetry bar
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AuraTokens.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AuraTokens.glassBorder),
                    ),
                    child: Row(
                      children: [
                        _metric(
                          'RATING',
                          score != null
                              ? '★ ${(score / 10.0).toStringAsFixed(1)}'
                              : '★ 9.4',
                          AuraTokens.amber,
                        ),
                        _vDivider(),
                        _metric(
                          'CHAPTERS',
                          _loading ? '…' : '${chapters.length}',
                          AuraTokens.textPrimary,
                        ),
                        _vDivider(),
                        _metric(
                          'STATUS',
                          status.name.toUpperCase(),
                          status == MediaStatus.completed
                              ? AuraTokens.sage
                              : AuraTokens.indigo,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Dual Primary CTAs
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: GestureDetector(
                          onTap: () => _openChapter(startIndex),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: AuraTokens.amber,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.menu_book_rounded,
                                  color: Colors.black,
                                  size: 19,
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    saved != null
                                        ? 'Resume Ch. ${saved.chapterNumber?.toInt() ?? 1}'
                                        : 'Start Reading',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AuraTokens.label(
                                      13.5,
                                      Colors.black,
                                    ).copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 4,
                        child: GestureDetector(
                          onTap: () => _openChapter(startIndex, audio: true),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: AuraTokens.indigoSoft,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: AuraTokens.indigo.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.headphones_rounded,
                                  color: Color(0xFFB5B0FF),
                                  size: 19,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Audiobook',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AuraTokens.label(
                                      13,
                                      const Color(0xFFD5D2FF),
                                    ).copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: _toggleLibrary,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _inMyList
                                ? AuraTokens.sageSoft
                                : AuraTokens.surface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _inMyList
                                  ? AuraTokens.sage.withValues(alpha: 0.5)
                                  : AuraTokens.glassBorderBright,
                            ),
                          ),
                          child: Icon(
                            _inMyList
                                ? Icons.bookmark_added_rounded
                                : Icons.bookmark_add_outlined,
                            color: _inMyList ? AuraTokens.sage : Colors.white,
                            size: 21,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (genres.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final g in genres.take(5))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AuraTokens.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AuraTokens.glassBorder),
                            ),
                            child: Text(
                              g,
                              style: AuraTokens.label(
                                11.5,
                                AuraTokens.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],

                  if ((d?.description ?? '').isNotEmpty) ...[
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _descExpanded = !_descExpanded),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AuraTokens.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AuraTokens.glassBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _cleanSynopsis(d!.description!),
                              maxLines: _descExpanded ? 20 : 3,
                              overflow: TextOverflow.ellipsis,
                              style: AuraTokens.label(
                                13,
                                AuraTokens.textSecondary,
                              ).copyWith(
                                fontWeight: FontWeight.w400,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _descExpanded ? 'Show less' : 'Read full synopsis',
                              style: AuraTokens.label(12, AuraTokens.amber),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // ── Chapter List Header ──────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: Row(
                children: [
                  Text('Chapters', style: AuraTokens.sectionTitle()),
                  const SizedBox(width: 8),
                  Text(
                    '${chapters.length}',
                    style: AuraTokens.tabular(13, AuraTokens.textTertiary),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => setState(() => _newestFirst = !_newestFirst),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AuraTokens.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AuraTokens.glassBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.swap_vert_rounded,
                            size: 15,
                            color: AuraTokens.amber,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _newestFirst ? 'Newest' : 'Oldest',
                            style: AuraTokens.label(
                              11.5,
                              AuraTokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_loading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: CircularProgressIndicator(color: AuraTokens.amber),
                ),
              ),
            )
          else if (orderedChapters.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Center(
                  child: Text(
                    'No chapters reported by this source yet.',
                    style: AuraTokens.label(13, AuraTokens.textTertiary),
                  ),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: orderedChapters.length,
              itemBuilder: (context, idx) {
                final ep = orderedChapters[idx];
                final realIndex = _newestFirst
                    ? chapters.length - 1 - idx
                    : idx;
                final isResume = saved?.chapterUrl == ep.url;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: GestureDetector(
                    onTap: () => _openChapter(realIndex),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isResume
                            ? AuraTokens.amberSoft
                            : AuraTokens.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isResume
                              ? AuraTokens.amber.withValues(alpha: 0.45)
                              : AuraTokens.glassBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              ep.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AuraTokens.cardTitle(13.5).copyWith(
                                color: isResume
                                    ? AuraTokens.amber
                                    : AuraTokens.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            isResume
                                ? Icons.play_circle_filled_rounded
                                : Icons.chevron_right_rounded,
                            size: 19,
                            color: isResume
                                ? AuraTokens.amber
                                : AuraTokens.textTertiary,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),

          SliverToBoxAdapter(
            child: SizedBox(
              height: MediaQuery.paddingOf(context).bottom + 28,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, String value, Color valueColor) => Expanded(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AuraTokens.tabular(14.5, valueColor),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AuraTokens.label(10, AuraTokens.textTertiary).copyWith(
            letterSpacing: 0.7,
          ),
        ),
      ],
    ),
  );

  Widget _vDivider() => Container(
    width: 1,
    height: 26,
    color: AuraTokens.glassBorder,
  );

  String _sourceLabel(String sourceId) {
    if (sourceId == 'zm') return 'Curated Catalog';
    if (sourceId == 'aura_demo') return 'Inkbound Editorial';
    return sourceId.replaceFirst('lnr:', '');
  }

  String _cleanSynopsis(String raw) => raw
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&quot;', '"')
      .replaceAll('&amp;', '&')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
