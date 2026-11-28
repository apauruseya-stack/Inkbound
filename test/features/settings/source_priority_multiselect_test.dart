import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/app_mode.dart';
import 'package:watch_app/core/di/injector.dart' show sl;
import 'package:watch_app/core/playback/pinned_sources.dart';
import 'package:watch_app/core/playback/source_health_store.dart';
import 'package:watch_app/core/repository/source_repository.dart';
import 'package:watch_app/core/zmode/source_order_prefs.dart';
import 'package:watch_app/core/zmode/source_score_store.dart';
import 'package:watch_app/core/zmode/zmode_ids.dart';
import 'package:watch_app/features/settings/source_priority_screen.dart';

class _FakeSources implements SourceRepository {
  _FakeSources(this._sources);
  final List<({String id, String name})> _sources;

  @override
  List<({String id, String name})> get pickableSources => _sources;

  @override
  List<({String id, String name})> get loadedSources => _sources;

  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeScores implements SourceScoreStore {
  @override
  int plays(String id) => 0;

  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late Directory dir;
  late SourceOrderPrefs orderPrefs;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('src_priority_multi');
    Hive.init(dir.path);
    await PinnedSources.init();
    PinnedSources.notifier.value = const [];
    orderPrefs = await SourceOrderPrefs.open();

    final sources = [
      for (var i = 1; i <= 20; i++)
        (
          id: 'lnr:src$i',
          name: i >= 15 ? 'Wuxia Source $i' : 'Novel Source $i',
        ),
    ];

    sl
      ..registerSingleton<AppMode>(const AppMode(isTv: false))
      ..registerSingleton<SourceRepository>(_FakeSources(sources))
      ..registerSingleton<SourceScoreStore>(_FakeScores())
      ..registerSingleton<SourceHealthStore>(SourceHealthStore())
      ..registerSingleton<SourceOrderPrefs>(orderPrefs);
  });

  tearDown(() async {
    PinnedSources.notifier.value = const [];
    await sl.reset();
    await Hive.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  testWidgets(
    'seeds from PinnedSources and lets user search + multi-select + move to top',
    (tester) async {
      await tester.runAsync(() => PinnedSources.setAll(const ['lnr:src12']));

      await tester.pumpWidget(
        const MaterialApp(home: SourcePriorityScreen()),
      );
      await tester.pump();

      // Seeded pin sits at #1 and counts as 1 chosen.
      expect(find.text('1 chosen'), findsOneWidget);
      expect(find.text('Selected (1)'), findsOneWidget);

      // Search for Wuxia sources (src15..src20) and batch-select matches.
      await tester.enterText(find.byType(TextField), 'Wuxia');
      await tester.pump();
      expect(find.text('Select matches (6)'), findsOneWidget);

      await tester.tap(find.text('Select matches (6)'));
      await tester.pump();
      expect(find.text('Move to Top (7)'), findsOneWidget);

      // Clear search, scroll down to Novel Source 13, select it, then apply.
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      await tester.drag(find.byType(ListView), const Offset(0, -750));
      await tester.pump();
      await tester.tap(find.text('Novel Source 13'));
      await tester.pump();
      expect(find.text('Move to Top (8)'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('Move to Top (8)'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump(const Duration(seconds: 3));

      const expected = [
        'lnr:src12',
        'lnr:src15',
        'lnr:src16',
        'lnr:src17',
        'lnr:src18',
        'lnr:src19',
        'lnr:src20',
        'lnr:src13',
      ];
      expect(orderPrefs.get(ZKind.novel), expected);
      expect(PinnedSources.notifier.value, expected);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'selecting more than 10 novel sources expands cap and survives 320dp width',
    (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 720 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(home: SourcePriorityScreen()),
      );
      await tester.pump();

      // Select all 14 Novel sources via search filter (> 10).
      await tester.enterText(find.byType(TextField), 'Novel');
      await tester.pump();
      await tester.tap(find.text('Select matches (14)'));
      await tester.pump();

      await tester.runAsync(() async {
        await tester.tap(find.text('Move to Top (14)'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump(const Duration(seconds: 3));

      expect(orderPrefs.get(ZKind.novel).length, 14);
      expect(orderPrefs.cap(ZKind.novel), 14);
      expect(PinnedSources.notifier.value.length, 14);
      expect(find.text('14 chosen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
