import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/provider/provider_registry.dart';
import '../search/browse_source_kinds.dart';
import '../search/browse_source_screen.dart';
import '../search/browse_sources_list.dart';
import '../search/novel_global_search_screen.dart';
import '../sources/providers_hub_screen.dart';
import 'aura_tokens.dart';
import 'aura_widgets.dart';

/// Inkbound Aura Sources tab — embeds Inkbound's real installed source catalog
/// ([BrowseSourcesList]) inside the Aura Liquid Glass layout without popping
/// the prototype shell.
class AuraSourcesView extends StatefulWidget {
  const AuraSourcesView({super.key});

  @override
  State<AuraSourcesView> createState() => _AuraSourcesViewState();
}

class _AuraSourcesViewState extends State<AuraSourcesView> {
  final _ctrl = TextEditingController();
  String _query = '';
  bool _scrolled = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasRegistry = sl.isRegistered<ProviderRegistry>();
    final kinds = BrowseSourceKinds.available();
    final kind = kinds.isNotEmpty ? kinds.first : SourceListKind.novel;

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            final next = n.metrics.pixels > 12;
            if (next != _scrolled) setState(() => _scrolled = next);
            return false;
          },
          child: Column(
            children: [
              SizedBox(height: MediaQuery.paddingOf(context).top + 74),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: AuraTokens.surface,
                          borderRadius: BorderRadius.circular(22),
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
                                controller: _ctrl,
                                onChanged: (v) => setState(() => _query = v),
                                style: AuraTokens.label(
                                  13,
                                  AuraTokens.textPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Filter installed sources…',
                                  hintStyle: AuraTokens.label(
                                    13,
                                    AuraTokens.textTertiary,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                            if (_query.isNotEmpty)
                              GestureDetector(
                                onTap: () => setState(() {
                                  _ctrl.clear();
                                  _query = '';
                                }),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 17,
                                  color: AuraTokens.textTertiary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ProvidersHubScreen(),
                        ),
                      ),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: AuraTokens.amberSoft,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: AuraTokens.amber.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.add_circle_outline_rounded,
                              size: 16,
                              color: AuraTokens.amber,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Manage',
                              style: AuraTokens.label(12, AuraTokens.amber)
                                  .copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: hasRegistry
                    ? Padding(
                        padding: EdgeInsets.only(
                          bottom: MediaQuery.paddingOf(context).bottom + 90,
                        ),
                        child: BrowseSourcesList(
                          kind: kind,
                          query: _query,
                          onBrowse: (id, name) => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  BrowseSourceScreen(sourceId: id, title: name),
                            ),
                          ),
                        ),
                      )
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.extension_outlined,
                                size: 40,
                                color: AuraTokens.indigo,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Extensions load at runtime',
                                style: AuraTokens.cardTitle(15),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tap Manage to browse or install LNReader novel plugins.',
                                textAlign: TextAlign.center,
                                style: AuraTokens.label(
                                  12.5,
                                  AuraTokens.textSecondary,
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
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AuraGlassHeader(
            title: 'Sources',
            subtitle: 'INSTALLED EXTENSIONS',
            scrolled: _scrolled,
            actions: [
              AuraHeaderIconButton(
                icon: Icons.travel_explore_rounded,
                tooltip: 'Search All Sources',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NovelGlobalSearchScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
