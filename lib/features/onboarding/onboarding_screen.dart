import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

import '../../core/app_mode.dart';
import '../../core/di/injector.dart';
import '../../core/hive/safe_box.dart';
import '../../core/lnreader/lnreader_extension_service.dart';
import '../../core/lnreader/seed_repo.dart';
import '../../core/mode/novel_only.dart';
import '../../core/playback/pinned_sources.dart';
import '../../core/state/active_source_cubit.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/source_icon_tile.dart';
import '../../core/ui/splash_style.dart';
import '../../core/zmode/source_order_prefs.dart';
import '../../core/zmode/zmode_ids.dart';
import '../../l10n/l10n.dart';
import '../home/cubit/home_cubit.dart';
import '../sources/providers_hub_screen.dart';
import 'onboarding_screen_tv.dart';

/// First-run flag, stored in the shared 'app_prefs' Hive box (opened during
/// [initDependencies]). True once the user has completed onboarding.
bool isOnboarded() {
  if (!Hive.isBoxOpen(ActiveSourceCubit.boxName)) return false;
  return Hive.box(
        ActiveSourceCubit.boxName,
      ).get('onboarded', defaultValue: false)
      as bool;
}

Future<void> _markOnboarded() async {
  if (!Hive.isBoxOpen(ActiveSourceCubit.boxName)) {
    await openBoxSafely(ActiveSourceCubit.boxName);
  }
  await Hive.box(ActiveSourceCubit.boxName).put('onboarded', true);
}

