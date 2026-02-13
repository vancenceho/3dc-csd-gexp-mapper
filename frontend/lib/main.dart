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
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F46E5)), useMaterial3: true),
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
  String _selectedTrack = '';
  String _selectedPeriod = '';
  int _minGoal = 1;
  final Set<String> _takenModules = {};
  final Set<String> _mustMapModules = {};
  List<String> _trackNames = [];
  Map<String, String> _moduleNames = {};
  List<UniRecommendation> _results = [];
  bool _hasQueried = false;

  @override
  void initState() { super.initState(); _init(); }

  Future<void> _init() async {
    try {
      _engine = TrackEngine(sutdTracksData);
      _recommender = Recommender(_engine);
      _trackNames = _engine.trackNames();
      _moduleNames = _engine.moduleNames;
      _allMappings = await loadMappings();
      setState(() => _loading = false);
    } catch (e) {
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  void _runQuery() {
    final profile = StudentProfile(
      takenModules: _takenModules, targetTrack: _selectedTrack,
      minTrackModsGoal: _minGoal, preferredPeriod: _selectedPeriod,
      mustMapModules: _mustMapModules,
    );
    setState(() { _results = _recommender.recommend(_allMappings, profile); _hasQueried = true; });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_error != null) return Scaffold(body: Center(child: Text('Error: $_error', style: const TextStyle(color: Colors.red))));
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _buildHeader(), const SizedBox(height: 24),
            _buildFormCard(), const SizedBox(height: 24),
            if (_hasQueried) _buildResults(),
          ]),
        )),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('GEXP Exchange Mapper', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
        SizedBox(height: 8),
        Text('Find the best exchange universities for your CSD specialisation track.', style: TextStyle(fontSize: 14, color: Colors.white70)),
      ]),
    );
  }

  Widget _buildFormCard() {
    final isNoTrack = _selectedTrack.isEmpty;
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Specialisation Track', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: _selectedTrack,
          decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
          items: [const DropdownMenuItem(value: '', child: Text('No Track (show all CSD modules)')), ..._trackNames.map((t) => DropdownMenuItem(value: t, child: Text(t)))],
          onChanged: (v) => setState(() => _selectedTrack = v ?? ''),
        ),
        const SizedBox(height: 16),
        const Text('Preferred Period', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: _selectedPeriod,
          decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
          items: const [DropdownMenuItem(value: '', child: Text('Both (Fall + Spring)')), DropdownMenuItem(value: 'Fall', child: Text('Fall')), DropdownMenuItem(value: 'Spring', child: Text('Spring'))],
          onChanged: (v) => setState(() => _selectedPeriod = v ?? ''),
        ),
        const SizedBox(height: 16),
        Text(isNoTrack ? 'Min Modules Goal: $_minGoal' : 'Min Track Modules Goal: $_minGoal', style: const TextStyle(fontWeight: FontWeight.w600)),
        Slider(value: _minGoal.toDouble(), min: 1, max: 6, divisions: 5, label: '$_minGoal', onChanged: (v) => setState(() => _minGoal = v.round())),
        const SizedBox(height: 16),
        _buildChips('Modules Already Taken', 'These will be excluded from results', _takenModules, (c) => setState(() { _takenModules.contains(c) ? _takenModules.remove(c) : _takenModules.add(c); })),
        const SizedBox(height: 16),
        _buildChips('Must-Map Modules', 'Only show unis that can map ALL of these', _mustMapModules, (c) => setState(() { _mustMapModules.contains(c) ? _mustMapModules.remove(c) : _mustMapModules.add(c); })),
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(
          onPressed: _runQuery, icon: const Icon(Icons.search), label: const Text('Find Universities'),
          style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
        )),
      ])),
    );
  }

  Widget _buildChips(String title, String sub, Set<String> sel, void Function(String) toggle) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      Text(sub, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: _moduleNames.entries.map((e) {
        return FilterChip(
          label: Text('${e.key} ${e.value}', style: const TextStyle(fontSize: 11)),
          selected: sel.contains(e.key), onSelected: (_) => toggle(e.key),
          selectedColor: const Color(0xFFDDD6FE), checkmarkColor: const Color(0xFF4F46E5),
        );
      }).toList()),
    ]);
  }

  Widget _buildResults() {
    if (_results.isEmpty) return const Card(child: Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No universities match your criteria.', style: TextStyle(fontSize: 16, color: Colors.grey)))));
    final isNoTrack = _selectedTrack.isEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${_results.length} universit${_results.length == 1 ? "y" : "ies"} found', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      const SizedBox(height: 12),
      ..._results.map((rec) => _buildCard(rec, isNoTrack)),
    ]);
  }

  Widget _buildCard(UniRecommendation rec, bool isNoTrack) {
    final statusLabel = rec.isIdeal ? (isNoTrack ? 'MEETS GOAL' : 'IDEAL') : 'VIABLE';
    final statusColor = rec.isIdeal ? const Color(0xFF16A34A) : const Color(0xFFCA8A04);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(rec.university, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          if (rec.period.isNotEmpty) Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: rec.period == 'Fall' ? const Color(0xFFFEF3C7) : const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(4)),
            child: Text(rec.period, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
            child: Text(statusLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: statusColor)),
          ),
        ]),
        const SizedBox(height: 4),
        Text('${rec.viabilityCount} mappable  \u2022  ${rec.trackHits.length} ${isNoTrack ? "meet goal" : "ideal"}  \u2022  ${rec.generalHits.length} general', style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 12),
        if (rec.trackHits.isNotEmpty) _buildTable('TRACK MODULES (${rec.trackHits.length})', rec.trackHits),
        if (rec.generalHits.isNotEmpty) _buildTable('GENERAL CSD (${rec.generalHits.length})', rec.generalHits),
      ])),
    );
  }

  Widget _buildTable(String title, List<ModuleHit> hits) {
    return Padding(padding: const EdgeInsets.only(top: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
      const SizedBox(height: 4),
      Table(
        columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(3), 2: IntrinsicColumnWidth()},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0)))),
            children: const [
              Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('SUTD Module', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600))),
              Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('Host Course', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600))),
              Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('Category', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600))),
            ],
          ),
          ...hits.map((h) => TableRow(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9)))),
            children: [
              Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2), child: Text('${h.sutdCode} ${h.sutdName}', style: const TextStyle(fontSize: 11))),
              Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2), child: Text('${h.hostCode} \u2014 ${h.hostTitle}', style: const TextStyle(fontSize: 11))),
              Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2), child: _catChip(h.category)),
            ],
          )),
        ],
      ),
    ]));
  }

  Widget _catChip(String category) {
    final lc = category.toLowerCase();
    final Color bg; final Color fg; final String label;
    if (lc.contains('core')) { bg = const Color(0xFFFEF3C7); fg = const Color(0xFF92400E); label = 'Core'; }
    else if (lc.contains('elective') && !lc.contains('csd')) { bg = const Color(0xFFE0F2FE); fg = const Color(0xFF0369A1); label = 'Elective'; }
    else { bg = const Color(0xFFF1F5F9); fg = const Color(0xFF475569); label = 'CSD'; }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(label, style: TextStyle(fontSize: 10, color: fg, fontWeight: FontWeight.w600)),
    );
  }
}
