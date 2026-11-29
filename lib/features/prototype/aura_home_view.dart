import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/di/injector.dart';
import '../../core/models/episode.dart';
import '../../core/models/home_section.dart';
import '../../core/models/media_detail.dart';
import '../../core/models/media_item.dart';
import '../../core/models/provider_info.dart';
import '../../core/playback/my_list.dart';
import '../../core/reading/read_history.dart';
import '../../core/state/active_source_cubit.dart';
import '../../core/ui/app_toast.dart';
import '../../core/ui/list_status_sheet.dart';
import '../../core/ui/source_switcher.dart';
import '../../core/zmode/zmode_prefs.dart';
import '../downloads/downloads_screen.dart';
import '../home/cubit/home_cubit.dart';
import '../home/see_all_screen.dart';
import '../reader/novel_reader_screen.dart';
import '../search/novel_global_search_screen.dart';
import '../settings/settings_screen.dart';
import '../sources/lnreader_sources_screen.dart';
import '../sources/zangetsu_sources_screen.dart';
import 'aura_detail_screen.dart';
import 'aura_tokens.dart';
import 'aura_widgets.dart';

/// Inkbound Aura Home — FAANG-grade editorial novel showcase & live feed.
///
/// Design fixes over the legacy Home:
/// - Safe-area sticky [AuraGlassHeader] so covers never crash under the clock.
/// - GPU-cheap ambient radial glow (no [BackdropFilter] inside the scroll).
/// - "Now Reading" Bento card with live [ReadHistory] progress & 1-tap Listen.
/// - Compact editorial [AuraHeroSpotlight] + deduplicated Top-10 ranked rail.
/// - Live filter chips (`For You`, `Top Rated`, `Fantasy`, `Action`,
///   `Completed`) that dynamically slice sections without redundant network hits.
class AuraHomeView extends StatefulWidget {
  const AuraHomeView({
    super.key,
    required this.onExitAura,
    this.onStartDemoAudio,
  });

  final VoidCallback onExitAura;
  final void Function(String title, String chapterLabel)? onStartDemoAudio;

  @override
  State<AuraHomeView> createState() => _AuraHomeViewState();
}

class _AuraHomeViewState extends State<AuraHomeView> {
  static const _filters = [
    'For You',
    'Top Rated',
    'Fantasy',
    'Action',
    'Completed',
  ];

