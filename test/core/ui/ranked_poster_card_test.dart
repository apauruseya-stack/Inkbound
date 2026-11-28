import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/ui/poster_card.dart';
import 'package:watch_app/core/ui/ranked_poster_card.dart';

void main() {
  testWidgets('RankedPosterCard renders rank number, title and handles tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RankedPosterCard(
            rank: 1,
            title: 'Top Novel Title',
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    // Verifies rank text and semantics
    expect(find.text('1'), findsNWidgets(2)); // Stroke + fill text widgets
    expect(find.bySemanticsLabel('Rank 1'), findsOneWidget);
    expect(find.text('Top Novel Title'), findsOneWidget);
    expect(find.byType(PosterCard), findsOneWidget);

    // Tapping triggers onTap
    await tester.tap(find.text('Top Novel Title'));
    expect(tapped, isTrue);

    semantics.dispose();
  });

  testWidgets('RankedPosterCard renders double digit ranks cleanly', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RankedPosterCard(
            rank: 10,
            title: 'Rank 10 Novel',
          ),
        ),
      ),
    );

    expect(find.text('10'), findsNWidgets(2));
    expect(find.bySemanticsLabel('Rank 10'), findsOneWidget);
    expect(find.text('Rank 10 Novel'), findsOneWidget);

    semantics.dispose();
  });
}
