import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../app_mode.dart';
import '../di/injector.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Shared Inkbound Aura chrome primitives so every tab and pushed page matches
/// the Home & Profile ("Inkbound Studio") obsidian-and-glass aesthetic.
///
/// Automatically steps aside for TV layouts ([AppMode.isTv]) so 10-foot UI
/// remains untouched.
class AuraAmbientCanvas extends StatelessWidget {
  const AuraAmbientCanvas({
    super.key,
    required this.child,
    this.glowHeight = 340,
  });

  final Widget child;
  final double glowHeight;

  @override
  Widget build(BuildContext context) {
    final isTv = sl.isRegistered<AppMode>() && sl<AppMode>().isTv;
    if (isTv) return child;
    return Stack(
      children: [
        Positioned(
          top: -80,
          left: -40,
          right: -40,
          height: glowHeight,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.45),
                  radius: 0.95,
                  colors: [
                    AppColors.auraIndigo.withValues(alpha: 0.22),
                    AppColors.auraAmber.withValues(alpha: 0.07),
                    AppColors.bg.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Editorial two-line page header matching Home (`GOOD EVENING / Inkbound`) and
/// Profile (`INKBOUND STUDIO / Settings.`), with optional frosted glass back
/// pill and circular glass action buttons.
class AuraPageHeader extends StatelessWidget {
  const AuraPageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.showBack = false,
    this.onBack,
    this.actions = const [],
    this.bottom,
    this.frosted = false,
    this.scrolled = false,
    this.padding,
  });

  final String eyebrow;
  final String title;
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final Widget? bottom;
  final bool frosted;
  final bool scrolled;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    final headerContent = Padding(
      padding:
          padding ??
          EdgeInsets.fromLTRB(
            showBack ? 12 : 20,
            topPad + 10,
            16,
            bottom == null ? 10 : 8,
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (showBack) ...[
                AuraActionPill(
                  icon: Icons.arrow_back_ios_new_rounded,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  margin: const EdgeInsets.only(right: 12),
                ),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      eyebrow.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppText.fontFamily,
                        fontFamilyFallback: AppText.fontFamilyFallback,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.35,
                        color: AppColors.auraAmber,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppText.fontFamily,
                        fontFamilyFallback: AppText.fontFamilyFallback,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.55,
                        height: 1.1,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              ...actions,
            ],
          ),
          if (bottom != null) ...[
            const SizedBox(height: 10),
            bottom!,
          ],
        ],
      ),
    );

    if (!frosted) return headerContent;

    return RepaintBoundary(
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: scrolled ? 22 : 12,
            sigmaY: scrolled ? 22 : 12,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: AppColors.bg.withValues(alpha: scrolled ? 0.84 : 0.62),
              border: Border(
                bottom: BorderSide(
                  color: scrolled
                      ? Colors.white.withValues(alpha: 0.11)
                      : Colors.white.withValues(alpha: 0.04),
                  width: 0.8,
                ),
              ),
            ),
            child: headerContent,
          ),
        ),
      ),
    );
  }
}

/// 38x38 translucent circular glass icon pill matching `AuraHeaderIconButton`.
class AuraActionPill extends StatelessWidget {
  const AuraActionPill({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badgeDot = false,
    this.accent = false,
    this.margin = const EdgeInsets.only(left: 8),
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool badgeDot;
  final bool accent;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        margin: margin,
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: accent
              ? AppColors.auraIndigo.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.07),
          shape: BoxShape.circle,
          border: Border.all(
            color: accent
                ? AppColors.auraIndigo.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: accent ? AppColors.auraIndigo : AppColors.textPrimary,
                ),
                if (badgeDot)
                  Positioned(
                    top: 7,
                    right: 7,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.auraAmber,
                        shape: BoxShape.circle,
                      ),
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

/// Frosted obsidian search pill matching Profile's `Search settings` field.
class AuraSearchBar extends StatelessWidget {
  const AuraSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.autofocus = false,
    this.prefixIcon = Icons.search_rounded,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 10),
    this.trailing,
  });

  final TextEditingController controller;
  final String hintText;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final bool autofocus;
  final IconData prefixIcon;
  final EdgeInsetsGeometry margin;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.isNotEmpty;
        return Padding(
          padding: margin,
          child: Container(
            height: 46,
            decoration: BoxDecoration(
              color: Color.lerp(AppColors.bg, AppColors.surface, 0.85),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: hasText
                    ? AppColors.auraAmber.withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.09),
                width: 1,
              ),
            ),
            padding: const EdgeInsets.only(left: 14, right: 6),
            child: Row(
              children: [
                Icon(
                  prefixIcon,
                  color: hasText
                      ? AppColors.auraAmber
                      : AppColors.textTertiary,
                  size: 20,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    autofocus: autofocus,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    style: AppText.body.copyWith(color: AppColors.textPrimary),
                    cursorColor: AppColors.auraAmber,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: InputBorder.none,
                      hintText: hintText,
                      hintStyle: AppText.body.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
                if (hasText)
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      controller.clear();
                      onChanged?.call('');
                      onClear?.call();
                    },
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(
                        Icons.close_rounded,
                        color: AppColors.textSecondary,
                        size: 18,
                      ),
                    ),
                  ),
                ?trailing,
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Editorial rounded filter chip matching Home's filter strip (`For You`, etc.).
class AuraFilterPill extends StatelessWidget {
  const AuraFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.margin = const EdgeInsets.only(right: 8),
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.auraAmber
                : Color.lerp(AppColors.bg, AppColors.surface, 0.85),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppColors.auraAmber
                  : Colors.white.withValues(alpha: 0.11),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? Colors.black : AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontFamily: AppText.fontFamily,
                  fontFamilyFallback: AppText.fontFamilyFallback,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  letterSpacing: 0.05,
                  color: selected ? Colors.black : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Elevated Midnight Ink card matching Settings & Home Bento surfaces.
class AuraSurfaceCard extends StatelessWidget {
  const AuraSurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 18,
    this.highlight = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: Color.lerp(AppColors.bg, AppColors.surface, 0.82),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: highlight
              ? AppColors.auraAmber.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );

    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(borderRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: card,
      ),
    );
  }
}
