import 'package:flutter/material.dart';
import 'data/mappings_loader.dart';
import 'data/sutd_tracks.dart';
import 'models.dart';
import 'recommender.dart';
import 'track_engine.dart';

void main() => runApp(const GexpApp());

class GexpApp extends StatelessWidget {
  const GexpApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GEXP Exchange Mapper',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F46E5)),
        useMaterial3: true,
      ),
      home: const GexpHomePage(),
    );
  }
}

class GexpHomePage extends StatefulWidget {
  const GexpHomePage({super.key});
  @override
  State<GexpHomePage> createState() => _GexpHomePageState();
}

class _GexpHomePageState extends State<GexpHomePage> {
  late TrackEngine _engine;
  late Recommender _recommender;
  List<ModuleMapping> _allMappings = [];
  bool _loading = true;
  String? _error;
  List<String> _trackNames = [];
  Map<String, String> _moduleNames = {};
  List<UniRecommendation> _results = [];
  bool _hasQueried = false;
  // Snapshot of form values at time of last search (for rendering results)
  String _queriedTrack = '';
  Set<String> _queriedMustMap = {};
  int _queriedGoal = 1;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      _engine = TrackEngine(sutdTracksData);
      final mappings = await loadMappings();
      _recommender = Recommender(_engine);
      _allMappings = mappings;
      final names = <String, String>{};
      for (final m in mappings) {
        names.putIfAbsent(m.sutdCode, () => m.sutdTitle);
      }
      setState(() {
        _trackNames = _engine.trackNames();
        _moduleNames = Map.fromEntries(
          names.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
        );
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _onSearch(String track, String period, int minGoal, Set<String> taken, Set<String> mustMap) {
    final profile = StudentProfile(
      targetTrack: track,
      takenModules: taken,
      preferredPeriod: period,
      minTrackModsGoal: minGoal,
      mustMapModules: mustMap,
    );
    final results = _recommender.recommend(_allMappings, profile);
    setState(() {
      _results = results;
      _hasQueried = true;
      _queriedTrack = track;
      _queriedMustMap = Set.of(mustMap);
      _queriedGoal = minGoal;
    });
  }

  String _trackRulesText() {
    if (_queriedTrack.isEmpty) return '';
    final slots = _engine.getCoreSlots(_queriedTrack);
    final coreStr = slots.map((s) => s.join(' or ')).join(', ');
    return '2 of 3 cores (${coreStr}) + 4 track electives';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(body: Center(child: Text('Error: $_error')));
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: MediaQuery.of(context).size.width * 0.20,
                  child: _FormPanel(
                    trackNames: _trackNames,
                    moduleNames: _moduleNames,
                    onSearch: _onSearch,
                  ),
                ),
                Expanded(child: _buildResultsPanel()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final rules = _trackRulesText();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 32),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('GEXP Exchange Mapper', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
                SizedBox(height: 4),
                Text('Find the best partner universities for your CSD exchange', style: TextStyle(fontSize: 14, color: Colors.white70)),
              ],
            ),
          ),
          if (rules.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(left: 24),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.info_outline, color: Colors.white70, size: 16),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Text(
                      '$_queriedTrack track: $rules',
                      style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildResultsPanel() {
    if (!_hasQueried) {
      return const Center(
        child: Text('Configure filters and press Search', style: TextStyle(fontSize: 16, color: Colors.grey)),
      );
    }
    if (_results.isEmpty) {
      return const Center(
        child: Text('No universities match your criteria.', style: TextStyle(fontSize: 16, color: Colors.grey)),
      );
    }
    final isNoTrack = _queriedTrack.isEmpty;
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossCount = constraints.maxWidth > 1200 ? 4 : (constraints.maxWidth > 700 ? 3 : 2);
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '${_results.length} universit${_results.length == 1 ? "y" : "ies"} found',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossCount,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: crossCount >= 4 ? 1.4 : (crossCount == 3 ? 1.3 : 1.5),
                  ),
                  itemCount: _results.length,
                  itemBuilder: (ctx, i) => _buildSummaryCard(_results[i], isNoTrack),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showDetailModal(UniRecommendation rec, bool isNoTrack) {
    final allHits = [...rec.trackHits, ...rec.generalHits];
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 900, maxHeight: MediaQuery.of(context).size.height * 0.85),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(rec.university, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(ctx).pop()),
                  ],
                ),
                if (rec.period.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text('Period: ${rec.period}', style: const TextStyle(color: Colors.black54))),
                if (rec.isIdeal)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(6)),
                      child: const Text('Meets your goal', style: TextStyle(fontSize: 11, color: Color(0xFF166534), fontWeight: FontWeight.w600)),
                    ),
                  ),
                if (!isNoTrack && rec.trackHits.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildTrackProgress(rec),
                ],
                const SizedBox(height: 16),
                Row(children: [
                  _statBadge('Track', rec.trackHits.length, const Color(0xFF4F46E5)),
                  const SizedBox(width: 8),
                  _statBadge('General', rec.generalHits.length, const Color(0xFF0891B2)),
                  const SizedBox(width: 8),
                  _statBadge('Total', allHits.length, const Color(0xFF7C3AED)),
                ]),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(child: _buildTable(allHits)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(UniRecommendation rec, bool isNoTrack) {
    final allHits = [...rec.trackHits, ...rec.generalHits];
    // Determine which must-map modules this university satisfies
    final matchedMustMap = _queriedMustMap.where((code) =>
        allHits.any((h) => h.sutdCode == code)).toList();
    return InkWell(
      onTap: () => _showDetailModal(rec, isNoTrack),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: rec.isIdeal ? const Color(0xFF4F46E5).withOpacity(0.4) : const Color(0xFFE2E8F0)),
          boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 4, offset: Offset(0, 1))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(rec.university, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold), maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
              if (rec.isIdeal)
                const Icon(Icons.check_circle, size: 14, color: Color(0xFF166534)),
            ]),
            const SizedBox(height: 4),
            if (rec.period.isNotEmpty)
              Text('Period: ${rec.period}', style: const TextStyle(fontSize: 10, color: Colors.black54)),
            if (matchedMustMap.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 2,
                children: matchedMustMap.map((code) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF9C3),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFFFBBF24), width: 0.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star, size: 10, color: Color(0xFFD97706)),
                      const SizedBox(width: 2),
                      Text(code, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Color(0xFF92400E))),
                    ],
                  ),
                )).toList(),
              ),
            ],
            const Spacer(),
            Row(children: [
              _statBadge('T', rec.trackHits.length, const Color(0xFF4F46E5)),
              const SizedBox(width: 4),
              _statBadge('G', rec.generalHits.length, const Color(0xFF0891B2)),
              const Spacer(),
              Text('${allHits.length}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
              const SizedBox(width: 2),
              const Icon(Icons.arrow_forward_ios, size: 9, color: Color(0xFF94A3B8)),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _statBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text('$label: $count', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
    );
  }

  Widget _buildTrackProgress(UniRecommendation rec) {
    final pct = _queriedGoal > 0 ? (rec.trackHits.length / _queriedGoal).clamp(0.0, 1.0) : 1.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Track hits: ${rec.trackHits.length} / $_queriedGoal goal (${(pct * 100).toStringAsFixed(0)}%)',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 6,
            backgroundColor: const Color(0xFFE2E8F0),
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF4F46E5)),
          ),
        ),
      ],
    );
  }

  Widget _buildTable(List<ModuleHit> allHits) {
    return Table(
      columnWidths: const {
        0: FlexColumnWidth(1.2),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(1.2),
        3: FlexColumnWidth(2),
        4: FlexColumnWidth(1),
      },
      border: TableBorder.all(color: Color(0xFFE2E8F0)),
      children: [
        TableRow(
          decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
          children: const [
            Padding(padding: EdgeInsets.all(8), child: Text('SUTD Code', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
            Padding(padding: EdgeInsets.all(8), child: Text('SUTD Module', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
            Padding(padding: EdgeInsets.all(8), child: Text('Overseas Code', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
            Padding(padding: EdgeInsets.all(8), child: Text('Overseas Module', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
            Padding(padding: EdgeInsets.all(8), child: Text('Category', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
          ],
        ),
        ...allHits.map((h) {
          final isMustMap = _queriedMustMap.contains(h.sutdCode);
          final rowColor = isMustMap ? const Color(0xFFFEF9C3) : null;
          final textStyle = isMustMap
              ? const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)
              : const TextStyle(fontSize: 12);
          return TableRow(
            decoration: rowColor != null ? BoxDecoration(color: rowColor) : null,
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  if (isMustMap) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.star, size: 14, color: Color(0xFFD97706))),
                  Expanded(child: Text(h.sutdCode, style: textStyle)),
                ]),
              ),
              Padding(padding: const EdgeInsets.all(8), child: Text(h.sutdName, style: textStyle)),
              Padding(padding: const EdgeInsets.all(8), child: Text(h.hostCode, style: textStyle)),
              Padding(padding: const EdgeInsets.all(8), child: Text(h.hostTitle, style: textStyle)),
              Padding(padding: const EdgeInsets.all(8), child: _catChip(h.category)),
            ],
          );
        }),
      ],
    );
  }

  Widget _catChip(String category) {
    final lc = category.toLowerCase();
    Color bg;
    Color fg;
    String label;
    if (lc.contains('core')) {
      bg = const Color(0xFFDCFCE7);
      fg = const Color(0xFF166534);
      label = 'Core';
    } else if (lc.contains('elective') && !lc.contains('csd')) {
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF0369A1);
      label = 'Elective';
    } else {
      bg = const Color(0xFFF1F5F9);
      fg = const Color(0xFF475569);
      label = 'CSD';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: TextStyle(fontSize: 11, color: fg, fontWeight: FontWeight.w600)),
    );
  }
}

