import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'image_fade.dart';
import '../aniyomi/aniyomi_image_provider.dart';
import '../mihon/mihon_image_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Landscape (16:9) "Continue Watching" card — the episode thumbnail with the
/// title + episode label overlaid bottom-left on a scrim, and a resume progress
/// bar pinned to the base. Used only in the home Continue Watching row.
///
/// No [BackdropFilter]. Image decoded at display size via [memCacheWidth].
class ContinueCard extends StatefulWidget {
  const ContinueCard({
    super.key,
    required this.title,
    this.imageUrl,
    this.headers,
    required this.progress,
    this.subtitle,
    this.onTap,
    this.onLongPress,
    this.cellWidth = 140,
  });

  final String title;
  final String? imageUrl;
  final Map<String, String>? headers;

  /// Playback progress in [0, 1].
  final double progress;

  final String? subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double cellWidth;

  @override
  State<ContinueCard> createState() => _ContinueCardState();
}

class _ContinueCardState extends State<ContinueCard> {
  bool _pressed = false;

  void _handleTapDown(TapDownDetails _) => setState(() => _pressed = true);
  void _handleTapUp(TapUpDetails _) => setState(() => _pressed = false);
  void _handleTapCancel() => setState(() => _pressed = false);

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final memW = (widget.cellWidth * dpr).round();
    final p = widget.progress.clamp(0.0, 1.0);

    return RepaintBoundary(
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // ── Landscape art (fills the 16:9 cell) ─────────────────────
                if (widget.imageUrl == null || widget.imageUrl!.isEmpty)
                  ColoredBox(color: AppColors.surface2)
                else if (widget.headers?['x-ani-src'] != null ||
                    widget.headers?['x-mihon-src'] != null)
                  // Cloudflare-walled Aniyomi/Mihon image — load via the source's
                  // native client instead of CachedNetworkImage.
                  Image(
                    image: ResizeImage(
                      widget.headers?['x-ani-src'] != null
                          ? AniyomiImage(
                              int.parse(widget.headers!['x-ani-src']!),
                              widget.imageUrl!,
                            )
                          : MihonImage(
                              int.parse(widget.headers!['x-mihon-src']!),
                              widget.imageUrl!,
                            ),
                      width: memW,
                    ),
                    fit: BoxFit.cover,
                    frameBuilder: imageFadeIn,
                    errorBuilder: (context, err, st) =>
                        ColoredBox(color: AppColors.surface2),
                  )
                else
                  CachedNetworkImage(
                    imageUrl: widget.imageUrl!,
                    httpHeaders: widget.headers,
                    memCacheWidth: memW,
                    fit: BoxFit.cover,
                    fadeInDuration: const Duration(milliseconds: 180),
                    placeholder: (context, url) =>
                        ColoredBox(color: AppColors.surface2),
                    errorWidget: (context, url, err) =>
                        ColoredBox(color: AppColors.surface2),
                  ),

                // ── Bottom scrim so the title/episode stay legible ──────────
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.center,
                      colors: [Color(0xD9000000), Color(0x00000000)],
                    ),
                  ),
                ),

                // ── Title + episode label, bottom-left (above the bar) ──────
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 9,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (widget.subtitle != null &&
                          widget.subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(
                          widget.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(
                            color: Colors.white.withValues(alpha: 0.75),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // ── Resume progress bar pinned to the base ──────────────────
                // FractionallySizedBox (not Expanded/flex) so 0% and 100% both
                // render without an assertion.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 4,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: p,
                        child: ColoredBox(color: AppColors.accent),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Portrait (128x192) "Continue Reading" card — full cover art with a dark
/// gradient scrim, floating glass chapter badge, play icon, and bottom title
/// with progress bar and percentage — inspired by the reimagined Home mockup.
class ContinueReadingCard extends StatefulWidget {
  const ContinueReadingCard({
    super.key,
    required this.title,
    this.imageUrl,
    this.headers,
    required this.progress,
    this.subtitle,
    this.onTap,
    this.onLongPress,
    this.cellWidth = 128,
  });

  final String title;
  final String? imageUrl;
  final Map<String, String>? headers;

  /// Read progress in [0, 1].
  final double progress;

  final String? subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double cellWidth;

  @override
  State<ContinueReadingCard> createState() => _ContinueReadingCardState();
}

class _ContinueReadingCardState extends State<ContinueReadingCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final memW = (widget.cellWidth * dpr).round();
    final p = widget.progress.clamp(0.0, 1.0);
    final sub = widget.subtitle;
    final pct = (p * 100).round();

    return RepaintBoundary(
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Full cover art
                  _cover(memW),

                  // Atmospheric dark gradient scrim
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.35, 0.7, 1.0],
                        colors: [
                          Color(0x20000000),
                          Color(0x00000000),
                          Color(0x9905060E),
                          Color(0xF005060E),
                        ],
                      ),
                    ),
                  ),

                  // Top-left floating glass badge: ● Ch. X
                  if (sub != null && sub.isNotEmpty)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF5CE6A8),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              sub,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Top-right floating glass circle with play/read icon
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                          width: 1,
                        ),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),

                  // Bottom content: Title + progress bar + percentage
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            height: 1.15,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2.5),
                                child: SizedBox(
                                  height: 4,
                                  child: LinearProgressIndicator(
                                    value: p,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.25),
                                    valueColor: const AlwaysStoppedAnimation(
                                      Color(0xFF8AB4FF),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$pct%',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cover(int memW) {
    final url = widget.imageUrl;
    if (url == null || url.isEmpty) {
      return ColoredBox(color: AppColors.surface);
    }
    if (widget.headers?['x-ani-src'] != null ||
        widget.headers?['x-mihon-src'] != null) {
      return Image(
        image: ResizeImage(
          widget.headers?['x-ani-src'] != null
              ? AniyomiImage(int.parse(widget.headers!['x-ani-src']!), url)
              : MihonImage(int.parse(widget.headers!['x-mihon-src']!), url),
          width: memW,
        ),
        fit: BoxFit.cover,
        frameBuilder: imageFadeIn,
        errorBuilder: (_, _, _) => ColoredBox(color: AppColors.surface),
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      httpHeaders: widget.headers,
      memCacheWidth: memW,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 180),
      placeholder: (_, _) => ColoredBox(color: AppColors.surface),
      errorWidget: (_, _, _) => ColoredBox(color: AppColors.surface),
    );
  }
}
