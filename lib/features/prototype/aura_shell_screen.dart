import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injector.dart';
import '../../core/reading/tts/tts_cubit.dart';
import '../../core/reading/tts/tts_state.dart';
import '../../core/ui/app_toast.dart';
import 'aura_discover_view.dart';
import 'aura_home_view.dart';
import 'aura_library_view.dart';
import 'aura_sources_view.dart';
import 'aura_tokens.dart';
import 'aura_widgets.dart';

/// Inkbound Aura — Interactive Next-Gen Prototype Shell.
///
/// Features:
/// - 4-tab lazy-mounted stack (`Home`, `Library`, `Discover`, `Sources`):
///   unvisited tabs stay unmounted until first selection so cold start stays
///   fast and lean.
/// - Spotify-style persistent [AuraMiniAudioBar] floating over the Liquid
///   Glass dock, bound to live [TtsCubit] state when active (or interactive
///   showcase narration when launched on demo titles).
/// - iOS 26 Liquid Glass floating 4-tab capsule ([AuraLiquidDock]).
class AuraShellScreen extends StatefulWidget {
  const AuraShellScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const AuraShellScreen());

  @override
  State<AuraShellScreen> createState() => _AuraShellScreenState();
}

class _AuraShellScreenState extends State<AuraShellScreen> {
  int _tab = 0;
  final Set<int> _visited = <int>{0};

  // Interactive demo audiobook state when testing on showcase novels without
  // an active reader session.
  String? _demoTitle;
  String? _demoSubtitle;
  bool _demoPlaying = false;
  double _demoProgress = 0.18;
  Timer? _demoTimer;

  @override
  void dispose() {
    _demoTimer?.cancel();
    super.dispose();
  }

  void _selectTab(int idx) {
    if (_tab == idx) return;
    setState(() {
      _tab = idx;
      _visited.add(idx);
    });
  }

  void _startDemoAudio(String title, String chapterLabel) {
    _demoTimer?.cancel();
    setState(() {
      _demoTitle = title;
      _demoSubtitle = chapterLabel;
      _demoPlaying = true;
      _demoProgress = 0.12;
    });
    _demoTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted || !_demoPlaying) return;
      setState(() {
        _demoProgress += 0.015;
        if (_demoProgress >= 1.0) {
          _demoProgress = 0.0;
        }
      });
    });
  }

  void _toggleDemoPlay() {
    setState(() => _demoPlaying = !_demoPlaying);
  }

  void _skipDemo() {
    setState(() {
      _demoProgress = (_demoProgress + 0.18).clamp(0.0, 0.96);
    });
  }

  void _closeDemo() {
    _demoTimer?.cancel();
    setState(() {
      _demoTitle = null;
      _demoSubtitle = null;
      _demoPlaying = false;
    });
  }

  Widget _buildTab(int index) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    return switch (index) {
      0 => AuraHomeView(
        onExitAura: () => Navigator.of(context).maybePop(),
        onStartDemoAudio: _startDemoAudio,
      ),
      1 => AuraLibraryView(onStartDemoAudio: _startDemoAudio),
      2 => const AuraDiscoverView(),
      3 => const AuraSourcesView(),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuraTokens.bg,
      body: Stack(
        children: [
          IndexedStack(
            index: _tab,
            children: [
              for (var i = 0; i < 4; i++) _buildTab(i),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildMiniPlayer(),
                AuraLiquidDock(
                  activeIndex: _tab,
                  onSelect: _selectTab,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniPlayer() {
    if (sl.isRegistered<TtsCubit>()) {
      return BlocBuilder<TtsCubit, TtsState>(
        bloc: sl<TtsCubit>(),
        builder: (context, ttsState) {
          if (ttsState.isActive) {
            final cubit = sl<TtsCubit>();
            final sentence = ttsState.currentSentence?.text;
            final subtitle = sentence != null && sentence.isNotEmpty
                ? sentence
                : 'Sentence ${ttsState.currentIndex + 1} of ${ttsState.totalSentences}';
            return AuraMiniAudioBar(
              title: ttsState.bookId.isNotEmpty
                  ? 'Audiobook Playing'
                  : 'Read Aloud',
              subtitle: subtitle,
              progress: ttsState.progress,
              playing: ttsState.isSpeaking,
              ttsStatus: ttsState.status,
              onTogglePlay: () {
                if (ttsState.isSpeaking) {
                  cubit.pause();
                } else {
                  cubit.resume();
                }
              },
              onNext: () => cubit.skip(1),
              onTap: () => showAppToast(
                context,
                'Sentence ${ttsState.currentIndex + 1} / ${ttsState.totalSentences}',
              ),
              onClose: () => cubit.stop(clearPosition: false),
            );
          }
          return _buildDemoMiniPlayer();
        },
      );
    }
    return _buildDemoMiniPlayer();
  }

  Widget _buildDemoMiniPlayer() {
    if (_demoTitle == null) return const SizedBox.shrink();
    return AuraMiniAudioBar(
      title: _demoTitle!,
      subtitle: _demoSubtitle ?? 'Audiobook Narration',
      progress: _demoProgress,
      playing: _demoPlaying,
      onTogglePlay: _toggleDemoPlay,
      onNext: _skipDemo,
      onTap: () => showAppToast(
        context,
        'Preview narration · open any live novel to stream full TTS audio',
      ),
      onClose: _closeDemo,
    );
  }
}