// ==========================================================================
// _FormPanel — self-contained form that only triggers parent rebuild on Search
// ==========================================================================
class _FormPanel extends StatefulWidget {
  final List<String> trackNames;
  final Map<String, String> moduleNames;
  final void Function(String track, String period, int minGoal, Set<String> taken, Set<String> mustMap) onSearch;

  const _FormPanel({
    required this.trackNames,
    required this.moduleNames,
    required this.onSearch,
  });

  @override
  State<_FormPanel> createState() => _FormPanelState();
}

class _FormPanelState extends State<_FormPanel> {
  String _selectedTrack = '';
  String _selectedPeriod = '';
  int _minGoal = 1;
  final Set<String> _takenModules = {};
  final Set<String> _mustMapModules = {};

  static const _defaultTaken = {'50.001', '50.002', '50.003', '50.004', '50.005'};

  @override
  void initState() {
    super.initState();
    _takenModules.addAll(_defaultTaken);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Track', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            value: _selectedTrack,
            isExpanded: true,
            decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
            items: [
              const DropdownMenuItem(value: '', child: Text('No Track (all CSD)')),
              ...widget.trackNames.map((t) => DropdownMenuItem(value: t, child: Text(t))),
            ],
            onChanged: (v) => setState(() => _selectedTrack = v ?? ''),
          ),
          const SizedBox(height: 12),
          const Text('Period', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          const SizedBox(height: 4),
          Row(
            children: [
              _periodButton('Both', '', const Color(0xFFE9D5FF), const Color(0xFF7C3AED)),
              const SizedBox(width: 6),
              _periodButton('Fall', 'Fall', const Color(0xFFFED7AA), const Color(0xFFC2410C)),
              const SizedBox(width: 6),
              _periodButton('Spring', 'Spring', const Color(0xFFBBF7D0), const Color(0xFF15803D)),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Min modules goal', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          const SizedBox(height: 4),
          Row(
            children: [
              _goalButton(Icons.remove, () { if (_minGoal > 1) setState(() => _minGoal--); }),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('$_minGoal', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              _goalButton(Icons.add, () => setState(() => _minGoal++)),
            ],
          ),
          const SizedBox(height: 12),
          _ModuleTypeahead(
            label: 'Modules already taken',
            moduleNames: widget.moduleNames,
            selected: _takenModules,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 12),
          _ModuleTypeahead(
            label: 'Must-map modules',
            moduleNames: widget.moduleNames,
            selected: _mustMapModules,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => widget.onSearch(
                _selectedTrack,
                _selectedPeriod,
                _minGoal,
                Set.of(_takenModules),
                Set.of(_mustMapModules),
              ),
              icon: const Icon(Icons.search, size: 18),
              label: const Text('Search'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _goalButton(IconData icon, VoidCallback onPressed) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 16),
      ),
    );
  }

  Widget _periodButton(String label, String value, Color bg, Color fg) {
    final isSelected = _selectedPeriod == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedPeriod = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? bg : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? fg.withOpacity(0.5) : const Color(0xFFE2E8F0),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Center(
            child: Text(label, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? fg : const Color(0xFF64748B))),
          ),
        ),
      ),
    );
  }
}

