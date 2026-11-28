import 'package:flutter/material.dart';

import 'poster_card.dart';

/// A poster card with a giant stylized outline rank number (1, 2, 3...)
/// overlapping its left edge — inspired by the Netflix / Webtoon Top 10 design.
class RankedPosterCard extends StatelessWidget {
  const RankedPosterCard({
    super.key,
    required this.rank,
    required this.title,
    this.imageUrl,
    this.headers,
    this.onTap,
    this.onLongPress,
    this.qualityBadge,
    this.scoreBadge,
    this.dubBadge,
    this.cardWidth = 100,
    this.numberWidth = 58,
  });

  /// 1-based rank position (1, 2, 3...).
  final int rank;

  final String title;
  final String? imageUrl;
  final Map<String, String>? headers;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? qualityBadge;
  final int? scoreBadge;
  final String? dubBadge;

  /// Width of the poster thumbnail itself.
  final double cardWidth;

  /// Width allocated to the outline rank number.
  final double numberWidth;

  @override
  Widget build(BuildContext context) {
    final isDoubleDigit = rank >= 10;
    final fontSize = isDoubleDigit ? 82.0 : 104.0;
    final letterSpacing = isDoubleDigit ? -8.0 : -6.0;

    return SizedBox(
      width: numberWidth + cardWidth,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomLeft,
        children: [
          // ── Giant Stylized Outlined Rank Number ─────────────────────────
          Positioned(
            left: 0,
            bottom: 24, // Aligns above the 2-line title of the poster card
            width: numberWidth + 14, // Slight overlap behind the poster
            child: Semantics(
              label: 'Rank $rank',
              container: true,
              excludeSemantics: true,
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  // Outer stroke
                  Text(
                    '$rank',
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w900,
                      height: 0.78,
                      letterSpacing: letterSpacing,
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 3.2
                        ..color = const Color(0xFF8A93AA),
                    ),
                  ),
                  // Inner deep fill
                  Text(
                    '$rank',
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w900,
                      height: 0.78,
                      letterSpacing: letterSpacing,
                      color: const Color(0xFF0D0D16),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Poster Card (shifted right to leave room for the number) ───
          Positioned(
            left: numberWidth,
            right: 0,
            top: 0,
            bottom: 0,
            child: PosterCard(
              title: title,
              imageUrl: imageUrl,
              headers: headers,
              cellWidth: cardWidth,
              qualityBadge: qualityBadge,
              scoreBadge: scoreBadge,
              dubBadge: dubBadge,
              onTap: onTap,
              onLongPress: onLongPress,
            ),
          ),
        ],
      ),
    );
  }
}
