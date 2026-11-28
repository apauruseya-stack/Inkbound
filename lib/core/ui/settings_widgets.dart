import 'package:flutter/material.dart';

import '../app_mode.dart';
import '../di/injector.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../tv/tv_back_button.dart';
import '../tv/tv_list_focusable.dart';
import 'aura_chrome.dart';

/// Compact, sleek app bar for pushed settings/sub screens — frosted glass back
/// pill on phone and clean hairline, keeping TV [TvBackButton] intact.
PreferredSizeWidget settingsAppBar(
  String title, {
  List<Widget>? actions,
  bool showBack = true,
}) {
  final tvBack = showBack && _isTvDevice();
  return AppBar(
    titleSpacing: tvBack ? 8 : (showBack ? 8 : 16),
    leadingWidth: showBack && !tvBack ? 58 : null,
    automaticallyImplyLeading: false,
    toolbarHeight: tvBack ? 72 : 60,
    leading: showBack && !tvBack
        ? Builder(
            builder: (context) => Center(
              child: AuraActionPill(
                icon: Icons.arrow_back_ios_new_rounded,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                margin: const EdgeInsets.only(left: 12),
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
          )
        : null,
    title: tvBack
        ? Row(
            children: [
              const TvBackButton(),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: AppText.barTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          )
        : Text(
            title,
            style: AppText.barTitle.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.35,
            ),
          ),
    actions: actions,
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(1),
      child: Divider(
        height: 1,
        thickness: 1,
        color: Colors.white.withValues(alpha: 0.06),
      ),
    ),
  );
}

bool _isTvDevice() => sl.isRegistered<AppMode>() && sl<AppMode>().isTv;

/// One settings list row inside a [SettingsCard]: a rounded tinted icon tile +
/// title with an optional description under it + trailing chevron / switch /
/// value. Set [destructive] for the danger tint, or [iconAccent] to tint the
/// icon tile with the accent (used for a card's lead row).
///
/// On TV, tappable rows are wrapped in [TvListFocusable] (white pill) so D-pad
/// focus sits on top of the opaque card — bare [InkWell] focus is invisible.
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.subtitleMaxLines = 1,
    this.iconAccent = false,
    this.autofocus = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// Max description lines before ellipsis. Default 1 (compact tile); pass null
  /// to let a long description wrap fully (used by toggle rows).
  final int? subtitleMaxLines;

  /// Rendered on the right. When null and [onTap] is set, a chevron is
  /// drawn instead.
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Renders the icon + title in the coral danger tint.
  final bool destructive;

  /// Accent-tint the icon tile (a card's lead row).
  final bool iconAccent;

  /// TV only: land D-pad focus here first (typically the first row on a page).
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final isTv = _isTvDevice();
    final tap = onTap;

    if (isTv && tap != null) {
      return TvListFocusable(
        autofocus: autofocus,
        semanticLabel: title,
        onTap: tap,
        child: ExcludeSemantics(
          child: _row(
            // Row activation owns the tap; disable InkWell under the focusable.
            onTap: null,
            // Switch / chevron must not steal D-pad traversal.
            wrapTrailing: true,
          ),
        ),
      );
    }

    return _row(onTap: tap, wrapTrailing: false);
  }

  Widget _row({required VoidCallback? onTap, required bool wrapTrailing}) {
    final fg = destructive ? AppColors.accent : null;
    final accented = destructive || iconAccent;

    Widget? trailingWidget;
    if (trailing != null) {
      // Switches / custom trailings must not steal D-pad traversal on TV.
      trailingWidget = wrapTrailing ? ExcludeFocus(child: trailing!) : trailing;
    } else if (this.onTap != null) {
      trailingWidget = const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textTertiary,
        size: 20,
      );
    }

    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: accented
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.accent.withValues(alpha: 0.24),
                        AppColors.accent.withValues(alpha: 0.10),
                      ],
                    )
                  : null,
              color: accented ? null : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: accented
                    ? AppColors.accent.withValues(alpha: 0.28)
                    : Colors.white.withValues(alpha: 0.07),
                width: 1,
              ),
            ),
            child: Icon(
              icon,
              color: accented ? AppColors.accent : AppColors.textSecondary,
              size: 19,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppText.headline.copyWith(
                    color: fg ?? AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 15.5,
                    letterSpacing: -0.15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2.5),
                  Text(
                    subtitle!,
                    style: AppText.caption.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 12.6,
                    ),
                    maxLines: subtitleMaxLines,
                    overflow: subtitleMaxLines == null
                        ? TextOverflow.clip
                        : TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (trailingWidget != null) ...[
            const SizedBox(width: 12),
            trailingWidget,
          ],
        ],
      ),
    );

    if (onTap == null) return body;

    return InkWell(
      onTap: onTap,
      splashColor: AppColors.accent.withValues(alpha: 0.08),
      highlightColor: AppColors.accent.withValues(alpha: 0.04),
      child: body,
    );
  }
}

/// Groups its rows into one rounded surface card with inset hairline dividers
/// between them (iOS-grouped style). Category separation comes from the
/// [SettingsSectionLabel] above it.
///
/// On TV, [clipBehavior] is [Clip.none] so [TvListFocusable] / [TvFocusable]
/// focus chrome is not cropped at the card edges (phone keeps antiAlias so
/// Material ripples stay rounded).
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children, this.margin});

  final List<Widget> children;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final isTv = _isTvDevice();
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Padding(
            // Inset past the 38px icon tile so the divider starts at the text.
            padding: const EdgeInsets.only(left: 67),
            child: Divider(
              height: 1,
              thickness: 1,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
        );
      }
      rows.add(children[i]);
    }
    return Container(
      margin:
          margin ??
          (isTv
              ? const EdgeInsets.fromLTRB(28, 0, 20, 0)
              : const EdgeInsets.fromLTRB(16, 0, 16, 0)),
      // TV focus pills/borders paint outside the row bounds — do not clip.
      clipBehavior: isTv ? Clip.none : Clip.antiAlias,
      decoration: BoxDecoration(
        // Elevated Midnight Ink card surface with a subtle glass hairline border
        // on phone; TV keeps its clean matte card behind D-pad focus pills.
        color: isTv
            ? AppColors.settingsCard
            : Color.lerp(AppColors.bg, AppColors.surface, 0.78)!,
        borderRadius: BorderRadius.circular(isTv ? 16 : 18),
        border: isTv
            ? null
            : Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
      ),
      // Tiny inset so first/last pill fills aren't flush against the card edge.
      padding: isTv ? const EdgeInsets.symmetric(vertical: 4) : EdgeInsets.zero,
      child: Column(mainAxisSize: MainAxisSize.min, children: rows),
    );
  }
}

/// Material-You category header: a small uppercase accent label above a
/// [SettingsCard]. No divider — the boxed cards separate the groups.
class SettingsSectionLabel extends StatelessWidget {
  const SettingsSectionLabel(
    this.label, {
    super.key,
    this.first = false,
    this.muted = false,
  });
  final String label;

  /// The topmost section: tighter top padding.
  final bool first;

  /// Render in a quiet grey instead of the accent — for showcase screens (the
  /// About page) where accent-on-everything reads busy.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, first ? 4 : 22, 22, 9),
      child: Row(
        children: [
          if (!muted) ...[
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
              ),
            ),
          ],
          Expanded(
            child: Text(
              label.toUpperCase(),
              style: TextStyle(
                fontFamily: AppText.fontFamily,
                fontFamilyFallback: AppText.fontFamilyFallback,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
                color: muted ? AppColors.textTertiary : AppColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
