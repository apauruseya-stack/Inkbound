import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/di/injector.dart';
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
}
