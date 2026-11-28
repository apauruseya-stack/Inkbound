import 'package:flutter/material.dart';

abstract class AppColors {
  /// The default obsidian canvas (matches Inkbound Aura).
  static const Color defaultBg = Color(0xFF07080D);

  static const Color defaultSurface = Color(0xFF141724);
  static const Color defaultSurface2 = Color(0xFF1C2032);

  /// Background + card surfaces. Runtime-mutable for the AMOLED (pure-black)
  /// toggle: set by [ThemeController] at startup. AMOLED darkens all three so
  /// the whole app reads near-black on OLED.
  static Color bg = defaultBg;
  static Color surface = defaultSurface;
  static Color surface2 = defaultSurface2;

  /// Settings card fill — a dark step just above [bg] (darker than [surface]),
  /// so the card reads as a subtle dark container.
  static Color get settingsCard => Color.lerp(bg, surface, 0.5)!;
  static const textPrimary = Color(0xFFF7F8FC);
  static const textSecondary = Color(0xFFAEB4C8);
  static const textTertiary = Color(0xFF6B7188);
  static const hairline = Color(0x14FFFFFF);

  /// Warm editorial amber & deep indigo signature accents shared with Home & Studio.
  static const Color auraAmber = Color(0xFFF5B041);
  static const Color auraIndigo = Color(0xFF7B72FF);
  static const Color auraSage = Color(0xFF3EE0A5);

  /// The original coral-red signature — the default accent.
  static const Color defaultAccent = Color(0xFFFF4D57);

  /// The app-wide accent. Runtime-mutable so it can be themed: set once at
  /// startup by [ThemeController] and updated when the user picks a new colour.
  /// Defaults to [defaultAccent], so an untouched install looks exactly as
  /// before. NOT `const` — the 24 former const call-sites were de-const'd.
  static Color accent = defaultAccent;

  /// A ~15% tint of [accent] for chips/highlights. Derived so it always tracks
  /// the chosen accent (was the const `0x26FF4D57`).
  static Color get accentSoft => accent.withValues(alpha: 0.15);

  /// Bottom-up scrim for art overlays (obsidian -> transparent).
  static const scrim = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: [Color(0xF207080D), Color(0x0007080D)],
    stops: [0.0, 0.65],
  );

  /// Top-down scrim for hero readability under the status bar.
  static const topScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x9907080D), Color(0x0007080D)],
    stops: [0.0, 0.5],
  );
}
