import 'package:flutter/material.dart';

import '../../core/models/media_detail.dart';
import '../../core/models/media_item.dart';
import '../../core/models/provider_info.dart';
import '../../core/theme/app_text.dart';

/// Inkbound Aura — FAANG-grade editorial design system tokens.
///
/// Combines:
/// - Apple Books (iOS 26 Liquid Glass floating chrome + optical spacing)
/// - Spotify Encore (ambient radial cover glow + persistent mini-player bar)
/// - Readwise Reader (calm editorial hierarchy + tabular progress telemetry)
/// - Netflix Hawkins (theater obsidian stage so cover art carries color)
abstract class AuraTokens {
  // ── Surface Hierarchy ────────────────────────────────────────────────────
  static const Color bg = Color(0xFF07080D);
  static const Color bgElevated = Color(0xFF0E1019);
  static const Color surface = Color(0xFF141724);
  static const Color surface2 = Color(0xFF1C2032);
  static const Color glassFill = Color(0xB8111420);
  static const Color glassBorder = Color(0x1CFFFFFF);
  static const Color glassBorderBright = Color(0x2EFFFFFF);

  // ── Signature Palette ────────────────────────────────────────────────────
  static const Color amber = Color(0xFFF5B041);
  static const Color amberSoft = Color(0x24F5B041);
  static const Color indigo = Color(0xFF7B72FF);
  static const Color indigoSoft = Color(0x247B72FF);
  static const Color sage = Color(0xFF3EE0A5);
  static const Color sageSoft = Color(0x223EE0A5);
  static const Color coral = Color(0xFFFF5A6E);

  // ── Text Hierarchy ───────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFFF7F8FC);
  static const Color textSecondary = Color(0xFFAEB4C8);
  static const Color textTertiary = Color(0xFF6B7188);

  // ── Typography Helpers ───────────────────────────────────────────────────
  static TextStyle display(double size) => TextStyle(
    fontFamily: AppText.fontFamily,
    fontFamilyFallback: AppText.fontFamilyFallback,
    fontSize: size,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    height: 1.08,
    color: textPrimary,
  );

  static TextStyle sectionTitle() => TextStyle(
    fontFamily: AppText.fontFamily,
    fontFamilyFallback: AppText.fontFamilyFallback,
    fontSize: 19,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.35,
    height: 1.15,
    color: textPrimary,
  );

  static TextStyle cardTitle([double size = 13.5]) => TextStyle(
    fontFamily: AppText.fontFamily,
    fontFamilyFallback: AppText.fontFamilyFallback,
    fontSize: size,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.15,
    height: 1.2,
    color: textPrimary,
  );

  static TextStyle label([double size = 12, Color color = textSecondary]) =>
      TextStyle(
        fontFamily: AppText.fontFamily,
        fontFamilyFallback: AppText.fontFamilyFallback,
        fontSize: size,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.05,
        height: 1.2,
        color: color,
      );

  static TextStyle tabular(double size, [Color color = textPrimary]) =>
      TextStyle(
        fontFamily: AppText.fontFamily,
        fontFamilyFallback: AppText.fontFamilyFallback,
        fontSize: size,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: color,
      );
}

/// Curated fallback showcase data used only when a user opens the Aura
/// prototype on a completely empty/unconfigured install (so the prototype
/// always demonstrates rich visuals out of the box). When real source rows or
/// reading history exist, real data always takes priority.
class AuraShowcaseData {
  AuraShowcaseData._();

  static const List<MediaItem> curatedNovels = [
    MediaItem(
      id: 'aura_demo_shadow_slave',
      title: 'Shadow Slave',
      englishTitle: 'Shadow Slave',
      url: 'aura://demo/shadow-slave',
      type: ProviderType.novel,
      sourceId: 'aura_demo',
      score: 98,
      status: MediaStatus.ongoing,
      genres: ['Dark Fantasy', 'Progression', 'Action'],
    ),
    MediaItem(
      id: 'aura_demo_lotm',
      title: 'Lord of Mysteries',
      englishTitle: 'Lord of Mysteries',
      url: 'aura://demo/lord-of-mysteries',
      type: ProviderType.novel,
      sourceId: 'aura_demo',
      score: 97,
      status: MediaStatus.completed,
      genres: ['Mystery', 'Steampunk', 'Fantasy'],
    ),
    MediaItem(
      id: 'aura_demo_ri',
      title: 'Reverend Insanity',
      englishTitle: 'Reverend Insanity',
      url: 'aura://demo/reverend-insanity',
      type: ProviderType.novel,
      sourceId: 'aura_demo',
      score: 96,
      status: MediaStatus.hiatus,
      genres: ['Xianxia', 'Antihero', 'Strategy'],
    ),
    MediaItem(
      id: 'aura_demo_orv',
      title: "Omniscient Reader's Viewpoint",
      englishTitle: "Omniscient Reader's Viewpoint",
      url: 'aura://demo/orv',
      type: ProviderType.novel,
      sourceId: 'aura_demo',
      score: 95,
      status: MediaStatus.completed,
      genres: ['Apocalypse', 'System', 'Fantasy'],
    ),
    MediaItem(
      id: 'aura_demo_tbate',
      title: 'The Beginning After The End',
      englishTitle: 'The Beginning After The End',
      url: 'aura://demo/tbate',
      type: ProviderType.novel,
      sourceId: 'aura_demo',
      score: 93,
      status: MediaStatus.ongoing,
      genres: ['Isekai', 'Magic', 'Adventure'],
    ),
    MediaItem(
      id: 'aura_demo_mother',
      title: 'Mother of Learning',
      englishTitle: 'Mother of Learning',
      url: 'aura://demo/mother-of-learning',
      type: ProviderType.novel,
      sourceId: 'aura_demo',
      score: 94,
      status: MediaStatus.completed,
      genres: ['Time Loop', 'Academy', 'Magic'],
    ),
  ];

  static const Map<String, List<Color>> coverPalettes = {
    'aura_demo_shadow_slave': [Color(0xFF282B42), Color(0xFF0E1019)],
    'aura_demo_lotm': [Color(0xFF4F1D26), Color(0xFF140B10)],
    'aura_demo_ri': [Color(0xFF1D3B46), Color(0xFF0B141A)],
    'aura_demo_orv': [Color(0xFF1B2B4B), Color(0xFF0A0F1D)],
    'aura_demo_tbate': [Color(0xFF3E2B1C), Color(0xFF130E0A)],
    'aura_demo_mother': [Color(0xFF2C234B), Color(0xFF0F0C1B)],
  };

  static String synopsisFor(String id) => switch (id) {
    'aura_demo_shadow_slave' =>
      'Growing up in poverty, Sunny never expected anything good from life. '
          'Chosen by the Nightmare Spell, he enters a ruined realm of monsters '
          'and forgotten gods where even his own shadow hides deadly power.',
    'aura_demo_lotm' =>
      'Waking up in a Victorian world of steam engines, dreadnoughts, and '
          'forbidden Beyonder potions, Zhou Mingrui must unravel an occult '
          'conspiracy beneath the fog.',
    'aura_demo_ri' =>
      'After five hundred years of cunning and survival, Fang Yuan travels '
          'back to his youth with the Spring Autumn Cicada to pursue true immortality.',
    'aura_demo_orv' =>
      'Only Kim Dokja knew how the world would end—because he was the sole '
          'reader who finished a decade-long webnovel before its apocalypse became real.',
    _ =>
      'A high-craft serialized webnovel curated in Inkbound Aura, ready for '
          'distraction-free typography and studio-grade audiobook read-along.',
  };
}