  String _activeFilter = 'For You';
  bool _scrolled = false;
  final Set<String> _demoBookmarks = <String>{};

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<HomeCubit>()) {
      final cubit = sl<HomeCubit>();
      if (cubit.state.sections == null && !cubit.state.loading) {
        cubit.load();
      }
    }
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'GOOD MORNING';
    if (h < 17) return 'GOOD AFTERNOON';
    return 'GOOD EVENING';
  }

  void _openDetail(MediaItem item) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => AuraDetailScreen(
              item: item,
              onStartDemoAudio: widget.onStartDemoAudio,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  void _resumeEntry(ReadEntry e, {bool openAudio = false}) {
    final chapter = Episode(
      id: e.chapterId,
      title: e.chapterNumber != null
          ? 'Chapter ${e.chapterNumber!.toInt()}'
          : 'Chapter',
      number: e.chapterNumber,
      url: e.chapterUrl,
    );
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => NovelReaderScreen(
              sourceId: e.sourceId,
              showId: e.showId,
              showTitle: e.title,
              cover: e.cover,
              chapters: [chapter],
              startIndex: 0,
              resolveChapters: true,
              openPlayerOnLoad: openAudio,
              resumeNarration: true,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  bool _isInMyList(MediaItem item) {
    if (item.sourceId == 'aura_demo') {
      return _demoBookmarks.contains(item.id);
    }
    if (!sl.isRegistered<MyListStore>()) return false;
    return sl<MyListStore>().contains(item);
  }

  Future<void> _toggleBookmark(MediaItem item) async {
    if (item.sourceId == 'aura_demo') {
      setState(() {
        if (!_demoBookmarks.add(item.id)) {
          _demoBookmarks.remove(item.id);
        }
      });
      final added = _demoBookmarks.contains(item.id);
      showAppToast(
        context,
        added
            ? 'Saved "${item.title}" to Showcase Library'
            : 'Removed from Showcase Library',
      );
      return;
    }
    if (!sl.isRegistered<MyListStore>()) return;
    await showListStatusSheet(
      context,
      item: item,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  List<HomeSection> _effectiveSections(HomeState? homeState) {
    final raw = homeState?.sections;
    if (raw != null && raw.isNotEmpty) {
      return raw;
    }
    final demo = AuraShowcaseData.curatedNovels;
    return [
      HomeSection(title: 'Editor Picks · Dark Fantasy', items: demo),
      HomeSection(
        title: 'Completed Masterpieces',
        items: [demo[1], demo[3], demo[5], demo[0]],
      ),
      HomeSection(
        title: 'Progression & Strategy',
        items: [demo[0], demo[2], demo[4], demo[3]],
      ),
    ];
  }

  bool _matchesFilter(MediaItem item) {
    switch (_activeFilter) {
      case 'Top Rated':
        return (item.score ?? 85) >= 85;
      case 'Fantasy':
        return item.genres.isEmpty ||
            item.genres.any(
              (g) =>
                  g.toLowerCase().contains('fantasy') ||
                  g.toLowerCase().contains('magic') ||
                  g.toLowerCase().contains('isekai'),
            );
      case 'Action':
        return item.genres.isEmpty ||
            item.genres.any(
              (g) =>
                  g.toLowerCase().contains('action') ||
                  g.toLowerCase().contains('progression') ||
                  g.toLowerCase().contains('xianxia') ||
                  g.toLowerCase().contains('system'),
            );
      case 'Completed':
        return item.status == MediaStatus.completed;
      default:
        return true;
    }
  }

  List<HomeSection> _filteredSections(List<HomeSection> sections) {
    if (_activeFilter == 'For You') return sections;
    final out = <HomeSection>[];
    for (final s in sections) {
      final filtered = s.items.where(_matchesFilter).toList();
      if (_activeFilter == 'Top Rated') {
        filtered.sort((a, b) => (b.score ?? 0).compareTo(a.score ?? 0));
      }
      if (filtered.isNotEmpty) {
        out.add(HomeSection(title: s.title, items: filtered, more: s.more));
      }
    }
    return out.isNotEmpty ? out : sections;
  }

  List<MediaItem> _pickSpotlights(
    HomeState? state,
    List<HomeSection> sections,
  ) {
    final seen = <String>{};
    final out = <MediaItem>[];

    void collect(Iterable<MediaItem> source, {required bool filter}) {
      for (final item in source) {
        if (filter && !_matchesFilter(item)) continue;
        final key = item.title.trim().toLowerCase();
        if (seen.add(key)) {
          out.add(item);
          if (out.length >= AuraHeroSpotlight.maxSpotlights) return;
        }
      }
    }

    final heroes = state?.heroItems ?? const <MediaItem>[];
    collect(heroes, filter: true);
    if (out.length < AuraHeroSpotlight.maxSpotlights) {
      for (final s in sections) {
        if (out.length >= AuraHeroSpotlight.maxSpotlights) break;
        collect(s.items, filter: true);
      }
    }
    if (out.isEmpty) {
      collect(heroes, filter: false);
      if (out.length < AuraHeroSpotlight.maxSpotlights) {
        for (final s in sections) {
          if (out.length >= AuraHeroSpotlight.maxSpotlights) break;
          collect(s.items, filter: false);
        }
      }
    }
    if (out.isEmpty) {
      out.addAll(AuraShowcaseData.curatedNovels);
    }
    return out;
  }

  List<MediaItem> _pickTopRanked(
    HomeState? state,
    List<HomeSection> sections,
    MediaItem hero,
  ) {
    final seen = <String>{};
    final ranked = <MediaItem>[];
    final heroKey = hero.title.trim().toLowerCase();

    void collect(Iterable<MediaItem> source, {bool skipHero = true}) {
      for (final item in source) {
        final key = item.title.trim().toLowerCase();
        if (skipHero && key == heroKey) continue;
        if (seen.add(key)) {
          ranked.add(item);
          if (ranked.length >= 10) return;
        }
      }
    }

    if (state != null && state.heroItems.isNotEmpty) {
      collect(state.heroItems);
    }
    for (final s in sections) {
      if (ranked.length >= 10) break;
      collect(s.items);
    }
    // If catalogue is tiny (<3 items after skipping hero), allow hero too.
    if (ranked.length < 3) {
      collect([hero], skipHero: false);
    }
    return ranked;
  }

  /// Avoids repeating the hero item at slot #0 of a horizontal shelf.
  List<MediaItem> _dedupeRowItems(
    List<MediaItem> items,
    MediaItem hero,
  ) {
    if (items.length <= 2) return items;
    final heroKey = hero.title.trim().toLowerCase();
    final filtered = items
        .where((it) => it.title.trim().toLowerCase() != heroKey)
        .toList();
    return filtered.length >= 2 ? filtered : items;
  }

  ReadEntry? _latestNovelRead() {
    if (!sl.isRegistered<ReadHistory>() ||
        !Hive.isBoxOpen(ReadHistory.boxName)) {
      return null;
    }
    final recents = sl<ReadHistory>().recent(
      limit: 1,
      type: ProviderType.novel,
    );
    return recents.isNotEmpty ? recents.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final homeBody = sl.isRegistered<HomeCubit>()
        ? BlocBuilder<HomeCubit, HomeState>(
            bloc: sl<HomeCubit>(),
            builder: (context, homeState) => _buildContent(context, homeState),
          )
        : _buildContent(context, null);

    if (sl.isRegistered<ActiveSourceCubit>()) {
      return BlocListener<ActiveSourceCubit, String>(
        bloc: sl<ActiveSourceCubit>(),
        listenWhen: (prev, curr) => prev != curr,
        listener: (context, _) {
          if (sl.isRegistered<HomeCubit>()) {
            sl<HomeCubit>().load(reset: true);
          }
        },
        child: homeBody,
      );
    }
    return homeBody;
  }

  Widget _buildContent(BuildContext context, HomeState? homeState) {
    final rawSections = _effectiveSections(homeState);
    final sections = _filteredSections(rawSections);
    final spotlights = _pickSpotlights(homeState, sections);
    final hero = spotlights.first;
    final ranked = _pickTopRanked(homeState, sections, hero);
    final loadingLive =
        homeState != null &&
        homeState.loading &&
        (homeState.sections == null || homeState.sections!.isEmpty);
    final hasLiveData =
        homeState?.sections != null && homeState!.sections!.isNotEmpty;

    return Stack(
      children: [
        // ── GPU-Cheap Radial Ambient Glow ──────────────────────────────────
        Positioned(
          top: -80,
          left: -40,
          right: -40,
          height: 360,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.45),
                  radius: 0.95,
                  colors: [
                    AuraTokens.indigo.withValues(alpha: 0.24),
                    AuraTokens.amber.withValues(alpha: 0.08),
                    AuraTokens.bg.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),

        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            final next = n.metrics.pixels > 14;
            if (next != _scrolled) setState(() => _scrolled = next);
            return false;
          },
          child: RefreshIndicator(
            color: AuraTokens.amber,
            backgroundColor: AuraTokens.surface,
            edgeOffset: MediaQuery.paddingOf(context).top + 74,
            onRefresh: () async {
              if (sl.isRegistered<HomeCubit>()) {
                await sl<HomeCubit>().load();
              }
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: MediaQuery.paddingOf(context).top + 74,
                  ),
                ),

                // ── Interactive Mood/Genre Filter Strip + Active Source ────
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 38,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          if (sl.isRegistered<ActiveSourceCubit>() &&
                              !ZModePrefs.enabled)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: BlocBuilder<ActiveSourceCubit, String>(
                                bloc: sl<ActiveSourceCubit>(),
                                builder: (context, id) => SourceSwitcher(
                                  currentId: id,
                                  onChanged: (newId) =>
                                      sl<ActiveSourceCubit>().setSource(newId),
                                  onInstallSources: () =>
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              const ZangetsuSourcesScreen(
                                                openToRepos: true,
                                              ),
                                        ),
                                      ),
                                ),
                              ),
                            ),
                          for (final f in _filters) _filterPill(f),
                        ],
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 10)),

                // ── Live Status Banner if showing showcase fallback ─────────
                if (!hasLiveData && !loadingLive)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: GestureDetector(
                        onTap: () => Navigator.of(context)
                            .push(
                              MaterialPageRoute<void>(
                                builder: (_) => const LnReaderSourcesScreen(),
                              ),
                            )
                            .then((_) {
                              if (sl.isRegistered<HomeCubit>()) {
                                sl<HomeCubit>().load(reset: true);
                              }
                            }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AuraTokens.indigoSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AuraTokens.indigo.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                size: 15,
                                color: Color(0xFFB5B0FF),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Curated Aura preview · tap to manage novel sources',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AuraTokens.label(
                                    11.5,
                                    const Color(0xFFD5D2FF),
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: Color(0xFFB5B0FF),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // ── Now Reading Bento Card (Live ReadHistory or Demo) ───────
                SliverToBoxAdapter(child: _nowReadingCard()),

                // ── Editorial Hero Spotlight ───────────────────────────────
                SliverToBoxAdapter(
                  child: AuraHeroSpotlight(
                    items: spotlights,
                    isItemInList: _isInMyList,
                    onReadItem: _openDetail,
                    onToggleItem: _toggleBookmark,
                  ),
                ),

                // ── Top 10 Trending Outlined Numerals Rail ──────────────────
                if (ranked.isNotEmpty) ...[
                  const SliverToBoxAdapter(
                    child: AuraSectionHeader(
                      title: 'Top 10 Trending',
                      badge: 'HOT',
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 214,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: ranked.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => AuraRankedCard(
                          rank: i + 1,
                          item: ranked[i],
                          onTap: () => _openDetail(ranked[i]),
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                ],

                // ── Source / Curated Novel Shelves ─────────────────────────
                if (loadingLive)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AuraTokens.amber,
                        ),
                      ),
                    ),
                  )
                else
                  for (final section in sections) ...[
                    SliverToBoxAdapter(
                      child: AuraSectionHeader(
                        title: section.title,
                        onSeeAll: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SeeAllScreen(
                              title: section.title,
                              items: section.items,
                              onTap: _openDetail,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 216,
                        child: Builder(
                          builder: (_) {
                            final rowItems = _dedupeRowItems(
                              section.items,
                              hero,
                            );
                            return ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              itemCount: rowItems.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (_, i) => AuraPosterCard(
                                item: rowItems[i],
                                onTap: () => _openDetail(rowItems[i]),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 10)),
                  ],

                SliverToBoxAdapter(
                  child: SizedBox(
                    height: MediaQuery.paddingOf(context).bottom + 150,
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── Sticky Frosted Safe-Area Header ────────────────────────────────
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AuraGlassHeader(
            title: 'Inkbound Aura',
            subtitle: _greeting(),
            scrolled: _scrolled,
            actions: [
              AuraHeaderIconButton(
                icon: Icons.search_rounded,
                tooltip: 'Global Novel Search',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NovelGlobalSearchScreen(),
                  ),
                ),
              ),
              AuraHeaderIconButton(
                icon: Icons.download_rounded,
                tooltip: 'Downloads',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DownloadsScreen(),
                  ),
                ),
              ),
              AuraHeaderIconButton(
                icon: Icons.tune_rounded,
                tooltip: 'Settings',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: GestureDetector(
                  onTap: widget.onExitAura,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AuraTokens.glassBorderBright),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: AuraTokens.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Exit',
                          style: AuraTokens.label(11.5, AuraTokens.textPrimary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filterPill(String label) {
    final active = _activeFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _activeFilter = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AuraTokens.amber : AuraTokens.surface,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(
              color: active ? AuraTokens.amber : AuraTokens.glassBorder,
            ),
          ),
          child: Text(
            label,
            style: AuraTokens.label(
              12,
              active ? Colors.black : AuraTokens.textSecondary,
            ).copyWith(fontWeight: active ? FontWeight.w800 : FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _nowReadingCard() {
    if (sl.isRegistered<ReadHistory>() && Hive.isBoxOpen(ReadHistory.boxName)) {
      return ValueListenableBuilder(
        valueListenable: Hive.box<Map>(ReadHistory.boxName).listenable(),
        builder: (context, _, _) => _buildNowReading(_latestNovelRead()),
      );
    }
    return _buildNowReading(null);
  }

  Widget _buildNowReading(ReadEntry? entry) {
    if (entry != null) {
      final progress = entry.total > 0
          ? (entry.pos / entry.total).clamp(0.0, 1.0)
          : 0.15;
      final ch = entry.chapterNumber != null
          ? 'Chapter ${entry.chapterNumber!.toInt()}'
          : 'Continue Chapter';
      return AuraNowReadingBento(
        title: entry.title,
        chapterLabel: ch,
        subtitle: entry.sourceId.replaceFirst('lnr:', ''),
        progress: progress,
        coverUrl: entry.cover,
        headers: entry.coverHeaders,
        itemId: entry.showId,
        onContinue: () => _resumeEntry(entry),
        onListen: () => _resumeEntry(entry, openAudio: true),
      );
    }

    final demo = AuraShowcaseData.curatedNovels.first;
    return AuraNowReadingBento(
      title: demo.title,
      chapterLabel: 'Ch. 142 · The Crimson Spire',
      subtitle: 'Demo Session',
      progress: 0.64,
      itemId: demo.id,
      onContinue: () => _openDetail(demo),
      onListen: () {
        widget.onStartDemoAudio?.call(
          demo.title,
          'Ch. 142 · The Crimson Spire (Audiobook)',
        );
      },
    );
  }
}
