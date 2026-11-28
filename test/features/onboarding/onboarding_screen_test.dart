import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/app_mode.dart';
import 'package:watch_app/core/lnreader/lnreader_extension_service.dart';
import 'package:watch_app/core/lnreader/seed_repo.dart';
import 'package:watch_app/core/playback/pinned_sources.dart';
import 'package:watch_app/core/state/active_source_cubit.dart';
import 'package:watch_app/features/onboarding/onboarding_screen.dart';

void main() {
  setUp(() {
    PinnedSources.notifier.value = const [];
    GetIt.instance.registerSingleton<AppMode>(const AppMode(isTv: false));
  });

  tearDown(() async {
    PinnedSources.notifier.value = const [];
    await GetIt.instance.reset();
  });

  testWidgets('opens on the brand page, no old install copy', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: OnboardingScreen(onDone: () {})),
    );
    await tester.pump();

    expect(find.textContaining('Novels from every source'), findsOneWidget);
    expect(find.textContaining('Anime'), findsNothing);
    expect(find.textContaining('manga'), findsNothing);

    expect(find.textContaining('install the official'), findsNothing);
    expect(find.text('Get Started'), findsNothing);

    expect(find.textContaining('Sozo'), findsNothing);
    expect(find.textContaining('RECOMMENDED'), findsNothing);
  });

  testWidgets('last page renders pinned source picker + I\'ll do it later', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: OnboardingScreen(onDone: () {})),
    );
    await tester.pump();

    final PageView pageView = tester.widget(find.byType(PageView));
    pageView.controller!.jumpToPage(2);
    await tester.pumpAndSettle();

    expect(find.text('Select your pinned sources'), findsOneWidget);
    expect(find.text('Select at least 1 source to pin'), findsOneWidget);
    expect(find.text("I'll do it later"), findsOneWidget);
  });

  group('auto-install + pinned source selection (Hive-backed)', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('onboarding_test');
      Hive.init(dir.path);
      await Hive.openBox(ActiveSourceCubit.boxName);
      await Hive.openBox<Map>(LnReaderExtensionService.boxName);
      await PinnedSources.init();
    });

    tearDown(() async {
      await Hive.close();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    testWidgets("I'll do it later marks onboarded and calls onDone", (
      tester,
    ) async {
      var done = false;
      await tester.pumpWidget(
        MaterialApp(home: OnboardingScreen(onDone: () => done = true)),
      );
      await tester.pump();

      final PageView pageView = tester.widget(find.byType(PageView));
      pageView.controller!.jumpToPage(2);
      await tester.pumpAndSettle();

      expect(isOnboarded(), isFalse);
      await tester.runAsync(() async {
        await tester.tap(find.text("I'll do it later"));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();

      expect(done, isTrue);
      expect(isOnboarded(), isTrue);
    });

    testWidgets(
      'auto-installs novel repo and lets user pick pinned sources',
      (tester) async {
        final fakeIndex = jsonEncode([
          {
            'id': 'novelfire',
            'name': 'NovelFire',
            'site': 'https://novelfire.net',
            'lang': 'English',
            'version': '1.0.0',
            'url': 'https://example.test/novelfire.js',
            'iconUrl': '',
          },
          {
            'id': 'chikari',
            'name': 'Chikari',
            'site': 'https://chikari.test',
            'lang': 'English',
            'version': '1.0.0',
            'url': 'https://example.test/chikari.js',
            'iconUrl': '',
          },
          {
            'id': 'alpha',
            'name': 'AlphaNovels',
            'site': 'https://alpha.test',
            'lang': 'English',
            'version': '1.0.0',
            'url': 'https://example.test/alpha.js',
            'iconUrl': '',
          },
          {
            'id': 'french-only',
            'name': 'FrenchSite',
            'site': 'https://fr.test',
            'lang': 'Français',
            'version': '1.0.0',
            'url': 'https://example.test/fr.js',
            'iconUrl': '',
          },
        ]);

        final service = LnReaderExtensionService(
          httpGet: (url) async {
            if (url == LnReaderSeedRepo.indexUrl) return fakeIndex;
            return 'module.exports.default={name:"stub"};';
          },
        );
        GetIt.instance.registerSingleton<LnReaderExtensionService>(service);

        final activeCubit = ActiveSourceCubit(
          box: Hive.box(ActiveSourceCubit.boxName),
          valid: const {'lnr:novelfire', 'lnr:chikari', 'lnr:alpha'},
        );
        GetIt.instance.registerSingleton<ActiveSourceCubit>(activeCubit);

        var done = false;
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(home: OnboardingScreen(onDone: () => done = true)),
          );
          await Future<void>.delayed(const Duration(milliseconds: 250));
        });
        await tester.pump();

        // Jump to the pinned source selection page.
        final PageView pageView = tester.widget(find.byType(PageView));
        pageView.controller!.jumpToPage(2);
        await tester.pumpAndSettle();

        // Repo URL was seeded and English plugins were auto-installed.
        final reposBox = Hive.box<String>(LnReaderSeedRepo.reposBoxName);
        expect(reposBox.values, contains(LnReaderSeedRepo.indexUrl));

        final pluginsBox = Hive.box<Map>(LnReaderExtensionService.boxName);
        expect(pluginsBox.keys.toSet(), {'novelfire', 'chikari', 'alpha'});
        expect(find.textContaining('3 sources ready'), findsOneWidget);

        // User selects NovelFire and Chikari to pin.
        await tester.tap(find.text('NovelFire'));
        await tester.pump();
        await tester.tap(find.text('Chikari'));
        await tester.pump();

        expect(find.text('Start Reading (2 pinned)'), findsOneWidget);

        await tester.runAsync(() async {
          await tester.tap(find.text('Start Reading (2 pinned)'));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pump();

        expect(done, isTrue);
        expect(isOnboarded(), isTrue);
        expect(
          PinnedSources.notifier.value,
          ['lnr:novelfire', 'lnr:chikari'],
        );
        expect(activeCubit.state, 'lnr:novelfire');
      },
    );
  });
}
