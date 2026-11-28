import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/models/media_item.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/aura_chrome.dart';
import '../detail/detail_screen.dart';
import 'browse_source_screen.dart';
import 'novel_global_search_cubit.dart';

/// Search every installed novel source for one title.
class NovelGlobalSearchScreen extends StatelessWidget {
  const NovelGlobalSearchScreen({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final cubit = NovelGlobalSearchCubit();
        final q = initialQuery?.trim();
        if (q != null && q.isNotEmpty) {
          cubit.search(q);
        }
        return cubit;
      },
      child: _NovelGlobalSearchView(initialQuery: initialQuery),
    );
  }
}

class _NovelGlobalSearchView extends StatefulWidget {
  const _NovelGlobalSearchView({this.initialQuery});

  final String? initialQuery;

  @override
  State<_NovelGlobalSearchView> createState() => _NovelGlobalSearchViewState();
}

class _NovelGlobalSearchViewState extends State<_NovelGlobalSearchView> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialQuery ?? '',
  );
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<NovelGlobalSearchCubit>();
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AuraAmbientCanvas(
        child: Column(
          children: [
            const AuraPageHeader(
              eyebrow: 'GLOBAL SEARCH',
              title: 'Search Novels.',
              showBack: true,
            ),
            AuraSearchBar(
              controller: _controller,
              focusNode: _focus,
              hintText: 'Search every novel source',
              onChanged: (v) {
                setState(() {});
                cubit.queryChanged(v);
              },
              onSubmitted: cubit.search,
              onClear: () => cubit.search(''),
            ),
            const _ScopeFilters(),
            const SizedBox(height: 6),
            Expanded(
              child: BlocBuilder<NovelGlobalSearchCubit, NovelGlobalSearchState>(
                builder: (context, state) => _Body(state: state, cubit: cubit),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// All / Pinned / Has results.
class _ScopeFilters extends StatelessWidget {
  const _ScopeFilters();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<NovelGlobalSearchCubit>();
    return BlocBuilder<NovelGlobalSearchCubit, NovelGlobalSearchState>(
      buildWhen: (a, b) =>
          a.pinnedOnly != b.pinnedOnly || a.hideEmpty != b.hideEmpty,
      builder: (context, state) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: Row(
          children: [
            AuraFilterPill(
              label: 'All sources',
              selected: !state.pinnedOnly,
              onTap: () => cubit.setPinnedOnly(false),
            ),
            AuraFilterPill(
              label: 'Pinned',
              selected: state.pinnedOnly,
              onTap: () => cubit.setPinnedOnly(true),
            ),
            AuraFilterPill(
              label: 'Has results',
              selected: state.hideEmpty,
              onTap: () => cubit.setHideEmpty(!state.hideEmpty),
              margin: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state, required this.cubit});

  final NovelGlobalSearchState state;
  final NovelGlobalSearchCubit cubit;

  @override
  Widget build(BuildContext context) {
    if (state.query.isEmpty) {
      return const _Message(
        icon: Icons.menu_book_rounded,
        text: 'Type a title to search every novel source you have.',
      );
    }
    if (state.noSources) {
      return _Message(
        icon: Icons.search_off_rounded,
        text: state.excludedCount > 0
            ? 'Your ${state.excludedCount} novel '
                  '${state.excludedCount == 1 ? 'source is' : 'sources are'} '
                  'switched off for search. Turn them on in search settings to '
                  'include them here.'
            : 'No novel sources are installed yet. Add one from the extensions '
                  'screen, then search again.',
      );
    }
    final groups = cubit.visibleGroups();
    if (groups.isEmpty &&
        state.pinnedOnly &&
        cubit.pinnedNovelSourceCount() == 0) {
      return _Message(
        icon: Icons.push_pin_outlined,
        text: 'You have not pinned any novel sources yet, so this searched '
            'nothing. Pin the ones you trust, or search everything you have.',
        actionLabel: 'Search all sources',
        onAction: () => cubit.setPinnedOnly(false),
      );
    }
    if (groups.isEmpty && state.sourceCount > 0) {
      return _Message(
        icon: Icons.search_off_rounded,
        text: 'Searched ${state.sourceCount} '
            '${state.sourceCount == 1 ? 'source' : 'sources'}. '
            'Turn off "Has results" to see the ones with nothing.',
      );
    }
    if (groups.isEmpty) {
      return const _Message(
        icon: Icons.search_off_rounded,
        text: 'Nothing matched.',
      );
    }
    return ListView.builder(
      padding: EdgeInsets.only(
        top: 6,
        bottom: MediaQuery.paddingOf(context).bottom + 24,
      ),
      itemCount: groups.length + (state.allEmpty ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= groups.length) {
          return const _Message(
            icon: Icons.search_off_rounded,
            text: 'None of your novel sources had this title.',
          );
        }
        return _SourceSection(group: groups[i]);
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color.lerp(AppColors.bg, AppColors.surface, 0.85),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Icon(icon, size: 30, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.textSecondary),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.auraAmber,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              child: Text(
                actionLabel!,
                style: AppText.button.copyWith(color: Colors.black),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// One source, named, with its own results.
class _SourceSection extends StatelessWidget {
  const _SourceSection({required this.group});

  final NovelSourceGroup group;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              decoration: BoxDecoration(
                color: Color.lerp(AppColors.bg, AppColors.surface, 0.80),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: group.status == NovelSourceStatus.hits
                          ? AppColors.auraSage
                          : (group.status == NovelSourceStatus.failed
                              ? AppColors.auraAmber
                              : AppColors.auraIndigo),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.sourceName,
                          style: AppText.headline.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (group.language case final lang?)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              _languageName(lang),
                              style: AppText.caption.copyWith(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _StatusLabel(status: group.status),
                  const SizedBox(width: 6),
                  AuraActionPill(
                    key: ValueKey('novel-search-open-${group.sourceId}'),
                    icon: Icons.arrow_forward_rounded,
                    tooltip: 'Open ${group.sourceName}',
                    margin: EdgeInsets.zero,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => BrowseSourceScreen(
                          sourceId: group.sourceId,
                          title: group.sourceName,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 212,
            child: switch (group.status) {
              NovelSourceStatus.loading => const _SectionSkeleton(),
              NovelSourceStatus.hits => _NovelRow(group: group),
              NovelSourceStatus.empty || NovelSourceStatus.failed =>
                const SizedBox.shrink(),
            },
          ),
        ],
      ),
    );
  }
}

String _languageName(String code) {
  const names = {
    'en': 'English',
    'ja': 'Japanese',
    'ko': 'Korean',
    'zh': 'Chinese',
    'es': 'Spanish',
    'fr': 'French',
    'de': 'German',
    'it': 'Italian',
    'pt': 'Portuguese',
    'ru': 'Russian',
    'id': 'Indonesian',
    'vi': 'Vietnamese',
    'th': 'Thai',
    'ar': 'Arabic',
    'tr': 'Turkish',
  };
  final normalised = code.replaceAll('_', '-');
  final base = normalised.split('-').first.toLowerCase();
  final region = normalised.contains('-')
      ? normalised.split('-').last.toUpperCase()
      : '';
  final name = names[base] ?? base.toUpperCase();
  return region.isEmpty ? name : '$name ($region)';
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.status});

  final NovelSourceStatus status;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (status) {
      NovelSourceStatus.loading => ('Searching…', AppColors.textSecondary),
      NovelSourceStatus.hits => ('', AppColors.textSecondary),
      NovelSourceStatus.empty => ('No matches', AppColors.textTertiary),
      NovelSourceStatus.failed => ("Couldn't reach", AppColors.auraAmber),
    };
    if (text.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// The horizontal novel cards.
class _NovelRow extends StatelessWidget {
  const _NovelRow({required this.group});

  final NovelSourceGroup group;

  @override
  Widget build(BuildContext context) => ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    itemCount: group.items.length,
    separatorBuilder: (_, _) => const SizedBox(width: 12),
    itemBuilder: (context, i) => _NovelCard(
      item: group.items[i],
      source: group.sourceName,
    ),
  );
}

class _NovelCard extends StatelessWidget {
  const _NovelCard({required this.item, required this.source});

  final MediaItem item;
  final String source;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 122,
      child: InkWell(
        key: ValueKey('novel-search-card-${item.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(DetailScreen.route(item)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: AppColors.surface2,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.09),
                    width: 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: (item.cover ?? '').isEmpty
                    ? Container(color: AppColors.surface2)
                    : Image.network(
                        item.cover!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            Container(color: AppColors.surface2),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionSkeleton extends StatelessWidget {
  const _SectionSkeleton();

  @override
  Widget build(BuildContext context) => ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    itemCount: 4,
    separatorBuilder: (_, _) => const SizedBox(width: 12),
    itemBuilder: (_, _) => Container(
      width: 122,
      decoration: BoxDecoration(
        color: Color.lerp(AppColors.bg, AppColors.surface, 0.8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
    ),
  );
}