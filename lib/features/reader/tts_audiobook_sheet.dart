import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:watch_app/core/reading/tts/tts_cubit.dart';
import 'package:watch_app/core/reading/tts/tts_prefs.dart';
import 'package:watch_app/core/reading/tts/tts_state.dart';
import 'package:watch_app/core/theme/app_colors.dart';


/// Opens the audiobook player over the reader.
///
/// No result and no reason: the player closed because the reader closed it. The
/// gesture that once reported "put the novel on the sentence being read" is
/// gone, and with it the only caller that cared what the sheet closed for.
Future<void> showTtsAudiobookSheet(
  BuildContext context, {
  required TtsCubit cubit,
  required String bookTitle,
  required String Function() chapterTitle,
  required bool Function() canPreviousChapter,
  required bool Function() canNextChapter,
  required VoidCallback onPreviousChapter,
  required VoidCallback onNextChapter,
  String? cover,
  List<String> chapterLabels = const [],
  List<String> chapterTitles = const [],
  int currentChapter = 0,
  int Function()? currentChapterProvider,
  List<String> Function()? chapterLabelsProvider,
  List<String> Function()? chapterTitlesProvider,
  ValueChanged<int>? onSelectChapter,
  VoidCallback? onOpenVoiceSettings,
  bool initialControlsVisible = false,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => TtsAudiobookSheet(
        cubit: cubit,
        bookTitle: bookTitle,
        chapterTitle: chapterTitle,
        canPreviousChapter: canPreviousChapter,
        canNextChapter: canNextChapter,
        onPreviousChapter: onPreviousChapter,
        onNextChapter: onNextChapter,
        cover: cover,
        chapterLabels: chapterLabels,
        chapterTitles: chapterTitles,
        currentChapter: currentChapter,
        currentChapterProvider: currentChapterProvider,
        chapterLabelsProvider: chapterLabelsProvider,
        chapterTitlesProvider: chapterTitlesProvider,
        onSelectChapter: onSelectChapter,
        onOpenVoiceSettings: onOpenVoiceSettings,
        initialControlsVisible: initialControlsVisible,
      ),
      transitionsBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}


/// Words per minute the engine manages at 1.0x, used for the time-left figure.
///
/// A rough average rather than a measured rate: the real one varies with the
/// voice and the language, and a number that is approximately right is more use
/// than no number at all on a screen where the reader is deciding whether to
/// start a chapter or save it for later.
const double _wordsPerMinuteAt1x = 170;

/// The audiobook player: a segmented ring around the cover, the sentences
/// either side of the one being spoken, and one row of transport.
///
/// The transcript used to be a second page reached by a toggle, which meant the
/// thing you wanted while listening - the words around the one being read - was
/// behind a navigation. It is here instead, and there is no second page.
class TtsAudiobookSheet extends StatefulWidget {
  const TtsAudiobookSheet({
    super.key,
    required this.cubit,
    required this.bookTitle,
    required this.chapterTitle,
    required this.canPreviousChapter,
    required this.canNextChapter,
    required this.onPreviousChapter,
    required this.onNextChapter,
    this.cover,
    this.chapterLabels = const [],
    this.chapterTitles = const [],
    this.currentChapter = 0,
    this.currentChapterProvider,
    this.chapterLabelsProvider,
    this.chapterTitlesProvider,
    this.onSelectChapter,
    this.onOpenVoiceSettings,
    this.initialControlsVisible = false,
  });

  final TtsCubit cubit;
  final String bookTitle;

  /// Read on every build, not captured once: auto-advance changes the chapter
  /// while this is open and the title has to follow it.
  final String Function() chapterTitle;

  final bool Function() canPreviousChapter;
  final bool Function() canNextChapter;
  final VoidCallback onPreviousChapter;
  final VoidCallback onNextChapter;
  final String? cover;

  /// Chapter numbers and titles for the chapter sheet. Empty means the sheet is
  /// not offered, rather than offered and blank.
  final List<String> chapterLabels;
  final List<String> chapterTitles;
  final int currentChapter;

  /// Dynamic providers that stay up-to-date across chapter changes without
  /// reopening the player sheet route.
  final int Function()? currentChapterProvider;
  final List<String> Function()? chapterLabelsProvider;
  final List<String> Function()? chapterTitlesProvider;

  /// Null when there is nothing to pick from, which hides the chapters button
  /// rather than opening a sheet with no rows.
  final ValueChanged<int>? onSelectChapter;

  /// Long-press on the cover. Null removes the long-press.
  final VoidCallback? onOpenVoiceSettings;

  /// Initial visibility of transport controls (false by default for full-page reading).
  final bool initialControlsVisible;

  @override
  State<TtsAudiobookSheet> createState() => _TtsAudiobookSheetState();
}

class _TtsAudiobookSheetState extends State<TtsAudiobookSheet> {
  /// Sentence under the finger while the ring is being scrubbed, or null when
  /// it is not. Null is what makes the counter say "Jump to" instead of
  /// "Sentence" - without it the reader cannot tell a preview from a commit.
  int? _scrub;

  /// Whether the middle of the ring shows the chapter number instead of the
  /// cover.
  ///
  /// Tapping the cover swaps it for the number, and tapping again brings the
  /// artwork back - a second thing to look at in the same place, for the reader
  /// who is part-way through a chapter and wants to know how far in they are
  /// without opening the chapter sheet.
  bool _showChapterNumber = false;
  late bool _controlsVisible;
  int _lastTranscriptTapTime = 0;
  Offset _lastTranscriptTapPos = Offset.zero;

  @override
  void initState() {
    super.initState();
    _controlsVisible = widget.initialControlsVisible;
  }

  void _toggleControls() {
    setState(() {
      _controlsVisible = !_controlsVisible;
    });
  }

  void _handleTranscriptPointerDown(PointerDownEvent e) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final diff = now - _lastTranscriptTapTime;
    final dist = (e.position - _lastTranscriptTapPos).distance;
    if (diff > 40 && diff < 500 && dist < 45) {
      _lastTranscriptTapTime = 0;
      _toggleControls();
    } else {
      _lastTranscriptTapTime = now;
      _lastTranscriptTapPos = e.position;
    }
  }

  int get _activeChapter =>
      widget.currentChapterProvider?.call() ?? widget.currentChapter;

  List<String> get _activeChapterLabels =>
      widget.chapterLabelsProvider?.call() ?? widget.chapterLabels;

  List<String> get _activeChapterTitles =>
      widget.chapterTitlesProvider?.call() ?? widget.chapterTitles;

  /// The sentence being spoken, clamped into the list.
  int get _current {
    final total = widget.cubit.state.totalSentences;
    if (total == 0) return 0;
    return widget.cubit.state.currentIndex.clamp(0, total - 1);
  }

  Future<void> _openChapters() async {
    final select = widget.onSelectChapter;
    if (select == null) return;
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => _ChapterSheet(
        labels: _activeChapterLabels,
        titles: _activeChapterTitles,
        current: _activeChapter,
        onShuffle: () {
          final total = widget.cubit.state.totalSentences;
          if (total < 2) return;
          final next = math.Random().nextInt(total);
          if (next != _current) widget.cubit.seek(next);
        },
      ),
    );
    if (picked != null) {
      select(picked);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    // Material, not a ColoredBox: the controls are InkWells, which assert on a
    // missing Material ancestor when they build.
    return Material(
      color: AppColors.bg,
      child: BlocBuilder<TtsCubit, TtsState>(
        bloc: widget.cubit,
        builder: (context, state) {
          final total = state.totalSentences;
          return Stack(
            fit: StackFit.expand,
            children: [
              _BlurredBackdrop(cover: widget.cover),
              SafeArea(
                child: Column(
                  children: [
                    // Top bar with close button and double-tap gesture hint
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                      child: Row(
                        children: [
                          IconButton(
                            key: const ValueKey('audiobook-sheet-close'),
                            tooltip: 'Close player',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
                            color: AppColors.textPrimary,
                            visualDensity: VisualDensity.compact,
                          ),
                          Expanded(
                            child: Center(
                              child: Text(
                                _controlsVisible
                                    ? 'Double-tap to hide controls'
                                    : 'Double-tap to show controls',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.38),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 40),
                        ],
                      ),
                    ),

                    // COMPACT HEADER DECK:
                    // Left: Title Box with perimeter progress bar (key: audiobook-ring)
                    // Right: Cover Slot with click-to-flip (key: audiobook-cover)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: _TitleProgressBox(
                              key: const ValueKey('audiobook-ring'),
                              chapterTitle: widget.chapterTitle(),
                              bookTitle: widget.bookTitle,
                              index: _scrub ?? _current,
                              total: total,
                              scrubbing: _scrub != null,
                              rate: state.rate,
                              sleepMinutes: state.sleepTimerMinutes,
                              sentences: state.sentences,
                              onOpenChapters: widget.onSelectChapter == null ? null : _openChapters,
                              onDoubleTap: _toggleControls,
                              onScrubStart: (i) => setState(() => _scrub = i),
                              onScrubUpdate: (i) {
                                if (_scrub == i) return;
                                setState(() => _scrub = i);
                                HapticFeedback.selectionClick();
                              },
                              onScrubEnd: (i) {
                                setState(() => _scrub = null);
                                if (i != state.currentIndex) {
                                  widget.cubit.seek(i);
                                }
                              },
                              onScrubCancel: () => setState(() => _scrub = null),
                            ),
                          ),
                          const SizedBox(width: 12),
                          _CoverSlot(
                            cover: widget.cover,
                            chapterNumber: _chapterLabel(_activeChapter),
                            showChapterNumber: _showChapterNumber,
                            onTap: () => setState(() => _showChapterNumber = !_showChapterNumber),
                            onLongPress: widget.onOpenVoiceSettings,
                          ),
                        ],
                      ),
                    ),

                    if (state.stillReadingPrompt) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.accent, width: 1.2),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.bedtime, size: 16, color: AppColors.accent),
                            const SizedBox(width: 8),
                            const Text(
                              'Still reading?',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 10),
                            TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: AppColors.accent,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: widget.cubit.confirmStillReading,
                              child: const Text('Yes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Reading transcript (double-tap on empty space toggles player controls!)
                    Expanded(
                      child: Listener(
                        behavior: HitTestBehavior.translucent,
                        onPointerDown: _handleTranscriptPointerDown,
                        child: _Transcript(
                          sentences: state.sentences,
                          current: _current,
                          onPick: (i) => widget.cubit.seek(i),
                          controlsVisible: _controlsVisible,
                        ),
                      ),
                    ),

                    // Bottom controls with auto-hide / peek indicator
                    if (_controlsVisible) ...[
                      _PlayerBar(
                        canPreviousChapter: widget.canPreviousChapter(),
                        canNextChapter: widget.canNextChapter(),
                        onPreviousChapter: () {
                          widget.onPreviousChapter();
                          setState(() {});
                        },
                        onNextChapter: () {
                          widget.onNextChapter();
                          setState(() {});
                        },
                        onBack: total == 0 ? null : () => widget.cubit.skip(-1),
                        onForward: total == 0 ? null : () => widget.cubit.skip(1),
                        onPlayPause: widget.cubit.toggle,
                        playing: state.isSpeaking,
                        rate: state.rate,
                        sleepMinutes: state.sleepTimerMinutes,
                        onRate: () => widget.cubit.setRate(
                          TtsSpeed.next(state.rate),
                        ),
                        onSleep: () => widget.cubit.setSleepTimer(
                          _nextSleep(state.sleepTimerMinutes),
                        ),
                        onChapters: widget.onSelectChapter == null
                            ? null
                            : _openChapters,
                      ),
                      const SizedBox(height: 8),
                    ] else ...[
                      GestureDetector(
                        key: const ValueKey('audiobook-controls-peek'),
                        onTap: _toggleControls,
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8, top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.surface2.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(Icons.keyboard_arrow_up_rounded, size: 16, color: AppColors.textSecondary),
                              SizedBox(width: 4),
                              Text(
                                'Controls',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _chapterLabel(int index) {
    final labels = _activeChapterLabels;
    if (index >= 0 && index < labels.length) {
      return labels[index];
    }
    return 'Chapter ${index + 1}';
  }
}

/// Sleep timer steps. Zero is off, and -1 means end of chapter.
const List<int> _kSleepCycle = <int>[0, 15, 30, 60, -1];

int _nextSleep(int current) {
  final at = _kSleepCycle.indexOf(current);
  if (at == -1) return _kSleepCycle[1];
  return _kSleepCycle[(at + 1) % _kSleepCycle.length];
}

class _BoxProgressBorderPainter extends CustomPainter {
  const _BoxProgressBorderPainter({
    required this.progress,
    required this.accentColor,
    required this.radius,
  });

  final double progress;
  final Color accentColor;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(1, 1, size.width - 2, size.height - 2);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // Subtle background perimeter border
    final bgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.white.withValues(alpha: 0.08);
    canvas.drawRRect(rrect, bgPaint);

    if (progress <= 0) return;

    // Glowing progress stroke along the RRect path
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..color = accentColor.withValues(alpha: 0.35);

    final fillPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = accentColor;

    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      final extract = metric.extractPath(0.0, metric.length * progress.clamp(0.0, 1.0));
      canvas.drawPath(extract, glowPaint);
      canvas.drawPath(extract, fillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BoxProgressBorderPainter old) =>
      old.progress != progress || old.accentColor != accentColor || old.radius != radius;
}

class _CoverSlot extends StatelessWidget {
  const _CoverSlot({
    super.key,
    required this.cover,
    required this.chapterNumber,
    required this.showChapterNumber,
    required this.onTap,
    this.onLongPress,
  });

  final String? cover;
  final String chapterNumber;
  final bool showChapterNumber;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final hasCover = cover != null && cover!.isNotEmpty;
    return SizedBox(
      width: 72,
      height: 72,
      child: Material(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('audiobook-cover'),
          onTap: onTap,
          onLongPress: onLongPress,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (child, anim) =>
                FadeTransition(opacity: anim, child: ScaleTransition(scale: anim, child: child)),
            child: showChapterNumber
                ? Container(
                    key: const ValueKey('cover-ch-num'),
                    decoration: BoxDecoration(
                      color: AppColors.surface2,
                      border: Border.all(color: AppColors.accent, width: 1.8),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'CH',
                          style: TextStyle(
                            color: AppColors.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            chapterNumber,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Container(
                    key: const ValueKey('cover-art-box'),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white12, width: 1.5),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: hasCover
                          ? CachedNetworkImage(
                              imageUrl: cover!,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => const Icon(
                                Icons.menu_book_rounded,
                                size: 30,
                                color: AppColors.textTertiary,
                              ),
                            )
                          : const Center(
                              child: Icon(
                                Icons.menu_book_rounded,
                                size: 30,
                                color: AppColors.textTertiary,
                              ),
                            ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _TitleProgressBox extends StatelessWidget {
  const _TitleProgressBox({
    super.key,
    required this.chapterTitle,
    required this.bookTitle,
    required this.index,
    required this.total,
    required this.scrubbing,
    required this.rate,
    required this.sleepMinutes,
    required this.sentences,
    this.onOpenChapters,
    required this.onDoubleTap,
    required this.onScrubStart,
    required this.onScrubUpdate,
    required this.onScrubEnd,
    required this.onScrubCancel,
  });

  final String chapterTitle;
  final String bookTitle;
  final int index;
  final int total;
  final bool scrubbing;
  final double rate;
  final int sleepMinutes;
  final List<TtsSentenceView> sentences;
  final VoidCallback? onOpenChapters;
  final VoidCallback onDoubleTap;
  final ValueChanged<int> onScrubStart;
  final ValueChanged<int> onScrubUpdate;
  final ValueChanged<int> onScrubEnd;
  final VoidCallback onScrubCancel;

  String? get _remaining {
    if (sentences.isEmpty) return null;
    var words = 0;
    for (var i = index; i < sentences.length; i++) {
      words += sentences[i].text.trim().split(RegExp(r'\s+')).length;
    }
    final minutes = words / (_wordsPerMinuteAt1x * (rate <= 0 ? 1 : rate));
    if (minutes < 1) return '<1 min left';
    return '~${minutes.round()} min left';
  }

  int _indexAt(Offset local, Size size) {
    if (total <= 1) return 0;
    final fraction = (local.dx / size.width).clamp(0.0, 1.0);
    return (fraction * total).floor().clamp(0, total - 1);
  }

  @override
  Widget build(BuildContext context) {
    final progress = total <= 0 ? 0.0 : ((index + 1) / total).clamp(0.0, 1.0);
    final percent = (progress * 100).round();
    final remaining = _remaining;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, 72);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: onDoubleTap,
          onPanDown: (d) => onScrubStart(_indexAt(d.localPosition, size)),
          onPanUpdate: (d) => onScrubUpdate(_indexAt(d.localPosition, size)),
          onPanEnd: (_) => onScrubEnd(index),
          onPanCancel: onScrubCancel,
          child: SizedBox(
            height: 72,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _BoxProgressBorderPainter(
                      progress: progress,
                      accentColor: AppColors.accent,
                      radius: 16,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface2.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    child: LayoutBuilder(
                      builder: (context, c) {
                        return SizedBox(
                          width: c.maxWidth,
                          height: c.maxHeight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: SizedBox(
                              width: c.maxWidth,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          chapterTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      if (onOpenChapters != null)
                                        GestureDetector(
                                          key: const ValueKey('audiobook-open-chapters'),
                                          onTap: onOpenChapters,
                                          child: Padding(
                                            padding: const EdgeInsets.only(left: 4),
                                            child: Icon(
                                              Icons.format_list_bulleted_rounded,
                                              size: 15,
                                              color: AppColors.accent.withValues(alpha: 0.8),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    bookTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      children: [
                                        Text(
                                          scrubbing ? 'Jump to' : 'Sentence',
                                          style: TextStyle(
                                            color: scrubbing ? AppColors.accent : AppColors.textSecondary,
                                            fontSize: 11,
                                          ),
                                        ),
                                        Text(
                                          ' ${index + 1}',
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (total > 0)
                                          Text(
                                            ' / $total',
                                            style: const TextStyle(
                                              color: AppColors.textTertiary,
                                              fontSize: 10,
                                            ),
                                          ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '$percent%',
                                          style: TextStyle(
                                            color: AppColors.accent,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (remaining != null) ...[
                                          const SizedBox(width: 4),
                                          Text(
                                            '· $remaining',
                                            style: const TextStyle(
                                              color: AppColors.textTertiary,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                        if (sleepMinutes != 0) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: AppColors.accent.withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              sleepMinutes == -1 ? '⏳ End' : '⏳ ${sleepMinutes}m',
                                              style: TextStyle(
                                                color: AppColors.accent,
                                                fontSize: 9,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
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
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
/// The chapter's whole transcript, with the sentence being spoken held in the
/// middle of the screen.
///
/// This is what the old lyrics page was, and it is deliberately unchanged by
/// the merge. An earlier pass replaced it with five lines either side of the
/// spoken sentence on the theory that reading along only needs the
/// neighbourhood - and that version was worse to read: one line per sentence,
/// no way to see where in the chapter you are, and no way to find a line you
/// half remember without dragging a five-item list.
///
/// The auto-follow is the whole reason it works. A lazily built list has no
/// context for a line it has never laid out, so a sentence near the end of a
/// long chapter cannot simply be measured - there is nothing to measure. So this
/// converges instead: jump to an estimate, which builds the line, then correct
/// using the average height of the lines that are now genuinely on screen, and
/// repeat.
///
/// The correction matters. Estimating from character counts alone assumes a
/// font's average glyph width, and a wider font - a bold face, a large system
/// text scale - makes every guess short and the target lands further and
/// further below the viewport.
class _Transcript extends StatefulWidget {
  const _Transcript({
    required this.sentences,
    required this.current,
    required this.onPick,
    this.controlsVisible = false,
  });

  final List<TtsSentenceView> sentences;
  final int current;
  final ValueChanged<int> onPick;
  final bool controlsVisible;

  @override
  State<_Transcript> createState() => _TranscriptState();
}

class _TranscriptState extends State<_Transcript> {
  final _scroll = ScrollController();
  final _keys = <int, GlobalKey>{};
  int _lastRevealed = -1;

  // Shared by the real rows and by [_estimateExtent], so the estimate cannot
  // drift away from the layout it is estimating.
  static const double _rowPadding = 4;
  static const double _gutter = 20;
  static const double _fontIdle = 14.5;
  static const double _fontActive = 16.5;
  static const double _lineHeight = 1.48;

  /// How many frames one reveal may spend converging. Generous on purpose: the
  /// first open usually spends the first frame waiting for the list to attach,
  /// and a budget sized for the steady state runs out exactly when the reader
  /// most needs the view to move.
  static const int _maxRevealAttempts = 12;

  /// Space above the first sentence and below the last, as a fraction of the
  /// screen. Top padding is kept compact so sentences immediately fill the top
  /// space below the header without dead emptiness.
  static const double _padTopFraction = 0.008;
  static const double _padBottomControlsVisible = 0.30;
  static const double _padBottomControlsHidden = 0.08;

  @override
  void initState() {
    super.initState();
    // Built fresh every time this is opened, and didUpdateWidget does not fire
    // for a widget's own first build. Without this the view opened at the top
    // of the chapter and the reader had to scroll to find the sentence being
    // read.
    _revealCurrent();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _Transcript old) {
    super.didUpdateWidget(old);
    if (widget.current != _lastRevealed) _revealCurrent();
  }

  void _revealCurrent() {
    final index = widget.current;
    if (index == _lastRevealed) return;
    _lastRevealed = index;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(index));
  }

  /// Puts sentence [index] in the middle of the view.
  void _reveal(int index) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _step(index, 0));
  }

  void _step(int index, int attempt) {
    if (!mounted || attempt > _maxRevealAttempts) return;

    // Built, and therefore measurable: hand it to the viewport, which puts it
    // in the middle and finishes the job.
    final ctx = _keys[index]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.28,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    // Not built yet, so make it build. Jumping to where the row ought to be
    // lays it out; the next frame can then measure it and correct.
    //
    // Neither "no scroll position yet" nor "already at the target offset" ends
    // the search. Both used to clear the guard and give up, and both are the
    // normal state of affairs on the first frame of a freshly opened
    // transcript: nothing had attached yet, so the reveal was abandoned, the
    // chapter stayed at its top, and the view only started following the voice
    // once the reader had scrolled - which is also what laid out the rows the
    // second attempt needed.
    if (_scroll.hasClients) {
      final position = _scroll.position;
      final average = _measuredAverageExtent() ?? _estimateExtent(index);
      final viewport = MediaQuery.sizeOf(context).height;
      final top = viewport * _padTopFraction;
      final target = (top + average * index - viewport * 0.28).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if ((target - position.pixels).abs() > 1) _scroll.jumpTo(target);
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _step(index, attempt + 1),
    );
  }

  /// Average height of the rows currently laid out, or null when nothing has
  /// been built yet.
  double? _measuredAverageExtent() {
    var total = 0.0;
    var count = 0;
    for (final key in _keys.values) {
      final ctx = key.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject();
      if (box is RenderBox && box.hasSize && box.size.height > 0) {
        total += box.size.height;
        count++;
      }
    }
    return count == 0 ? null : total / count;
  }

  /// First-guess height of a row, from its text. Only a starting point;
  /// [_measuredAverageExtent] replaces it as soon as any real row has laid out.
  double _estimateExtent(int index) {
    final sentences = widget.sentences;
    final text = index < sentences.length ? sentences[index].text.trim() : '';
    final width = MediaQuery.sizeOf(context).width - _gutter * 2;
    final perLine = math.max(8.0, width / (_fontIdle * 0.52));
    final lines = text.isEmpty ? 1 : (text.length / perLine).ceil();
    return lines * _fontIdle * _lineHeight + _rowPadding * 2;
  }

  @override
  Widget build(BuildContext context) {
    final sentences = widget.sentences;
    _keys.removeWhere((i, _) => i >= sentences.length);
    if (sentences.isEmpty) {
      return const Center(
        child: Text(
          'No transcript available yet',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    final viewport = MediaQuery.sizeOf(context).height;
    final top = viewport * _TranscriptState._padTopFraction;
    final list = ListView.builder(
      key: const ValueKey('audiobook-transcript'),
      controller: _scroll,
      padding: EdgeInsets.only(
        top: top,
        bottom: viewport *
            (widget.controlsVisible
                ? _TranscriptState._padBottomControlsVisible
                : _TranscriptState._padBottomControlsHidden),
        left: _gutter,
        right: _gutter,
      ),
      itemCount: sentences.length,
      itemBuilder: (context, i) {
        final active = i == widget.current;
        return GestureDetector(
          key: _keys.putIfAbsent(i, GlobalKey.new),
          behavior: HitTestBehavior.opaque,
          onTap: active ? null : () => widget.onPick(i),
          child: Padding(
            // A second, stable key alongside the measurement key: the
            // GlobalKey moves with the row it is attached to, and a test - or a
            // future gesture aimed at one sentence - needs to name a row by
            // index.
            key: ValueKey('audiobook-row-$i'),
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              margin: EdgeInsets.symmetric(vertical: active ? 4 : 2, horizontal: 4),
              padding: EdgeInsets.symmetric(
                vertical: active ? 6 : _rowPadding,
                horizontal: active ? 10 : 4,
              ),
              decoration: BoxDecoration(
                color: active
                    ? AppColors.accent.withValues(alpha: 0.16)
                    : Colors.transparent,
                border: active
                    ? Border.all(color: AppColors.accent.withValues(alpha: 0.35), width: 1.2)
                    : null,
                borderRadius: BorderRadius.circular(10),
              ),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: active
                      ? Colors.white
                      : (i < widget.current
                          ? Colors.white.withValues(alpha: 0.55)
                          : Colors.white.withValues(alpha: 0.88)),
                  fontSize: active ? _fontActive : _fontIdle,
                  height: _lineHeight,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                  letterSpacing: active ? -0.1 : 0.0,
                ),
                child: Text(
                  sentences[i].text,
                ),
              ),
            ),
          ),
        );
      },
    );

    return ShaderMask(
      shaderCallback: (Rect bounds) {
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black,
            Colors.black,
            Colors.transparent,
          ],
          stops: [0.0, 0.02, 0.94, 1.0],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: list,
    );
  }
}

/// The one row of transport, plus the chapter list behind its first button.
class _PlayerBar extends StatelessWidget {
  const _PlayerBar({
    required this.canPreviousChapter,
    required this.canNextChapter,
    required this.onPreviousChapter,
    required this.onNextChapter,
    required this.onBack,
    required this.onForward,
    required this.onPlayPause,
    required this.playing,
    required this.rate,
    required this.sleepMinutes,
    required this.onRate,
    required this.onSleep,
    required this.onChapters,
  });

  final bool canPreviousChapter;
  final bool canNextChapter;
  final VoidCallback onPreviousChapter;
  final VoidCallback onNextChapter;
  final VoidCallback? onBack;
  final VoidCallback? onForward;
  final VoidCallback onPlayPause;
  final bool playing;
  final double rate;
  final int sleepMinutes;
  final VoidCallback onRate;
  final VoidCallback onSleep;
  final VoidCallback? onChapters;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      child: Row(
        children: [
          _BarButton(
            key: const ValueKey('audiobook-chapters'),
            icon: Icons.list_rounded,
            tooltip: 'Chapters',
            onTap: onChapters,
          ),
          _BarButton(
            key: const ValueKey('audiobook-prev-chapter'),
            icon: Icons.skip_previous_rounded,
            tooltip: 'Previous chapter',
            onTap: canPreviousChapter ? onPreviousChapter : null,
          ),
          _BarButton(
            key: const ValueKey('audiobook-minus-sentence'),
            icon: Icons.chevron_left_rounded,
            tooltip: 'Back one sentence',
            onTap: onBack,
          ),
          Expanded(
            child: Center(
              child: _PlayButton(
                key: const ValueKey('audiobook-play'),
                playing: playing,
                onTap: onPlayPause,
              ),
            ),
          ),
          _BarButton(
            key: const ValueKey('audiobook-plus-sentence'),
            icon: Icons.chevron_right_rounded,
            tooltip: 'Forward one sentence',
            onTap: onForward,
          ),
          _BarButton(
            key: const ValueKey('audiobook-next-chapter'),
            icon: Icons.skip_next_rounded,
            tooltip: 'Next chapter',
            onTap: canNextChapter ? onNextChapter : null,
          ),
          _BarButton(
            key: const ValueKey('audiobook-speed'),
            label: sleepMinutes == 0
                ? '${rate.toStringAsFixed(rate == rate.roundToDouble() ? 0 : 1)}x'
                : (sleepMinutes == -1 ? 'End' : '${sleepMinutes}m'),
            tooltip: sleepMinutes == 0
                ? 'Speed · long-press for the sleep timer'
                : (sleepMinutes == -1
                    ? 'Sleep: End of chapter · long-press to change'
                    : 'Sleep: ${sleepMinutes}m · long-press to change'),
            onTap: onRate,
            onLongPress: onSleep,
          ),
        ],
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    super.key,
    required this.tooltip,
    this.icon,
    this.label,
    this.onTap,
    this.onLongPress,
  });

  final String tooltip;
  final IconData? icon;
  final String? label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          onTap: onTap,
          onLongPress: onLongPress,
          radius: 22,
          child: SizedBox(
            height: 48,
            child: Center(
              child: label != null
                  ? Text(
                      label!,
                      style: TextStyle(
                        color: enabled
                            ? AppColors.textSecondary
                            : AppColors.textTertiary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    )
                  : Icon(
                      icon,
                      size: 23,
                      color: enabled
                          ? AppColors.textSecondary
                          : AppColors.textTertiary,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({super.key, required this.playing, required this.onTap});

  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: playing ? 'Pause' : 'Play',
      child: InkResponse(
        radius: 30,
        onTap: onTap,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
          child: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: 30,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _ChapterSheet extends StatelessWidget {
  const _ChapterSheet({
    required this.labels,
    required this.titles,
    required this.current,
    required this.onShuffle,
  });

  final List<String> labels;
  final List<String> titles;
  final int current;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Chapters',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const ValueKey('audiobook-shuffle'),
                    onPressed: onShuffle,
                    icon: const Icon(Icons.shuffle_rounded, size: 18),
                    label: const Text('Random'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.accent,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: labels.length,
                itemBuilder: (context, i) => InkWell(
                  key: ValueKey('audiobook-chapter-$i'),
                  onTap: () => Navigator.of(context).pop(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 36,
                          child: Text(
                            labels[i],
                            style: TextStyle(
                              color: i == current
                                  ? AppColors.accent
                                  : AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            i < titles.length ? titles[i] : '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: i == current
                                  ? AppColors.accent
                                  : AppColors.textPrimary,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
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

/// The cover, blurred and dimmed, behind everything.
///
/// In a [RepaintBoundary] so a repaint never re-runs the blur.
class _BlurredBackdrop extends StatelessWidget {
  const _BlurredBackdrop({this.cover});

  final String? cover;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (cover != null && cover!.isNotEmpty)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 46, sigmaY: 46),
              child: CachedNetworkImage(
                imageUrl: cover!,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.bg.withValues(alpha: 0.80),
                  AppColors.bg.withValues(alpha: 0.93),
                  AppColors.bg,
                ],
                stops: const [0, 0.45, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
