import 'package:flutter/material.dart';

import '../../core/app_mode.dart';
import '../../core/di/injector.dart';
import '../../core/mode/novel_only.dart';
import '../../core/playback/pinned_sources.dart';
import '../../core/playback/source_health_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/tv/tv_focusable.dart';
import '../../core/tv/tv_list_focusable.dart';
import '../../core/ui/app_toast.dart';
import '../../core/ui/aura_chrome.dart';
import '../../core/ui/settings_widgets.dart';
import '../../core/ui/source_switcher.dart' show categorizedSources;
import '../../core/zmode/source_order_prefs.dart';
import '../../core/zmode/source_score_store.dart';
import '../../core/zmode/zmode_ids.dart';
import '../../core/zmode/zmode_module.dart' show sweepCandidates;

/// Why a source sits where it does, in one short line.
///
/// Dead outranks a good history on purpose: 47 past plays do not help an
/// episode that will not load today, and a row still reading "played 47 times"
/// is what would keep a broken source at the top of the sweep.
String? reasonForSource({required int plays, required SourceHealth health}) {
  // Dead first: naming the actual fault is the one thing worth the line.
  if (health == SourceHealth.dead) return "hasn't worked recently";
  // A source nobody has played yet says NOTHING. On a fresh install that was
  // every row reading the same sentence — a wall of identical text carrying no
  // information, which buries the two or three rows that do state a fact.
  return plays == 0 ? null : 'played $plays times';
}

enum _PriorityFilter { all, chosen, healthy }

/// Reorder and multi-select preferred sources per content type.
///
/// Users can either check multiple sources anywhere in the list (including
/// via live search) and apply them to the top in one tap, or drag individual
/// rows to fine-tune their exact order.
class SourcePriorityScreen extends StatefulWidget {
  const SourcePriorityScreen({super.key});

  @override
  State<SourcePriorityScreen> createState() => _SourcePriorityScreenState();
}

class _SourcePriorityScreenState extends State<SourcePriorityScreen> {
  SourceOrderPrefs get _prefs => sl<SourceOrderPrefs>();

  bool get _isTv => sl.isRegistered<AppMode>() && sl<AppMode>().isTv;

  ZKind get _kind => kNovelOnly ? ZKind.novel : ZKind.anime;

  int get _maxCap => SourceOrderPrefs.maxCapFor(_kind);

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  _PriorityFilter _filter = _PriorityFilter.all;

  late List<({String id, String name})> _sources;
  late int _cap;
  late List<String> _savedIds;
  late List<String> _selectedIds;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _loadInitialState() {
    final base = _ordered(_kind);
    final savedOrder = _prefs.get(_kind);
    final pinned = _kind == ZKind.novel
        ? PinnedSources.notifier.value
        : const <String>[];
    final effectiveSaved = savedOrder.isNotEmpty ? savedOrder : pinned;

    _sources = effectiveSaved.isEmpty
        ? base
        : applySourceOrder(base, effectiveSaved);
    final availableIds = {for (final s in _sources) s.id};
    _savedIds = [
      for (final id in effectiveSaved)
        if (availableIds.contains(id)) id,
    ];
    _selectedIds = List<String>.of(_savedIds);
    _cap = _prefs.cap(_kind);
    _dirty = false;
  }

  List<({String id, String name})> _ordered(ZKind kind) =>
      sweepCandidates(kind);

  bool get _hasPins => _savedIds.isNotEmpty || _prefs.get(_kind).isNotEmpty;

  void _refresh(ZKind kind) => setState(() {
    _loadInitialState();
  });

  late final Map<String, ({String label, String? repo})> _tags = _readTags();

  Map<String, ({String label, String? repo})> _readTags() {
    final out = <String, ({String label, String? repo})>{};
    try {
      final b = categorizedSources();
      for (final r in [
        ...b.anime,
        ...b.movies,
        ...b.nsfw,
        ...b.manga,
        ...b.novel,
      ]) {
        out[r.id] = (
          label: r.label,
          repo: (r.repo?.isNotEmpty ?? false) ? r.repo : null,
        );
      }
    } catch (_) {
      /* tags are cosmetic */
    }
    return out;
  }