class _ModuleTypeahead extends StatefulWidget {
  final String label;
  final Map<String, String> moduleNames;
  final Set<String> selected;
  final VoidCallback onChanged;

  const _ModuleTypeahead({
    required this.label,
    required this.moduleNames,
    required this.selected,
    required this.onChanged,
  });

  @override
  State<_ModuleTypeahead> createState() => _ModuleTypeaheadState();
}

class _ModuleTypeaheadState extends State<_ModuleTypeahead> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _layerLink = LayerLink();
  OverlayEntry? _overlay;
  List<MapEntry<String, String>> _suggestions = [];

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (!_focusNode.hasFocus) _removeOverlay();
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _removeOverlay();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _removeOverlay() {
    _overlay?.remove();
    _overlay = null;
  }

  void _updateSuggestions(String text) {
    if (text.isEmpty) {
      _removeOverlay();
      setState(() => _suggestions = []);
      return;
    }
    final q = text.toLowerCase();
    final matches = widget.moduleNames.entries
        .where((e) =>
            !widget.selected.contains(e.key) &&
            (e.key.toLowerCase().contains(q) || e.value.toLowerCase().contains(q)))
        .take(8)
        .toList();
    setState(() => _suggestions = matches);
    if (matches.isNotEmpty) {
      _showOverlay();
    } else {
      _removeOverlay();
    }
  }

  void _showOverlay() {
    _removeOverlay();
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final overlay = Overlay.of(context);
    _overlay = OverlayEntry(
      builder: (ctx) => Positioned(
        width: 320,
        child: CompositedTransformFollower(
          link: _layerLink,
          offset: const Offset(0, 40),
          showWhenUnlinked: false,
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: _suggestions.length,
                itemBuilder: (ctx, i) {
                  final e = _suggestions[i];
                  return InkWell(
                    onTap: () {
                      _selectModule(e.key);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Text('${e.key}  ${e.value}', style: const TextStyle(fontSize: 12)),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_overlay!);
  }

  void _selectModule(String code) {
    widget.selected.add(code);
    _controller.clear();
    _removeOverlay();
    setState(() => _suggestions = []);
    widget.onChanged();
  }

  void _removeModule(String code) {
    widget.selected.remove(code);
    widget.onChanged();
    setState(() {});
  }

  void _handleSubmit(String text) {
    if (text.isEmpty) return;
    final q = text.toLowerCase();
    final exact = widget.moduleNames.keys.where((k) => k.toLowerCase() == q).toList();
    if (exact.isNotEmpty && !widget.selected.contains(exact.first)) {
      _selectModule(exact.first);
      return;
    }
    if (_suggestions.length == 1) {
      _selectModule(_suggestions.first.key);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: widget.selected.map((code) {
            return Chip(
              label: Text(code, style: const TextStyle(fontSize: 11)),
              deleteIcon: const Icon(Icons.close, size: 14),
              onDeleted: () => _removeModule(code),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            );
          }).toList(),
        ),
        const SizedBox(height: 4),
        CompositedTransformTarget(
          link: _layerLink,
          child: TextFormField(
            controller: _controller,
            focusNode: _focusNode,
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(
              isDense: true,
              hintText: 'Type module code or name...',
              hintStyle: TextStyle(fontSize: 12),
              border: OutlineInputBorder(),
            ),
            onChanged: _updateSuggestions,
            onFieldSubmitted: _handleSubmit,
          ),
        ),
      ],
    );
  }
}
