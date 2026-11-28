import 'package:flutter/material.dart';

import '../../core/app_mode.dart';
import '../../core/di/injector.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/tv/tv_text_field.dart';

/// Whether an extension/plugin row matches a search [query].
///
/// Case-insensitive substring on [name]; a query that exactly equals the
/// row's [lang] code (e.g. "en", "id") also matches. An empty/blank query
/// matches everything.
bool sourceSearchMatches(String query, String name, [String? lang]) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  if (name.toLowerCase().contains(q)) return true;
  return lang != null && lang.trim().toLowerCase() == q;
}

/// The shared search box used by the provider screens (phone + TV).
///
/// Purely presentational: the owning screen holds the [controller] and
/// rebuilds itself from [onChanged].
///
/// On TV this uses [TvTextField] so D-pad focus does **not** raise the
/// leanback IME (a bare [TextField] would steal arrows and open the
/// keyboard the moment focus lands from a source row below). OK/Select
/// opens the keyboard when the user actually wants to type.
class SourcesSearchField extends StatelessWidget {
  const SourcesSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hint = 'Search extensions',
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final isTv = sl.isRegistered<AppMode>() && sl<AppMode>().isTv;
    final fillColor = isTv
        ? AppColors.surface
        : Color.lerp(AppColors.bg, AppColors.surface, 0.85)!;
    final decoration = InputDecoration(
      hintText: hint,
      hintStyle: AppText.body.copyWith(
        color: isTv ? AppColors.textSecondary : AppColors.textTertiary,
      ),
      prefixIcon: Icon(
        Icons.search,
        color: isTv ? AppColors.textSecondary : AppColors.textTertiary,
        size: 20,
      ),
      suffixIcon: controller.text.isEmpty
          ? null
          : Focus(
              canRequestFocus: false,
              skipTraversal: true,
              descendantsAreFocusable: !isTv,
              descendantsAreTraversable: !isTv,
              child: IconButton(
                icon: const Icon(
                  Icons.close,
                  color: AppColors.textSecondary,
                  size: 18,
                ),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
            ),
      isDense: true,
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(isTv ? 12 : 15),
        borderSide: isTv
            ? BorderSide.none
            : BorderSide(color: Colors.white.withValues(alpha: 0.09)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(isTv ? 12 : 15),
        borderSide: isTv
            ? BorderSide.none
            : BorderSide(color: Colors.white.withValues(alpha: 0.09)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(isTv ? 12 : 15),
        borderSide: BorderSide(
          color: isTv
              ? AppColors.accent
              : AppColors.auraAmber.withValues(alpha: 0.55),
          width: isTv ? 1.5 : 1,
        ),
      ),
    );

    if (isTv) {
      return TvTextField(
        controller: controller,
        onChanged: onChanged,
        style: AppText.body,
        cursorColor: AppColors.accent,
        decoration: decoration,
      );
    }

    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: AppText.body.copyWith(color: AppColors.textPrimary),
      cursorColor: AppColors.auraAmber,
      decoration: decoration,
    );
  }
}
