import 'package:flutter/material.dart';

import '../search/novel_global_search_screen.dart';
import 'aura_tokens.dart';
import 'aura_widgets.dart';

/// Spotify + Apple Books Discover view with instant global novel search and
/// high-contrast visual mood/genre Bento tiles.
class AuraDiscoverView extends StatefulWidget {
  const AuraDiscoverView({super.key});

  @override
  State<AuraDiscoverView> createState() => _AuraDiscoverViewState();
}

class _AuraDiscoverViewState extends State<AuraDiscoverView> {
  bool _scrolled = false;

  static const _genres = [
    (
      'Progression & System',
      'Leveling, litRPG & power scaling',
      Icons.bolt_rounded,
      Color(0xFF4C3575),
      Color(0xFF1B142E),
      'Action',
    ),
    (
      'Dark Fantasy',
      'Grimdark worlds & high stakes',
      Icons.shield_moon_rounded,
      Color(0xFF5A2032),
      Color(0xFF1F0C13),
      'Fantasy',
    ),
    (
      'Xianxia & Wuxia',
      'Cultivation, sects & immortality',
      Icons.local_fire_department_rounded,
      Color(0xFF5E3A18),
      Color(0xFF1E1308),
      'Martial Arts',
    ),
    (
      'Mystery & Occult',
      'Detective thrillers & Lovecraftian',
      Icons.visibility_rounded,
      Color(0xFF1A434E),
      Color(0xFF0A191F),
      'Mystery',
    ),
    (
      'Academy & Magic',
      'Arcane schools & intricate spells',
      Icons.auto_stories_rounded,
      Color(0xFF283D73),
      Color(0xFF0D152B),
      'Magic',
    ),
    (
      'Sci-Fi & Mecha',
      'Cyberpunk, space opera & survival',
      Icons.rocket_launch_rounded,
      Color(0xFF1E4D3B),
      Color(0xFF0A1B15),
      'Sci-Fi',
    ),
  ];

  void _openGlobalSearch([String? initialQuery]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NovelGlobalSearchScreen(initialQuery: initialQuery),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            final next = n.metrics.pixels > 12;
            if (next != _scrolled) setState(() => _scrolled = next);
            return false;
          },
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).top + 74,
                ),
              ),

              // ── Instant Search Pill ──────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                  child: GestureDetector(
                    onTap: () => _openGlobalSearch(),
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: AuraTokens.surface,
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(color: AuraTokens.glassBorderBright),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            color: AuraTokens.amber,
                            size: 21,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Search across all novel sources…',
                              style: AuraTokens.label(
                                13.5,
                                AuraTokens.textSecondary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AuraTokens.indigoSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Global',
                              style: AuraTokens.label(
                                11,
                                const Color(0xFFC0BCFF),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: AuraSectionHeader(
                  title: 'Browse by Mood & Genre',
                  onSeeAll: () => _openGlobalSearch(),
                ),
              ),

              // ── 2-Column Bento Genre Grid ────────────────────────────────
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.48,
                  ),
                  itemCount: _genres.length,
                  itemBuilder: (_, i) {
                    final g = _genres[i];
                    return GestureDetector(
                      onTap: () => _openGlobalSearch(g.$6),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [g.$4, g.$5],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(g.$3, size: 19, color: Colors.white),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  g.$1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AuraTokens.cardTitle(14),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  g.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AuraTokens.label(
                                    11,
                                    Colors.white.withValues(alpha: 0.72),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              SliverToBoxAdapter(
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).bottom + 150,
                ),
              ),
            ],
          ),
        ),

        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AuraGlassHeader(
            title: 'Discover',
            subtitle: 'GLOBAL NOVEL CATALOGUE',
            scrolled: _scrolled,
          ),
        ),
      ],
    );
  }
}
