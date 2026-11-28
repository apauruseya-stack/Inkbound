import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/mode/content_mode.dart';
import '../../core/mode/mode_policy.dart';
import '../../core/mode/novel_only.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/tracker/tracker.dart';
import '../../core/tracker/tracker_hub.dart';
import '../../core/ui/aura_chrome.dart';
import '../../l10n/l10n.dart';
import '../schedule/schedule_screen.dart';
import 'my_list_screen.dart';

/// Schedule and your tracker libraries, behind one door.
///
/// These used to be a card each on Home, which meant a strip of near-identical
/// slabs that grew every time a tracker was added and had to be filtered per
/// mode to stay a sensible width. A screen has room to say what each
/// destination actually is, and it drops the per-mode juggling entirely: every
/// connected tracker gets a row per kind of list it holds, named on the row, so
/// nothing here depends on the mode you arrived in.
class ListsHubScreen extends StatelessWidget {
  const ListsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final trackers = sl.isRegistered<TrackerHub>()
        ? sl<TrackerHub>().connected.toList()
        : const <Tracker>[];
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AuraAmbientCanvas(
        child: Column(
          children: [
            AuraPageHeader(
              eyebrow: 'TRACKERS & SHELVES',
              title: kNovelOnly
                  ? context.l10n.listsOnly
                  : context.l10n.scheduleAndLists,
              showBack: true,
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  MediaQuery.paddingOf(context).bottom + 32,
                ),
                children: [
                  if (!kNovelOnly) ...[
                    const _SectionLabel('BROWSE'),
                    const SizedBox(height: 12),
                    _HubRow(
                      icon: Icons.calendar_month_rounded,
                      tint: AppColors.auraAmber,
                      title: context.l10n.schedule,
                      desc: context.l10n.scheduleHubDesc,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ScheduleScreen(),
                        ),
                      ),
                    ),
                  ],
                  for (final t in trackers) ...[
                    const SizedBox(height: 24),
                    _SectionLabel(t.displayName.toUpperCase()),
                    const SizedBox(height: 12),
                    for (final k in _kindsFor(t)) ...[
                      _HubRow(
                        icon: _iconFor(k),
                        tint: _tintFor(t),
                        title: _titleFor(context, t, k),
                        desc: _descFor(context, k),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                MyListScreen(initialTracker: t, initialKind: k),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Which lists a tracker actually holds. AniList and MAL split light novels
  /// out of the manga list (by `format`/`media_type`), so a novel row there has
  /// real content rather than being a permanently empty tab. Simkl has no
  /// reading side at all and gets the one video row; MangaBaka is the mirror
  /// of that and gets no video row, which is why this reads both flags rather
  /// than treating an anime list as a given.
  static List<ContentMode> _kindsFor(Tracker t) {
    final all = <ContentMode>[
      if (trackerSupportsVideo(t)) ContentMode.anime,
      if (t.supportsReading) ...[ContentMode.manga, ContentMode.novel],
    ];
    // Novel-only build: a video-only tracker (Simkl) has nothing to show, and
    // a reading tracker shows its single Novel row. Filtering here rather than
    // at the render site means the section header, the row count and the rows
    // all agree on the same answer.
    if (!kNovelOnly) return all;
    return all.where(ModePolicy.isModeAllowed).toList();
  }

  static IconData _iconFor(ContentMode k) => switch (k) {
    ContentMode.anime => Icons.play_circle_outline_rounded,
    ContentMode.manga => Icons.auto_stories_outlined,
    ContentMode.novel => Icons.menu_book_outlined,
  };

  /// A video-only tracker's single row says what it covers; elsewhere the kind
  /// is the whole point of the row, so it is the title.
  static String _titleFor(BuildContext context, Tracker t, ContentMode k) =>
      t.supportsReading
      ? _kindLabel(context, k)
      : context.l10n.trackerCoversVideo;

  static String _kindLabel(BuildContext context, ContentMode k) => switch (k) {
    ContentMode.anime => context.l10n.anime,
    ContentMode.manga => context.l10n.listKindManga,
    ContentMode.novel => context.l10n.listKindNovel,
  };

  static String _descFor(BuildContext context, ContentMode k) => switch (k) {
    ContentMode.anime => context.l10n.listKindAnimeDesc,
    ContentMode.manga => context.l10n.listKindMangaDesc,
    ContentMode.novel => context.l10n.listKindNovelDesc,
  };

  /// Each service's own colour, so the rows are told apart by more than their
  /// wording. Falls back to the app accent for anything unrecognised, which is
  /// what a newly added tracker gets until it is given one.
  static Color _tintFor(Tracker t) => switch (t.displayName) {
    'AniList' => const Color(0xFF02A9FF),
    'MyAnimeList' => const Color(0xFF2E51A2),
    'Simkl' => const Color(0xFF00B4E4),
    _ => AppColors.accent,
  };
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Text(
      text,
      style: AppText.overline.copyWith(color: AppColors.auraAmber),
    ),
  );
}

class _HubRow extends StatelessWidget {
  const _HubRow({
    required this.icon,
    required this.tint,
    required this.title,
    required this.desc,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String desc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AuraSurfaceCard(
      onTap: onTap,
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: tint.withValues(alpha: 0.28)),
            ),
            child: Icon(icon, color: tint, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppText.headline.copyWith(fontSize: 15.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(desc, style: AppText.caption),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}
