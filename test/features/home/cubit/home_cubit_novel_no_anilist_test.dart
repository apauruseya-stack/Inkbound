import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/di/injector.dart';
import 'package:watch_app/core/lnreader/lnreader_extension_service.dart';
import 'package:watch_app/core/lnreader/lnreader_manager.dart';
import 'package:watch_app/core/lnreader/lnreader_runtime.dart';
import 'package:watch_app/core/models/home_section.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';
import 'package:watch_app/core/playback/playback_prefs.dart';
import 'package:watch_app/core/playback/pinned_sources.dart';
import 'package:watch_app/core/provider/cloudstream_provider.dart';
import 'package:watch_app/core/provider/provider_manager.dart';
import 'package:watch_app/core/repository/catalogue_repository.dart';
import 'package:watch_app/core/repository/source_repository.dart';
import 'package:watch_app/core/state/active_source_cubit.dart';
import 'package:watch_app/core/ui/home_rows_prefs.dart';
import 'package:watch_app/core/zmode/zmode_ids.dart';
import 'package:watch_app/core/zmode/zmode_prefs.dart';
import 'package:watch_app/features/home/cubit/home_cubit.dart';

class _TrackingZmRepo implements CatalogueRepository {
  int homeCalls = 0;

  @override
  String get sourceId => ZmodeIds.sourceId;

  @override
  Future<List<HomeSection>> home({
    String category = 'sub',
    String? sourceId,
  }) async {
    homeCalls++;
    return const [
      HomeSection(
        title: 'AniList Trending',
        items: [
          MediaItem(
            id: 'al-1',
            title: 'Should Never Show',
            url: 'zm://novel/al:1',
            type: ProviderType.novel,
            sourceId: 'zm',
          ),
        ],
      ),
    ];
  }

  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('home_no_anilist_test');
    Hive.init(dir.path);
    await ZModePrefs.init();
    await HomeRowsPrefs.init();
    await ActiveSourceCubit.init();
    await PlaybackPrefs.init();
    await CloudStreamManager.init();
    await PinnedSources.init();

    final lnrService = LnReaderExtensionService(httpGet: (_) async => '');
    final lnrManager = LnReaderManager(
      service: lnrService,
      fetch: (_, _) async => const LnReaderHttpResponse(
        status: 200,
        body: '',
        url: '',
        headers: {},
      ),
    );
    await lnrManager.init();

    final activeCubit = ActiveSourceCubit(
      box: Hive.box(ActiveSourceCubit.boxName),
      valid: const {},
    );
    sl.registerSingleton<LnReaderManager>(lnrManager);
    sl.registerSingleton<SourceRepository>(
      SourceRepository(
        manager: ProviderManager(dio: Dio()),
        csManager: CloudStreamManager(),
        aniManager: AniyomiManager(),
        lnrManager: lnrManager,
        activeSource: activeCubit,
        prefs: PlaybackPrefs(),
      ),
    );
  });

  tearDown(() async {
    PinnedSources.notifier.value = const [];
    await sl.reset();
    await Hive.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test(
    'novel-only HomeCubit never falls back to AniList (zm) when 0 novel sources are installed',
    () async {
      final repo = _TrackingZmRepo();
      final cubit = HomeCubit(repo);
      addTearDown(cubit.close);

      await cubit.load();

      expect(repo.homeCalls, 0);
      expect(cubit.state.sections, isEmpty);
      expect(cubit.state.loading, isFalse);
    },
  );
}
