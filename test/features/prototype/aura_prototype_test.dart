import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/di/injector.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';
import 'package:watch_app/features/prototype/aura_detail_screen.dart';
import 'package:watch_app/features/prototype/aura_shell_screen.dart';
import 'package:watch_app/features/prototype/aura_widgets.dart';

void main() {
  setUp(() async {
    await sl.reset();
  });

  tearDown(() async {
    await sl.reset();
  });

  Future<void> pumpAura(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: AuraShellScreen()),
    );
    await tester.pump(const Duration(milliseconds: 250));
  }

  testWidgets('renders Aura Home with Bento card, Spotlight, Top 10 and dock', (
    tester,
  ) async {
    await pumpAura(tester);

    expect(find.text('Inkbound Aura'), findsOneWidget);
    expect(find.text('NOW READING'), findsOneWidget);
    expect(find.text('#1 SPOTLIGHT'), findsOneWidget);
    expect(find.text('Top 10 Trending'), findsOneWidget);
    expect(find.byType(AuraLiquidDock), findsOneWidget);

    for (final label in ['Home', 'Library', 'Discover', 'Sources']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('filter chips slice shelves interactively', (tester) async {
    await pumpAura(tester);

    await tester.tap(find.text('Fantasy'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Lord of Mysteries'), findsWidgets);

    await tester.tap(find.text('For You'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Editor Picks · Dark Fantasy'), findsOneWidget);
  });

  testWidgets('Listen launches interactive AuraMiniAudioBar with controls', (
    tester,
  ) async {
    await pumpAura(tester);

    expect(find.byType(AuraMiniAudioBar), findsNothing);
    await tester.tap(find.text('Listen'));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.byType(AuraMiniAudioBar), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    // Pause -> Play toggle
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.play_arrow_rounded), findsWidgets);

    // Dismiss mini-player
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AuraMiniAudioBar), findsNothing);
  });

  testWidgets('lazy dock switches across Library, Discover, and Sources', (
    tester,
  ) async {
    await pumpAura(tester);

    await tester.tap(find.text('Library'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('SHOWCASE COLLECTION'), findsOneWidget);
    expect(find.text('Plan to Read'), findsOneWidget);

    // Toggle list view mode
    await tester.tap(find.byIcon(Icons.view_agenda_outlined));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byIcon(Icons.grid_view_rounded), findsOneWidget);

    await tester.tap(find.text('Discover'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('GLOBAL NOVEL CATALOGUE'), findsOneWidget);
    expect(find.text('Browse by Mood & Genre'), findsOneWidget);

    await tester.tap(find.text('Sources'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('INSTALLED EXTENSIONS'), findsOneWidget);
  });

  testWidgets('tapping Spotlight opens AuraDetailScreen with chapters', (
    tester,
  ) async {
    await pumpAura(tester);

    await tester.tap(find.text('Read Now'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));

    expect(find.byType(AuraDetailScreen), findsOneWidget);
    expect(find.text('Start Reading'), findsOneWidget);
    expect(find.text('Audiobook'), findsOneWidget);
    expect(find.text('Chapters'), findsOneWidget);
    expect(find.text('24'), findsNWidgets(2));

    // Toggle chapter sort order
    await tester.tap(find.text('Newest'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Oldest'), findsOneWidget);
  });

  group('AuraHeroSpotlight 10-item carousel', () {
    List<MediaItem> buildItems(int count) => List.generate(
      count,
      (i) => MediaItem(
        id: 'novel-$i',
        title: 'Spotlight Novel ${i + 1}',
        url: 'https://example.com/novel-$i',
        sourceId: 'lnr:test',
        type: ProviderType.novel,
        score: 99 - i,
        genres: const ['Fantasy'],
      ),
    );

    testWidgets(
      'caps at 10 spotlights, auto-rotates, swipes, wraps #10 -> #1, and opens active item',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        MediaItem? readItem;
        MediaItem? toggledItem;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AuraHeroSpotlight(
                items: buildItems(14),
                isItemInList: (m) => m.id == 'novel-2',
                onReadItem: (m) => readItem = m,
                onToggleItem: (m) => toggledItem = m,
                autoPlayInterval: const Duration(seconds: 5),
              ),
            ),
          ),
        );

        expect(find.text('#1 SPOTLIGHT'), findsOneWidget);
        expect(find.text('Spotlight Novel 1'), findsWidgets);
        expect(find.text('1/10'), findsOneWidget);
        expect(find.text('Spotlight Novel 11'), findsNothing);

        // Auto-rotates after 5s to #2 SPOTLIGHT.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(find.text('#2 SPOTLIGHT'), findsOneWidget);
        expect(find.text('Spotlight Novel 2'), findsWidgets);
        expect(find.text('2/10'), findsOneWidget);

        // Horizontal swipe moves to #3 SPOTLIGHT.
        await tester.drag(find.byType(PageView), const Offset(-320, 0));
        await tester.pumpAndSettle();
        expect(find.text('#3 SPOTLIGHT'), findsOneWidget);
        expect(find.text('Spotlight Novel 3'), findsWidgets);
        expect(find.text('3/10'), findsOneWidget);

        // Bookmark & Read Now act on the currently visible spotlight (#3).
        await tester.tap(find.byIcon(Icons.bookmark_added_rounded));
        expect(toggledItem?.id, 'novel-2');
        await tester.tap(find.text('Read Now'));
        expect(readItem?.id, 'novel-2');

        // Swipe forward 7 times from #3 -> #10, then once more wraps to #1.
        for (var step = 0; step < 7; step++) {
          await tester.drag(find.byType(PageView), const Offset(-320, 0));
          await tester.pumpAndSettle();
        }
        expect(find.text('#10 SPOTLIGHT'), findsOneWidget);
        expect(find.text('Spotlight Novel 10'), findsWidgets);
        expect(find.text('10/10'), findsOneWidget);

        await tester.drag(find.byType(PageView), const Offset(-320, 0));
        await tester.pumpAndSettle();
        expect(find.text('#1 SPOTLIGHT'), findsOneWidget);
        expect(find.text('Spotlight Novel 1'), findsWidgets);
        expect(find.text('1/10'), findsOneWidget);
      },
    );
  });
}