// ─────────────────────────────────────────────────────────────────────────────
// Splash — shown while initDependencies() runs.
// ─────────────────────────────────────────────────────────────────────────────

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();

  // Glow eases in; the wordmark fades in and "draws" left→right (wipe reveal)
  // while settling up to full scale; the loader appears last.
  late final Animation<double> _glow = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.12, 0.5, curve: Curves.easeOut),
  );
  late final Animation<double> _reveal = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.12, 1.0, curve: Curves.easeOutCubic),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final r = _reveal.value;
          return Stack(
            children: [
              // Soft coral glow behind the wordmark — echoes the logo's circle.
              Center(
                child: Opacity(
                  opacity: _glow.value,
                  child: Container(
                    width: 460,
                    height: 460,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.accent.withValues(alpha: 0.18),
                          AppColors.accent.withValues(alpha: 0.05),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              // Wordmark — wipe reveal (left→right) + fade + slight scale settle.
              Center(
                child: FractionallySizedBox(
                  widthFactor: 0.62,
                  child: Opacity(
                    opacity: _fade.value,
                    child: Transform.scale(
                      scale: 0.94 + 0.06 * r,
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) => LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: const [
                            Colors.white,
                            Colors.white,
                            Colors.transparent,
                          ],
                          stops: [
                            0.0,
                            (r - 0.07).clamp(0.0, 1.0),
                            r.clamp(0.0001, 1.0),
                          ],
                        ).createShader(rect),
                        child: Image.asset(
                          SplashStyle.selectedOption.asset,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Onboarding — first launch.
// In novel-only mode, seeds and auto-installs the official LNReader novel
// repository while guiding the user through choosing their pinned sources so
// Home & Search open straight into real novel feeds (never AniList data).
// ─────────────────────────────────────────────────────────────────────────────

enum _RepoInstallState { idle, installing, ready, failed }

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});

  /// Called once setup completes (or is skipped) — the boot gate then shows
  /// the app shell.
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pageCount = 3;

  final _controller = PageController();
  final _searchCtrl = TextEditingController();
  double _page = 0;

  _RepoInstallState _repoState = _RepoInstallState.idle;
  List<LnReaderPluginMeta> _catalog = const [];
  Set<String> _installedPluginIds = const {};
  int _installedCount = 0;
  int _totalToInstall = 0;
  String? _installError;
  String _sourceQuery = '';
  bool _saving = false;

  /// Selected source IDs in canonical `'lnr:<pluginId>'` form, order preserved.
  final List<String> _selectedIds = [];

  @override
  void initState() {
    super.initState();
    _selectedIds.addAll(
      PinnedSources.notifier.value.where((id) => id.startsWith('lnr:')),
    );
    _controller.addListener(() {
      final p = _controller.page;
      if (p != null && mounted) setState(() => _page = p);
    });

    if (kNovelOnly && sl.isRegistered<LnReaderExtensionService>()) {
      unawaited(_startRepoAutoInstall());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  static int _compareCatalogEntries(
    LnReaderPluginMeta a,
    LnReaderPluginMeta b,
  ) {
    final ra = LnReaderSeedRepo.popularRank(a);
    final rb = LnReaderSeedRepo.popularRank(b);
    if (ra != -1 && rb != -1) return ra.compareTo(rb);
    if (ra != -1) return -1;
    if (rb != -1) return 1;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  void _refreshInstalledSnapshot() {
    if (!Hive.isBoxOpen(LnReaderExtensionService.boxName)) return;
    final box = Hive.box<Map>(LnReaderExtensionService.boxName);
    _installedPluginIds = {
      for (final k in box.keys) k.toString(),
    };
    if (_catalog.isEmpty && box.isNotEmpty) {
      final fromBox = [
        for (final v in box.values) LnReaderPluginMeta.fromMap(v),
      ]..sort(_compareCatalogEntries);
      _catalog = fromBox;
    }
  }

  Future<void> _startRepoAutoInstall() async {
    if (_repoState == _RepoInstallState.installing) return;
    if (!sl.isRegistered<LnReaderExtensionService>()) return;

    setState(() {
      _repoState = _RepoInstallState.installing;
      _installError = null;
    });

    try {
      await LnReaderSeedRepo.ensureSeeded();
      final service = sl<LnReaderExtensionService>();
      if (!Hive.isBoxOpen(LnReaderExtensionService.boxName)) {
        await openBoxSafely<Map>(LnReaderExtensionService.boxName);
      }

      final index = await service.fetchIndex(LnReaderSeedRepo.indexUrl);
      final english = index
          .where(
            (m) =>
                m.lang.trim().toLowerCase() ==
                    LnReaderSeedRepo.defaultLanguage.toLowerCase() &&
                m.id.isNotEmpty &&
                m.url.isNotEmpty,
          )
          .toList()
        ..sort(_compareCatalogEntries);

      final box = Hive.box<Map>(LnReaderExtensionService.boxName);
      final alreadyInstalled = english
          .where((m) => box.containsKey(m.id))
          .length;

      if (mounted) {
        setState(() {
          _catalog = english;
          _totalToInstall = english.length;
          _installedCount = alreadyInstalled;
          _refreshInstalledSnapshot();
        });
      }

      await LnReaderSeedRepo.installLanguage(
        service,
        preFetchedIndex: index,
        prioritizePopular: true,
        concurrency: 8,
        onProgress: (completed, pendingTotal) {
          if (!mounted) return;
          setState(() {
            _refreshInstalledSnapshot();
            _installedCount = (alreadyInstalled + completed).clamp(
              0,
              english.isNotEmpty ? english.length : pendingTotal,
            );
            _totalToInstall = english.isNotEmpty ? english.length : pendingTotal;
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _refreshInstalledSnapshot();
        final installedEnglish = english
            .where((m) => _installedPluginIds.contains(m.id))
            .length;
        _installedCount = installedEnglish > 0
            ? installedEnglish
            : _installedPluginIds.length;
        _repoState = _installedPluginIds.isEmpty
            ? _RepoInstallState.failed
            : _RepoInstallState.ready;
        if (_installedPluginIds.isEmpty) {
          _installError = 'Could not download novel sources.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _refreshInstalledSnapshot();
        _repoState = _installedPluginIds.isNotEmpty
            ? _RepoInstallState.ready
            : _RepoInstallState.failed;
        if (_installedPluginIds.isEmpty) {
          _installError =
              'Could not reach the novel repository. Check your connection and retry.';
        }
      });
    }
  }

  void _togglePin(LnReaderPluginMeta meta) {
    final fullId = 'lnr:${meta.id}';
    setState(() {
      if (!_selectedIds.remove(fullId)) {
        _selectedIds.add(fullId);
      }
    });
  }

  void _pinTopThree() {
    if (_catalog.isEmpty) return;
    setState(() {
      for (final meta in _catalog.take(3)) {
        final fullId = 'lnr:${meta.id}';
        if (!_selectedIds.contains(fullId)) {
          _selectedIds.add(fullId);
        }
      }
    });
  }

  Future<void> _finishWithSelectedPins() async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
      // Ensure any selected pinned source that hasn't finished downloading in
      // the background batch is installed immediately before entering Home.
      if (sl.isRegistered<LnReaderExtensionService>()) {
        final service = sl<LnReaderExtensionService>();
        if (!Hive.isBoxOpen(LnReaderExtensionService.boxName)) {
          await openBoxSafely<Map>(LnReaderExtensionService.boxName);
        }
        final box = Hive.box<Map>(LnReaderExtensionService.boxName);
        final byId = {for (final m in _catalog) m.id: m};
        final missingMetas = <LnReaderPluginMeta>[];
        for (final fullId in _selectedIds) {
          final pluginId = fullId.startsWith('lnr:')
              ? fullId.substring(4)
              : fullId;
          if (!box.containsKey(pluginId) && byId.containsKey(pluginId)) {
            missingMetas.add(byId[pluginId]!);
          }
        }
        if (missingMetas.isNotEmpty) {
          await Future.wait(
            missingMetas.map((m) async {
              try {
                await service.install(m);
              } catch (_) {}
            }),
          );
        }
      }

      if (_selectedIds.isNotEmpty) {
        await PinnedSources.setAll(_selectedIds);
        if (sl.isRegistered<SourceOrderPrefs>()) {
          final orderPrefs = sl<SourceOrderPrefs>();
          await orderPrefs.set(ZKind.novel, _selectedIds);
          if (_selectedIds.length > orderPrefs.cap(ZKind.novel)) {
            await orderPrefs.setCap(ZKind.novel, _selectedIds.length);
          }
        }
        if (sl.isRegistered<ActiveSourceCubit>()) {
          sl<ActiveSourceCubit>().setSource(_selectedIds.first);
        }
      }

      await _markOnboarded();
      if (sl.isRegistered<HomeCubit>()) {
        unawaited(sl<HomeCubit>().load(reset: true));
      }
      if (mounted) widget.onDone();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Marks onboarding done, hands off to the app, then opens Providers so the
  /// user can inspect or add repositories manually.
  Future<void> _addSourcesNow() async {
    await _markOnboarded();
    if (!mounted) return;
    widget.onDone();
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProvidersHubScreen()));
  }

  Future<void> _later() async {
    await _markOnboarded();
    if (sl.isRegistered<HomeCubit>()) {
      unawaited(sl<HomeCubit>().load(reset: true));
    }
    if (mounted) widget.onDone();
  }

  void _next() => _controller.nextPage(
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
  );

  Widget _pageShell(int index, Widget Function(double delta) builder) {
    final delta = (_page - index).clamp(-1.0, 1.0);
    final fade = 1 - Curves.easeOut.transform(delta.abs()) * 0.55;
    return Opacity(
      opacity: fade,
      child: Transform.translate(
        offset: Offset(0, delta * 14),
        child: builder(delta),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (sl<AppMode>().isTv) return OnboardingScreenTv(onDone: widget.onDone);
    final onLastPage = _page > _pageCount - 1.5;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
              child: SizedBox(
                height: 40,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: onLastPage ? 0 : 1,
                    child: IgnorePointer(
                      ignoring: onLastPage,
                      child: TextButton(
                        onPressed: _later,
                        child: Text(
                          context.l10n.skip,
                          style: AppText.caption.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                children: [
                  _pageShell(
                    0,
                    (d) => _BrandPage(
                      delta: d,
                      repoState: _repoState,
                      installedCount: _installedCount,
                      totalToInstall: _totalToInstall,
                    ),
                  ),
                  _pageShell(1, (d) => _HowItWorksPage(delta: d)),
                  _pageShell(
                    2,
                    (d) => kNovelOnly
                        ? _PinSourcesSetupPage(
                            delta: d,
                            repoState: _repoState,
                            catalog: _catalog,
                            installedPluginIds: _installedPluginIds,
                            installedCount: _installedCount,
                            totalToInstall: _totalToInstall,
                            installError: _installError,
                            selectedIds: _selectedIds,
                            searchController: _searchCtrl,
                            sourceQuery: _sourceQuery,
                            saving: _saving,
                            onQueryChanged: (q) =>
                                setState(() => _sourceQuery = q),
                            onTogglePin: _togglePin,
                            onPinTopThree: _pinTopThree,
                            onRetryInstall: _startRepoAutoInstall,
                            onFinish: _finishWithSelectedPins,
                            onLater: _later,
                          )
                        : _GetGoingPage(
                            delta: d,
                            onAddSourcesNow: _addSourcesNow,
                            onLater: _later,
                          ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
              child: Row(
                children: [
                  _PageDots(page: _page, count: _pageCount),
                  const Spacer(),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: onLastPage ? 0 : 1,
                    child: IgnorePointer(
                      ignoring: onLastPage,
                      child: _NextButton(onTap: _next),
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

/// Centers a page's content vertically, but lets it scroll on short screens
/// instead of overflowing.
class _ScrollablePage extends StatelessWidget {
  const _ScrollablePage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// Page 1 — the brand moment.
class _BrandPage extends StatelessWidget {
  const _BrandPage({
    required this.delta,
    required this.repoState,
    required this.installedCount,
    required this.totalToInstall,
  });

  final double delta;
  final _RepoInstallState repoState;
  final int installedCount;
  final int totalToInstall;

  @override
  Widget build(BuildContext context) {
    return _ScrollablePage(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: Transform.translate(
              offset: Offset(delta * 10, 0),
              child: Container(
                width: 260,
                height: 260,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.accent.withValues(alpha: 0.14),
                      AppColors.accent.withValues(alpha: 0.04),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/icon/logo_mark.png',
                      width: 92,
                      height: 92,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 16),
                    FractionallySizedBox(
                      widthFactor: 0.62,
                      child: Image.asset(
                        'assets/icon/wordmark.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 34),
          Transform.translate(
            offset: Offset(delta * 22, 0),
            child: Column(
              children: [
                Text(
                  context.l10n.goodToHaveYouHere,
                  style: AppText.title,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  kNovelOnly
                      ? context.l10n.onboardingIntroNovels
                      : context.l10n.onboardingIntro,
                  style: AppText.body.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                if (kNovelOnly && repoState != _RepoInstallState.idle) ...[
                  const SizedBox(height: 22),
                  _RepoSyncPill(
                    state: repoState,
                    installedCount: installedCount,
                    totalToInstall: totalToInstall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RepoSyncPill extends StatelessWidget {
  const _RepoSyncPill({
    required this.state,
    required this.installedCount,
    required this.totalToInstall,
  });

  final _RepoInstallState state;
  final int installedCount;
  final int totalToInstall;

  @override
  Widget build(BuildContext context) {
    final (icon, text, color) = switch (state) {
      _RepoInstallState.installing => (
        null,
        totalToInstall > 0
            ? 'Syncing novel sources ($installedCount / $totalToInstall)…'
            : 'Connecting to novel repository…',
        AppColors.accent,
      ),
      _RepoInstallState.ready => (
        Icons.check_circle_rounded,
        '$installedCount novel sources ready',
        const Color(0xFF4CD995),
      ),
      _RepoInstallState.failed => (
        Icons.wifi_off_rounded,
        'Repository sync paused',
        AppColors.textTertiary,
      ),
      _RepoInstallState.idle => (
        Icons.auto_stories_outlined,
        'Novel sources',
        AppColors.textTertiary,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon == null)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: color,
              ),
            )
          else
            Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
          Text(
            text,
            style: AppText.caption.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Page 2 — how Inkbound works.
class _HowItWorksPage extends StatelessWidget {
  const _HowItWorksPage({required this.delta});

  final double delta;

  @override
  Widget build(BuildContext context) {
    return _ScrollablePage(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.translate(
            offset: Offset(delta * 22, 0),
            child: Column(
              children: [
                Text(
                  context.l10n.youChooseWhatsInside,
                  style: AppText.title,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  kNovelOnly
                      ? 'Your novel repository installs automatically — pick your favorites next.'
                      : context.l10n.addTheSourcesYouWant,
                  style: AppText.body.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          Transform.translate(
            offset: Offset(delta * 10, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (!kNovelOnly)
                  _EcosystemTile(
                    icon: Icons.movie_filter_outlined,
                    label: context.l10n.modeStreaming,
                  ),
                if (!kNovelOnly)
                  _EcosystemTile(
                    icon: Icons.menu_book_outlined,
                    label: context.l10n.modeManga,
                  ),
                _EcosystemTile(
                  icon: Icons.auto_stories_outlined,
                  label: context.l10n.modeNovel,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          Transform.translate(
            offset: Offset(delta * 22, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: kNovelOnly
                  ? const [
                      _Step(
                        number: 1,
                        label: 'Auto-install the curated novel repository',
                      ),
                      _Step(
                        number: 2,
                        label: 'Pin your favorite novel sources for Home & Search',
                      ),
                      _Step(
                        number: 3,
                        label: 'Browse clean novel shelves with zero clutter',
                      ),
                      _Step(
                        number: 4,
                        label: 'Read offline or listen with AI audiobook narration',
                      ),
                    ]
                  : [
                      _Step(number: 1, label: context.l10n.openProviders),
                      _Step(
                        number: 2,
                        label: context.l10n.pickStreamingMangaOrNovels,
                      ),
                      _Step(
                        number: 3,
                        label: context.l10n.pasteInARepositoryLink,
                      ),
                      _Step(number: 4, label: context.l10n.browseAndGrab),
                    ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EcosystemTile extends StatelessWidget {
  const _EcosystemTile({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surface2,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: AppColors.textSecondary, size: 26),
        ),
        const SizedBox(height: 9),
        Text(label, style: AppText.caption),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.label});

  final int number;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: AppText.caption.copyWith(
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              label,
              style: AppText.body.copyWith(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Page 3 (novel-only) — live repo auto-install + pinned source selection.
class _PinSourcesSetupPage extends StatelessWidget {
  const _PinSourcesSetupPage({
    required this.delta,
    required this.repoState,
    required this.catalog,
    required this.installedPluginIds,
    required this.installedCount,
    required this.totalToInstall,
    required this.installError,
    required this.selectedIds,
    required this.searchController,
    required this.sourceQuery,
    required this.saving,
    required this.onQueryChanged,
    required this.onTogglePin,
    required this.onPinTopThree,
    required this.onRetryInstall,
    required this.onFinish,
    required this.onLater,
  });

  final double delta;
  final _RepoInstallState repoState;
  final List<LnReaderPluginMeta> catalog;
  final Set<String> installedPluginIds;
  final int installedCount;
  final int totalToInstall;
  final String? installError;
  final List<String> selectedIds;
  final TextEditingController searchController;
  final String sourceQuery;
  final bool saving;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<LnReaderPluginMeta> onTogglePin;
  final VoidCallback onPinTopThree;
  final VoidCallback onRetryInstall;
  final VoidCallback onFinish;
  final VoidCallback onLater;

  List<LnReaderPluginMeta> get _filteredCatalog {
    final q = sourceQuery.trim().toLowerCase();
    if (q.isEmpty) return catalog;
    return [
      for (final m in catalog)
        if (m.name.toLowerCase().contains(q) ||
            m.site.toLowerCase().contains(q) ||
            m.id.toLowerCase().contains(q))
          m,
    ];
  }

  String _hostFor(String site) {
    final uri = Uri.tryParse(site);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host.replaceFirst('www.', '');
    }
    return site;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredCatalog;
    final hasPins = selectedIds.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Transform.translate(
            offset: Offset(delta * 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select your pinned sources',
                  style: AppText.title.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pick the novel sources you want pinned to Home & Global Search.',
                  style: AppText.body.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Live repository auto-install status card.
          _InstallBanner(
            state: repoState,
            installedCount: installedCount,
            totalToInstall: totalToInstall,
            error: installError,
            onRetry: onRetryInstall,
          ),
          const SizedBox(height: 10),

          // Filter field + quick Pick Top 3 pill.
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: AppColors.textTertiary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: searchController,
                          onChanged: onQueryChanged,
                          style: AppText.body.copyWith(fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: 'Filter novel sources…',
                            hintStyle: AppText.caption.copyWith(
                              color: AppColors.textTertiary,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (sourceQuery.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            searchController.clear();
                            onQueryChanged('');
                          },
                          child: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: AppColors.textTertiary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (catalog.isNotEmpty) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: onPinTopThree,
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.accentSoft,
                    foregroundColor: AppColors.accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Pin Top 3',
                    style: AppText.caption.copyWith(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),

          // Scrollable list of sources to pin.
          Expanded(
            child: catalog.isEmpty
                ? Center(
                    child: repoState == _RepoInstallState.installing
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(
                                color: AppColors.accent,
                                strokeWidth: 2.5,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Loading novel repository…',
                                style: AppText.caption.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            repoState == _RepoInstallState.failed
                                ? 'No sources downloaded yet. Retry above or continue later.'
                                : 'No novel sources available yet.',
                            textAlign: TextAlign.center,
                            style: AppText.caption.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                  )
                : filtered.isEmpty
                ? Center(
                    child: Text(
                      'No sources match "$sourceQuery"',
                      style: AppText.caption.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 8),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, i) {
                      final meta = filtered[i];
                      final fullId = 'lnr:${meta.id}';
                      final pinned = selectedIds.contains(fullId);
                      final installed = installedPluginIds.contains(meta.id);
                      final isPopular = LnReaderSeedRepo.popularRank(meta) != -1;
                      final host = _hostFor(meta.site);

                      return Material(
                        color: pinned
                            ? AppColors.accent.withValues(alpha: 0.12)
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => onTogglePin(meta),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: pinned
                                    ? AppColors.accent.withValues(alpha: 0.65)
                                    : Colors.white.withValues(alpha: 0.06),
                              ),
                            ),
                            child: Row(
                              children: [
                                SourceIconTile(
                                  name: meta.name,
                                  icon: meta.iconUrl,
                                  size: 36,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              meta.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppText.body.copyWith(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          if (isPopular) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0x2AF5B041),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: const Text(
                                                'Popular',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFFF5B041),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          if (installed) ...[
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF4CD995),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                          ],
                                          Expanded(
                                            child: Text(
                                              host,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppText.caption.copyWith(
                                                color: AppColors.textTertiary,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: pinned
                                        ? AppColors.accent
                                        : AppColors.surface2,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        pinned
                                            ? Icons.push_pin_rounded
                                            : Icons.push_pin_outlined,
                                        size: 14,
                                        color: pinned
                                            ? Colors.white
                                            : AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        pinned ? 'Pinned' : 'Pin',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: pinned
                                              ? Colors.white
                                              : AppColors.textSecondary,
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
                    },
                  ),
          ),

          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: saving || !hasPins ? null : onFinish,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                disabledBackgroundColor: AppColors.surface2,
                foregroundColor: Colors.white,
                disabledForegroundColor: AppColors.textTertiary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      hasPins
                          ? 'Start Reading (${selectedIds.length} pinned)'
                          : 'Select at least 1 source to pin',
                      style: AppText.button.copyWith(
                        color: hasPins ? Colors.white : AppColors.textTertiary,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 2),
          Center(
            child: TextButton(
              onPressed: saving ? null : onLater,
              child: Text(
                context.l10n.illDoItLater,
                style: AppText.caption.copyWith(color: AppColors.textTertiary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InstallBanner extends StatelessWidget {
  const _InstallBanner({
    required this.state,
    required this.installedCount,
    required this.totalToInstall,
    required this.error,
    required this.onRetry,
  });

  final _RepoInstallState state;
  final int installedCount;
  final int totalToInstall;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final progress = totalToInstall > 0
        ? (installedCount / totalToInstall).clamp(0.0, 1.0)
        : null;

    if (state == _RepoInstallState.failed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0x1FF5B041),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x55F5B041)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 18,
              color: Color(0xFFF5B041),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                error ?? 'Repository install paused.',
                style: AppText.caption.copyWith(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                ),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              child: Text(
                'Retry',
                style: AppText.caption.copyWith(
                  color: const Color(0xFFF5B041),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (state == _RepoInstallState.ready) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0x1A4CD995),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x4D4CD995)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              size: 18,
              color: Color(0xFF4CD995),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Novel repository installed · $installedCount sources ready',
                style: AppText.caption.copyWith(
                  color: const Color(0xFFD9FFF0),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (state == _RepoInstallState.installing) {
      return Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    totalToInstall > 0
                        ? 'Installing novel repository… $installedCount / $totalToInstall'
                        : 'Connecting to novel repository…',
                    style: AppText.caption.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: AppColors.surface2,
                color: AppColors.accent,
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

/// Page 3 (non-novel-only fallback).
class _GetGoingPage extends StatelessWidget {
  const _GetGoingPage({
    required this.delta,
    required this.onAddSourcesNow,
    required this.onLater,
  });

  final double delta;
  final VoidCallback onAddSourcesNow;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    return _ScrollablePage(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.translate(
            offset: Offset(delta * 22, 0),
            child: Column(
              children: [
                Text(
                  context.l10n.readyWhenYouAre,
                  style: AppText.title,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.providersWaitingInSettings,
                  style: AppText.body.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: onAddSourcesNow,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                context.l10n.addSourcesNow,
                style: AppText.button.copyWith(color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: onLater,
            child: Text(
              context.l10n.illDoItLater,
              style: AppText.caption.copyWith(color: AppColors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small dot row — an accent pill for the active page, muted dots otherwise.
class _PageDots extends StatelessWidget {
  const _PageDots({required this.page, required this.count});

  final double page;
  final int count;

  @override
  Widget build(BuildContext context) {
    final activeIndex = page.round().clamp(0, count - 1);
    return Row(
      children: List.generate(count, (i) {
        final isActive = i == activeIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.only(right: 6),
          width: isActive ? 18 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive ? AppColors.accent : AppColors.surface2,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}

/// Circular next-page control — the only way forward on pages 1-2 besides
/// swiping.
class _NextButton extends StatelessWidget {
  const _NextButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface2,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Icon(
            Icons.arrow_forward_rounded,
            color: AppColors.accent,
            size: 22,
          ),
        ),
      ),
    );
  }
}
