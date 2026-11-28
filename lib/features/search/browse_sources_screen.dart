import 'package:flutter/material.dart';

import '../../core/app_mode.dart';
import '../../core/di/injector.dart';
import '../../core/mode/content_mode.dart';
import '../../core/mode/novel_only.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/aura_chrome.dart';
import '../../l10n/l10n.dart';
import '../home/search_screen.dart';
import '../sources/lnreader_sources_screen.dart';
import 'browse_source_kinds.dart';
import 'browse_source_screen.dart';
import 'browse_sources_list.dart';
import 'browse_sources_screen_tv.dart';

/// Entry point for browsing installed sources without disturbing Home's
/// active source — picking a source pushes [BrowseSourceScreen].
class BrowseSourcesScreen extends StatefulWidget {
  const BrowseSourcesScreen({super.key});

  @override
  State<BrowseSourcesScreen> createState() => _BrowseSourcesScreenState();
}

class _BrowseSourcesScreenState extends State<BrowseSourcesScreen>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  String _query = '';

  TabController? _tabOrNull;
  TabController get _tab =>
      _tabOrNull ??= TabController(length: _kinds.length, vsync: this);

  static final List<SourceListKind> _kinds = BrowseSourceKinds.available();

  ContentMode _modeOf(SourceListKind kind) =>
      BrowseSourceKinds.contentModeOf(kind);

  @override
  void dispose() {
    _controller.dispose();
    _tabOrNull?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (sl.isRegistered<AppMode>() && sl<AppMode>().isTv) {
      return const BrowseSourcesScreenTv();
    }
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AuraAmbientCanvas(
        child: Column(
          children: [
            AuraPageHeader(
              eyebrow: 'EXTENSIONS & CATALOGUES',
              title: '${context.l10n.sources}.',
              actions: [
                if (kNovelOnly)
                  AuraActionPill(
                    icon: Icons.hub_outlined,
                    tooltip: 'Manage novel sources',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LnReaderSourcesScreen(),
                      ),
                    ),
                  ),
                AuraActionPill(
                  icon: Icons.search_rounded,
                  tooltip: context.l10n.search,
                  accent: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SearchScreen(
                        forceSources: true,
                        forceMode: _modeOf(_kinds[_tab.index]),
                      ),
                    ),
                  ),
                ),
              ],
              bottom: _kinds.length > 1
                  ? TabBar(
                      controller: _tab,
                      dividerColor: Colors.transparent,
                      dividerHeight: 0,
                      indicatorSize: TabBarIndicatorSize.label,
                      indicator: const UnderlineTabIndicator(
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                        borderSide: BorderSide(
                          width: 2.5,
                          color: AppColors.auraAmber,
                        ),
                        insets: EdgeInsets.symmetric(horizontal: -6),
                      ),
                      labelColor: AppColors.auraAmber,
                      unselectedLabelColor: AppColors.textSecondary,
                      overlayColor: WidgetStateProperty.all(Colors.transparent),
                      tabs: [
                        for (final kind in _kinds)
                          Tab(
                            text: BrowseSourceKinds.tabLabel(
                              context.l10n,
                              kind,
                            ),
                          ),
                      ],
                    )
                  : null,
            ),
            AuraSearchBar(
              controller: _controller,
              hintText: context.l10n.searchSources,
              // Preserve Icons.search here so the header's Icons.search_rounded
              // remains the single rounded search action icon on screen.
              prefixIcon: Icons.search,
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              onChanged: (v) => setState(() => _query = v),
              onClear: () => setState(() => _query = ''),
            ),
            Expanded(
              child: TabBarView(
                controller: _tab,
                children: [
                  for (final k in _kinds)
                    BrowseSourcesList(
                      kind: k,
                      query: _query,
                      onBrowse: (id, name) => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              BrowseSourceScreen(sourceId: id, title: name),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
