import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

import '../../core/di/injector.dart';
import '../../core/models/media_item.dart';
import '../../core/models/watch_status.dart';
import '../../core/playback/list_status_store.dart';
import '../../core/playback/my_list.dart';
import '../../core/reading/read_history.dart';
import 'aura_detail_screen.dart';
import 'aura_tokens.dart';
import 'aura_widgets.dart';

/// Readwise + Apple Books Library view for Inkbound Aura.
class AuraLibraryView extends StatefulWidget {
  const AuraLibraryView({super.key, this.onStartDemoAudio});

  final void Function(String title, String chapterLabel)? onStartDemoAudio;

  @override
  State<AuraLibraryView> createState() => _AuraLibraryViewState();
}

class _AuraLibraryViewState extends State<AuraLibraryView> {
  WatchStatus? _filter;
  String _query = '';
  bool _gridMode = true;
  bool _scrolled = false;

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<MyListStore>()) {
      sl<MyListStore>().revision.addListener(_refresh);
    }
    if (sl.isRegistered<ListStatusStore>()) {
      sl<ListStatusStore>().revision.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    if (sl.isRegistered<MyListStore>()) {
      sl<MyListStore>().revision.removeListener(_refresh);
    }
    if (sl.isRegistered<ListStatusStore>()) {
      sl<ListStatusStore>().revision.removeListener(_refresh);
    }
    super.dispose();
  }

  List<MediaItem> _items() {
    final saved =
        sl.isRegistered<MyListStore>() && Hive.isBoxOpen(MyListStore.boxName)
        ? sl<MyListStore>().all()
        : const <MediaItem>[];
    final source = saved.isNotEmpty
        ? saved
        : AuraShowcaseData.curatedNovels.take(4).toList();
    final statuses = sl.isRegistered<ListStatusStore>() &&
            Hive.isBoxOpen(ListStatusStore.boxName)
        ? sl<ListStatusStore>()
        : null;

    return source.where((item) {
      if (_query.isNotEmpty &&
          !item.title.toLowerCase().contains(_query.toLowerCase())) {
        return false;
      }
      if (_filter != null && statuses != null && saved.isNotEmpty) {
        return statuses.statusOf(item) == _filter;
      }
      return true;
    }).toList();
  }

  int _readEntriesCount() {
    if (!sl.isRegistered<ReadHistory>() ||
        !Hive.isBoxOpen(ReadHistory.boxName)) {
      return 3;
    }
    final count = sl<ReadHistory>().all().length;
    return count > 0 ? count : 3;
  }

  void _openItem(MediaItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AuraDetailScreen(
          item: item,
          onStartDemoAudio: widget.onStartDemoAudio,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    final isDemo =
        !sl.isRegistered<MyListStore>() ||
        !Hive.isBoxOpen(MyListStore.boxName) ||
        sl<MyListStore>().all().isEmpty;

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

              // ── Reading Stats Bento Strip ────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF171B2E), Color(0xFF10121C)],
                      ),
                      border: Border.all(color: AuraTokens.glassBorderBright),
                    ),
                    child: Row(
                      children: [
                        _statPill(
                          '${items.length}',
                          isDemo ? 'Curated Shelves' : 'Saved Novels',
                          AuraTokens.amber,
                        ),
                        const SizedBox(width: 10),
                        _statPill(
                          '${_readEntriesCount()}',
                          'Active Reads',
                          AuraTokens.sage,
                        ),
                        const SizedBox(width: 10),
                        _statPill(
                          '100%',
                          'Offline Ready',
                          AuraTokens.indigo,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Inline Search + Layout Toggle ────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: AuraTokens.surface,
                            borderRadius: BorderRadius.circular(21),
                            border: Border.all(color: AuraTokens.glassBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.search_rounded,
                                size: 18,
                                color: AuraTokens.textTertiary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  onChanged: (v) =>
                                      setState(() => _query = v.trim()),
                                  style: AuraTokens.label(
                                    13,
                                    AuraTokens.textPrimary,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Filter your library…',
                                    hintStyle: AuraTokens.label(
                                      13,
                                      AuraTokens.textTertiary,
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => setState(() => _gridMode = !_gridMode),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AuraTokens.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: AuraTokens.glassBorder),
                          ),
                          child: Icon(
                            _gridMode
                                ? Icons.view_agenda_outlined
                                : Icons.grid_view_rounded,
                            size: 19,
                            color: AuraTokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Status Filter Chips ──────────────────────────────────────
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      _filterChip(null, 'All'),
                      _filterChip(WatchStatus.watching, 'Reading'),
                      _filterChip(WatchStatus.planning, 'Plan to Read'),
                      _filterChip(WatchStatus.completed, 'Completed'),
                      _filterChip(WatchStatus.paused, 'Paused'),
                    ],
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 16)),

              // ── Grid or List Content ─────────────────────────────────────
              if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      'No matching titles in this shelf.',
                      style: AuraTokens.label(13.5, AuraTokens.textTertiary),
                    ),
                  ),
                )
              else if (_gridMode)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.56,
                        ),
                    itemCount: items.length,
                    itemBuilder: (_, i) => AuraPosterCard(
                      item: items[i],
                      width: 112,
                      onTap: () => _openItem(items[i]),
                    ),
                  ),
                )
              else
                SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final item = items[i];
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: GestureDetector(
                        onTap: () => _openItem(item),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AuraTokens.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AuraTokens.glassBorder),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 54,
                                height: 78,
                                child: AuraCoverImage(
                                  title: item.title,
                                  imageUrl: item.cover,
                                  headers: item.coverHeaders,
                                  itemId: item.id,
                                  widthHint: 72,
                                  borderRadius: 10,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.englishTitle ?? item.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AuraTokens.cardTitle(14.5),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.genres.isNotEmpty
                                          ? item.genres.take(2).join(' · ')
                                          : item.sourceId.replaceFirst(
                                              'lnr:',
                                              '',
                                            ),
                                      style: AuraTokens.label(
                                        12,
                                        AuraTokens.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AuraTokens.textTertiary,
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
            title: 'Library',
            subtitle: isDemo ? 'SHOWCASE COLLECTION' : 'YOUR BOOKSHELF',
            scrolled: _scrolled,
          ),
        ),
      ],
    );
  }

  Widget _statPill(String value, String label, Color accent) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AuraTokens.tabular(17, accent)),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AuraTokens.label(10.5, AuraTokens.textSecondary),
          ),
        ],
      ),
    ),
  );

  Widget _filterChip(WatchStatus? status, String label) {
    final active = _filter == status;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _filter = status),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AuraTokens.amber : AuraTokens.surface,
            borderRadius: BorderRadius.circular(18),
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
}