  String _labelFor(({String id, String name}) s) =>
      _tags[s.id]?.label ?? s.name;

  Widget _nameAndRepo(
    ({String id, String name}) s, {
    required Color color,
    String? reason,
  }) {
    final repo = _tags[s.id]?.repo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _labelFor(s),
          style: AppText.body.copyWith(color: color, fontSize: 14.5),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (repo != null) ...[
          const SizedBox(height: 2),
          Text(
            repo,
            style: AppText.caption.copyWith(
              color: AppColors.textTertiary,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        if (reason != null) ...[
          const SizedBox(height: 2),
          Text(
            reason,
            style: AppText.caption.copyWith(
              color: AppColors.textTertiary,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }

  String? _reasonFor(String id) => reasonForSource(
    plays: sl<SourceScoreStore>().plays(id),
    health: sl<SourceHealthStore>().statusOf(id),
  );

  static const Color _red = Color(0xFFE05A47);
  static const Color _amber = Color(0xFFE0A33A);

  ({String label, Color color})? _health(String id) {
    if (!sl.isRegistered<SourceHealthStore>()) return null;
    final r = sl<SourceHealthStore>().recordOf(id);
    if (r == null) return null;
    return switch (sl<SourceHealthStore>().statusOf(id)) {
      SourceHealth.dead => (label: r.reason, color: _red),
      SourceHealth.slow => (label: 'slow', color: _amber),
      SourceHealth.ok => null,
    };
  }

  void _toggleSelected(String id) {
    setState(() {
      if (!_selectedIds.remove(id)) {
        _selectedIds.add(id);
      }
      _dirty = !_listEquals(_selectedIds, _savedIds);
    });
  }

  void _selectAllVisible(List<({int index, ({String id, String name}) item})> visible) {
    setState(() {
      for (final entry in visible) {
        if (!_selectedIds.contains(entry.item.id)) {
          _selectedIds.add(entry.item.id);
        }
      }
      _dirty = !_listEquals(_selectedIds, _savedIds);
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedIds.clear();
      _dirty = !_listEquals(_selectedIds, _savedIds);
    });
  }

  void _discardEdits() {
    setState(() {
      _selectedIds = List<String>.of(_savedIds);
      _dirty = false;
    });
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _applySelection() async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _saving = true);
    try {
      final chosen = List<String>.of(_selectedIds);
      if (chosen.isEmpty) {
        await _prefs.clear(_kind);
        if (_kind == ZKind.novel) {
          await PinnedSources.setAll(const []);
        }
        if (!mounted) return;
        _loadInitialState();
        _notify('Returned to automatic source ranking');
        return;
      }

      final reordered = applySourceOrder(_sources, chosen);
      await _prefs.set(_kind, chosen);
      if (_kind == ZKind.novel) {
        await PinnedSources.setAll(chosen);
      }
      var nextCap = _cap;
      if (chosen.length > nextCap) {
        nextCap = chosen.length.clamp(SourceOrderPrefs.minCap, _maxCap);
        await _prefs.setCap(_kind, nextCap);
      }
      if (!mounted) return;
      setState(() {
        _sources = reordered;
        _savedIds = chosen;
        _selectedIds = List<String>.of(chosen);
        _cap = nextCap;
        _dirty = false;
      });
      _notify(
        'Moved ${chosen.length} selected ${chosen.length == 1 ? 'source' : 'sources'} to top',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _notify(String message) {
    try {
      showAppToast(context, message);
    } catch (_) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _save(
    ZKind kind,
    List<({String id, String name})> list, {
    required int placedAt,
  }) async {
    final ids = [for (final s in list.take(placedAt + 1)) s.id];
    await _prefs.set(kind, ids);
    if (kind == ZKind.novel) {
      await PinnedSources.setAll(ids);
    }
    if (mounted) {
      setState(() {
        _savedIds = ids;
        if (!_dirty) {
          _selectedIds = List<String>.of(ids);
        }
      });
    }
  }

  void _reorder(ZKind kind, int oldIndex, int newIndex) {
    final list = _sources;
    setState(() {
      final item = list.removeAt(oldIndex);
      list.insert(newIndex, item);
    });
    _save(kind, list, placedAt: newIndex);
  }

  void _move(ZKind kind, int index, int delta) {
    final list = _sources;
    final target = index + delta;
    if (target < 0 || target >= list.length) return;
    setState(() {
      final item = list.removeAt(index);
      list.insert(target, item);
    });
    _save(kind, list, placedAt: target > index ? target : index);
  }

  Future<void> _reset(ZKind kind) async {
    await _prefs.clear(kind);
    if (kind == ZKind.novel) {
      await PinnedSources.setAll(const []);
    }
    if (!mounted) return;
    _refresh(kind);
  }

  List<({int index, ({String id, String name}) item})> _visibleEntries() {
    final q = _query.trim().toLowerCase();
    final selectedSet = _selectedIds.toSet();
    final out = <({int index, ({String id, String name}) item})>[];
    for (var i = 0; i < _sources.length; i++) {
      final s = _sources[i];
      if (_filter == _PriorityFilter.chosen && !selectedSet.contains(s.id)) {
        continue;
      }
      if (_filter == _PriorityFilter.healthy &&
          sl.isRegistered<SourceHealthStore>() &&
          sl<SourceHealthStore>().statusOf(s.id) == SourceHealth.dead) {
        continue;
      }
      if (q.isNotEmpty) {
        final label = _labelFor(s).toLowerCase();
        final repo = (_tags[s.id]?.repo ?? '').toLowerCase();
        final id = s.id.toLowerCase();
        if (!label.contains(q) && !repo.contains(q) && !id.contains(q)) {
          continue;
        }
      }
      out.add((index: i, item: s));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleEntries();
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: settingsAppBar('Source Priority'),
      body: AuraAmbientCanvas(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 36),
                children: [
                  _capControl(_kind),
                  _searchAndFilterControls(visible),
                  _section(_kind, _sources, visible),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Text(
                      'Check multiple sources and tap Move to Top, or drag handles '
                      'to fine-tune order. Everything else stays auto-ranked beneath.',
                      style: AppText.caption.copyWith(color: AppColors.textTertiary),
                    ),
                  ),
                  if (_hasPins)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 0, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _resetButton(_kind),
                      ),
                    ),
                ],
              ),
            ),
            if (_dirty) _selectionActionBar(),
          ],
        ),
      ),
    );
  }

  Widget _searchAndFilterControls(
    List<({int index, ({String id, String name}) item})> visible,
  ) {
    if (_sources.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_isTv)
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              style: AppText.body.copyWith(
                color: AppColors.textPrimary,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: 'Search ${_sources.length} sources to select...',
                hintStyle: AppText.body.copyWith(
                  color: AppColors.textTertiary,
                  fontSize: 13.5,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 19,
                  color: AppColors.textTertiary,
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.textTertiary,
                        ),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.settingsCard,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.hairline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.hairline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.accent),
                ),
              ),
            ),
          if (!_isTv) const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _filterChip(
                label: 'All (${_sources.length})',
                active: _filter == _PriorityFilter.all,
                onTap: () => setState(() => _filter = _PriorityFilter.all),
              ),
              _filterChip(
                label: 'Selected (${_selectedIds.length})',
                active: _filter == _PriorityFilter.chosen,
                onTap: () => setState(() => _filter = _PriorityFilter.chosen),
              ),
              _filterChip(
                label: 'Healthy',
                active: _filter == _PriorityFilter.healthy,
                onTap: () =>
                    setState(() => _filter = _PriorityFilter.healthy),
              ),
              if (visible.isNotEmpty &&
                  (_query.isNotEmpty || _filter != _PriorityFilter.chosen))
                _actionChip(
                  label: _query.isNotEmpty
                      ? 'Select matches (${visible.length})'
                      : 'Select visible',
                  onTap: () => _selectAllVisible(visible),
                ),
              if (_selectedIds.isNotEmpty)
                _actionChip(
                  label: 'Clear (${_selectedIds.length})',
                  onTap: _clearSelection,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: active
            ? AppColors.accent.withValues(alpha: 0.16)
            : AppColors.settingsCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? AppColors.accent : AppColors.hairline,
        ),
      ),
      child: Text(
        label,
        style: AppText.caption.copyWith(
          color: active ? AppColors.accent : AppColors.textSecondary,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12,
        ),
      ),
    ),
  );

  Widget _actionChip({
    required String label,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Text(
        label,
        style: AppText.caption.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    ),
  );

  Widget _selectionActionBar() {
    final count = _selectedIds.length;
    return Material(
      color: AppColors.surface,
      elevation: 10,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.hairline)),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          10 + MediaQuery.paddingOf(context).bottom,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final summary = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count == 0
                      ? 'No sources selected'
                      : '$count ${count == 1 ? 'source' : 'sources'} selected',
                  style: AppText.body.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  count == 0
                      ? 'Apply to reset priority to automatic'
                      : 'Applied in selection order above Auto Resolve',
                  style: AppText.caption.copyWith(
                    color: AppColors.textTertiary,
                    fontSize: 11,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            );
            final cancelBtn = TextButton(
              onPressed: _saving ? null : _discardEdits,
              child: const Text('Cancel'),
            );
            final applyBtn = FilledButton(
              onPressed: _saving ? null : _applySelection,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Text(
                count == 0 ? 'Reset Auto' : 'Move to Top ($count)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            );
            if (constraints.maxWidth < 360) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: summary),
                      const SizedBox(width: 8),
                      cancelBtn,
                    ],
                  ),
                  const SizedBox(height: 8),
                  applyBtn,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: summary),
                cancelBtn,
                const SizedBox(width: 6),
                Flexible(flex: 0, child: applyBtn),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _capControl(ZKind kind) => SettingsCard(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 0),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Try the top '),
                    TextSpan(
                      text: '$_cap',
                      style: AppText.body.copyWith(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    TextSpan(text: _cap == 1 ? ' source' : ' sources'),
                  ],
                ),
                style: AppText.body.copyWith(color: AppColors.textPrimary),
              ),
            ),
            if (_selectedIds.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${_selectedIds.length} chosen',
                  style: AppText.caption.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            if (_isTv) ...[
              _iconButton(
                icon: Icons.remove_rounded,
                semanticLabel: 'Try fewer sources',
                onTap: () => _setCap(kind, _cap - 1),
              ),
              _iconButton(
                icon: Icons.add_rounded,
                semanticLabel: 'Try more sources',
                onTap: () => _setCap(kind, _cap + 1),
              ),
            ],
          ],
        ),
      ),
      if (!_isTv)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
          child: Row(
            children: [
              _sliderEnd('${SourceOrderPrefs.minCap}'),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 16,
                    ),
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 8,
                    ),
                    activeTickMarkColor: Colors.transparent,
                    inactiveTickMarkColor: Colors.transparent,
                  ),
                  child: Slider(
                    value: _cap.clamp(SourceOrderPrefs.minCap, _maxCap).toDouble(),
                    min: SourceOrderPrefs.minCap.toDouble(),
                    max: _maxCap.toDouble(),
                    divisions: _maxCap - SourceOrderPrefs.minCap,
                    onChanged: (v) => _setCap(kind, v.round()),
                  ),
                ),
              ),
              _sliderEnd('$_maxCap'),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
        child: Text(
          'Select any sources below and move them all to the top at once. '
          'Auto Resolve tries the active top list in order.',
          style: AppText.caption.copyWith(color: AppColors.textTertiary),
        ),
      ),
    ],
  );

  Widget _sliderEnd(String n) => Text(
    n,
    style: AppText.caption.copyWith(
      color: AppColors.textTertiary,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );

  Future<void> _setCap(ZKind kind, int n) async {
    final next = n.clamp(SourceOrderPrefs.minCap, _maxCap);
    if (next == _cap) return;
    setState(() => _cap = next);
    await _prefs.setCap(kind, next);
  }

  Widget _resetButton(ZKind kind) {
    if (_isTv) {
      return TvListFocusable(
        onTap: () => _reset(kind),
        semanticLabel: 'Unpin all',
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              'Unpin all',
              style: AppText.caption.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }
    return TextButton(
      onPressed: () => _reset(kind),
      child: const Text('Unpin all'),
    );
  }

  Widget _listSurface(List<Widget> children) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _section(
    ZKind kind,
    List<({String id, String name})> list,
    List<({int index, ({String id, String name}) item})> visible,
  ) {
    if (list.isEmpty) {
      return SettingsCard(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Center(
              child: Text(
                'No sources installed',
                style: AppText.caption.copyWith(color: AppColors.textTertiary),
              ),
            ),
          ),
        ],
      );
    }
    if (visible.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: SettingsCard(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
              child: Center(
                child: Text(
                  _filter == _PriorityFilter.chosen
                      ? 'No sources selected yet — switch to All to pick sources.'
                      : 'No sources match "$_query"',
                  style: AppText.caption.copyWith(color: AppColors.textTertiary),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final isFullList = _query.trim().isEmpty && _filter == _PriorityFilter.all;
    return _listSurface([
      if (_isTv)
        Column(
          children: [
            for (final entry in visible)
              _tvRow(kind, entry.item, entry.index, list.length),
          ],
        )
      else if (isFullList)
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: (oldIndex, newIndex) =>
              _reorder(kind, oldIndex, newIndex),
          children: [
            for (var i = 0; i < list.length; i++)
              _row(kind, list[i], i, showDragHandle: true),
          ],
        )
      else
        Column(
          children: [
            for (final entry in visible)
              _row(kind, entry.item, entry.index, showDragHandle: false),
          ],
        ),
    ]);
  }

  Widget _row(
    ZKind kind,
    ({String id, String name}) s,
    int index, {
    required bool showDragHandle,
  }) {
    final health = _health(s.id);
    final tried = index < _cap;
    final atCut =
        showDragHandle && _query.trim().isEmpty && index == _cap - 1;
    final selectedPos = _selectedIds.indexOf(s.id);
    final isSelected = selectedPos != -1;
    final isSavedPin = _savedIds.contains(s.id);

    return Column(
      key: ValueKey(s.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => _toggleSelected(s.id),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.accent.withValues(alpha: 0.1)
                  : tried
                  ? AppColors.settingsCard
                  : Color.lerp(AppColors.bg, AppColors.settingsCard, 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? AppColors.accent.withValues(alpha: 0.55)
                    : tried
                    ? AppColors.hairline
                    : Colors.transparent,
              ),
            ),
            padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
            child: Row(
              children: [
                if (showDragHandle)
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 6, 4, 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 22,
                            child: Text(
                              '${index + 1}',
                              textAlign: TextAlign.right,
                              style: AppText.caption.copyWith(
                                color: tried
                                    ? AppColors.textSecondary
                                    : AppColors.textTertiary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.drag_indicator_rounded,
                            size: 18,
                            color: AppColors.textTertiary.withValues(alpha: 0.7),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  SizedBox(
                    width: 28,
                    child: Text(
                      '#${index + 1}',
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(
                        color: AppColors.textTertiary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                _selectionCheckbox(isSelected),
                const SizedBox(width: 8),
                Expanded(
                  child: Opacity(
                    opacity: (tried || isSelected) ? 1 : 0.62,
                    child: _nameAndRepo(
                      s,
                      color: AppColors.textPrimary,
                      reason: _reasonFor(s.id),
                    ),
                  ),
                ),
                if (isSavedPin)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'TOP',
                        style: AppText.caption.copyWith(
                          color: AppColors.accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                if (health != null) _healthChip(health),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
        SizedBox(height: atCut ? 0 : 8),
        if (atCut) _cutLine(),
      ],
    );
  }

  Widget _selectionCheckbox(bool selected) => AnimatedContainer(
    duration: const Duration(milliseconds: 140),
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      color: selected ? AppColors.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(7),
      border: Border.all(
        color: selected ? AppColors.accent : AppColors.textTertiary,
        width: 1.6,
      ),
    ),
    child: selected
        ? const Icon(Icons.check_rounded, size: 15, color: Colors.black)
        : null,
  );

  Widget _cutLine() => Padding(
    padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Divider(
          color: AppColors.accent.withValues(alpha: 0.35),
          height: 1,
        ),
        Container(
          color: AppColors.bg,
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'Auto Resolve stops here · select & move to top',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.caption.copyWith(
              color: AppColors.accent.withValues(alpha: 0.9),
              fontSize: 10.5,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _healthChip(({String label, Color color}) h) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: h.color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      h.label,
      style: AppText.caption.copyWith(color: h.color, fontSize: 11),
    ),
  );

  Widget _iconButton({
    required IconData icon,
    required String semanticLabel,
    required VoidCallback onTap,
  }) {
    final child = Padding(
      padding: const EdgeInsets.all(5),
      child: Icon(icon, size: 19, color: AppColors.textTertiary),
    );
    if (_isTv) {
      return TvFocusable(
        variant: TvFocusVariant.pill,
        scale: 1.0,
        semanticLabel: semanticLabel,
        onTap: onTap,
        child: child,
      );
    }
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: child,
      ),
    );
  }

  Widget _tvRow(
    ZKind kind,
    ({String id, String name}) s,
    int index,
    int count,
  ) {
    final tried = index < _cap;
    final atCut = _filter == _PriorityFilter.all && index == _cap - 1;
    final isSelected = _selectedIds.contains(s.id);
    return Column(
      key: ValueKey(s.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '${index + 1}',
                  style: AppText.caption.copyWith(
                    color: tried
                        ? AppColors.textSecondary
                        : AppColors.textTertiary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TvFocusable(
                variant: TvFocusVariant.pill,
                scale: 1.0,
                semanticLabel: isSelected
                    ? 'Deselect ${_labelFor(s)}'
                    : 'Select ${_labelFor(s)}',
                onTap: () => _toggleSelected(s.id),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: _selectionCheckbox(isSelected),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Opacity(
                  opacity: (tried || isSelected) ? 1 : 0.5,
                  child: _nameAndRepo(
                    s,
                    color: AppColors.textPrimary,
                    reason: _reasonFor(s.id),
                  ),
                ),
              ),
              if (_health(s.id) case final h?) ...[
                _healthChip(h),
                const SizedBox(width: 4),
              ],
              _tvMoveButton(
                icon: Icons.keyboard_arrow_up_rounded,
                enabled: index > 0,
                semanticLabel: 'Move ${_labelFor(s)} up',
                onTap: () => _move(kind, index, -1),
              ),
              const SizedBox(width: 6),
              _tvMoveButton(
                icon: Icons.keyboard_arrow_down_rounded,
                enabled: index < count - 1,
                semanticLabel: 'Move ${_labelFor(s)} down',
                onTap: () => _move(kind, index, 1),
              ),
            ],
          ),
        ),
        if (atCut) _cutLine(),
      ],
    );
  }

  Widget _tvMoveButton({
    required IconData icon,
    required bool enabled,
    required String semanticLabel,
    required VoidCallback onTap,
  }) {
    return TvFocusable(
      variant: TvFocusVariant.pill,
      scale: 1.0,
      semanticLabel: semanticLabel,
      onTap: enabled ? onTap : () {},
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(
          icon,
          size: 22,
          color: enabled ? AppColors.textPrimary : AppColors.textTertiary,
        ),
      ),
    );
  }
}
