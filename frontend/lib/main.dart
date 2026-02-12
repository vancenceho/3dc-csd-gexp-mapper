import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const GexpApp());
}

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
  // TODO: adjust this to your deployed backend URL (no trailing slash).
  // For local testing with `python app.py` use: http://localhost:5000
  static const String backendBaseUrl = 'http://localhost:5001';

  bool _loadingMeta = true;
  bool _loadingResults = false;
  String? _error;

  List<String> _tracks = [];
  Map<String, String> _modules = {};
  Map<String, String> _mandatoryCores = {};

  String _selectedTrack = 'Security';
  String _selectedPeriod = '';
  int _goal = 2;
  final Set<String> _taken = {};
  final Set<String> _mustMap = {};

  List<Recommendation> _results = [];

  @override
  void initState() {
    super.initState();
    _fetchMeta();
  }

  Future<void> _fetchMeta() async {
    setState(() {
      _loadingMeta = true;
      _error = null;
    });

    try {
      final resp = await http.get(Uri.parse('$backendBaseUrl/api/meta'));
      if (resp.statusCode != 200) {
        throw Exception('Meta request failed (${resp.statusCode})');
      }
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final tracks = (data['tracks'] as List<dynamic>).cast<String>();
      final modules = (data['modules'] as Map).map(
        (k, v) => MapEntry(k.toString(), v.toString()),
      );
      final mandatory = (data['mandatory_cores'] as Map).map(
        (k, v) => MapEntry(k.toString(), v.toString()),
      );

      setState(() {
        _tracks = tracks;
        _modules = modules;
        _mandatoryCores = mandatory;
        if (!_tracks.contains(_selectedTrack) && _tracks.isNotEmpty) {
          _selectedTrack = _tracks.first;
        }
        _loadingMeta = false;
      });
    } catch (e) {
      setState(() {
        _loadingMeta = false;
        _error = 'Failed to load metadata: $e';
      });
    }
  }

  Future<void> _runQuery() async {
    setState(() {
      _loadingResults = true;
      _error = null;
    });

    try {
      final body = {
        'track': _selectedTrack.isEmpty ? '' : _selectedTrack,
        'period': _selectedPeriod,
        'goal': _goal,
        'taken': _taken.toList(),
        'must_map': _mustMap.toList(),
      };

      final resp = await http.post(
        Uri.parse('$backendBaseUrl/api/recommend'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );

      if (resp.statusCode != 200) {
        throw Exception('Recommend failed (${resp.statusCode})');
      }

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final results = (data['results'] as List<dynamic>)
          .map((e) => Recommendation.fromJson(e as Map<String, dynamic>))
          .toList();

      setState(() {
        _results = results;
        _loadingResults = false;
      });
    } catch (e) {
      setState(() {
        _loadingResults = false;
        _error = 'Failed to fetch recommendations: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  const Text(
                    '🌏 GEXP Exchange Mapper',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Find partner universities that offer CSD modules for your Term 6 exchange. Filter by specialisation track and required modules.',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.blueGrey.shade600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _loadingMeta
                        ? const Center(child: CircularProgressIndicator())
                        : _error != null
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _error!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(color: Colors.red),
                                    ),
                                    const SizedBox(height: 8),
                                    FilledButton.tonal(
                                      onPressed: _fetchMeta,
                                      child: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              )
                            : SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    _buildFormCard(context),
                                    const SizedBox(height: 16),
                                    _buildResultsCard(context),
                                  ],
                                ),
                              ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormCard(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.blueGrey.shade100),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 220,
                  child: _buildTrackDropdown(),
                ),
                SizedBox(
                  width: 220,
                  child: _buildPeriodDropdown(),
                ),
                SizedBox(
                  width: 120,
                  child: _buildGoalField(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTakenExpansion(),
            const SizedBox(height: 8),
            _buildMustMapExpansion(),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  elevation: 1.5,
                ),
                onPressed: _loadingResults ? null : _runQuery,
                child: _loadingResults
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text('Find Universities'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Specialisation Track',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          value: _selectedTrack.isEmpty ? null : _selectedTrack,
          isExpanded: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items: [
            const DropdownMenuItem(
              value: '',
              child: Text('— No Track —'),
            ),
            ..._tracks.map(
              (t) => DropdownMenuItem(
                value: t,
                child: Text(t),
              ),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _selectedTrack = value ?? '';
            });
          },
        ),
      ],
    );
  }

  Widget _buildPeriodDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Exchange Period',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          value: _selectedPeriod.isEmpty ? null : _selectedPeriod,
          isExpanded: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items: const [
            DropdownMenuItem(
              value: '',
              child: Text('Both (Fall & Spring)'),
            ),
            DropdownMenuItem(
              value: 'Fall',
              child: Text('Fall'),
            ),
            DropdownMenuItem(
              value: 'Spring',
              child: Text('Spring'),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _selectedPeriod = value ?? '';
            });
          },
        ),
      ],
    );
  }

  Widget _buildGoalField() {
    final label = _selectedTrack.isEmpty ? 'Module Goal' : 'Track Goal';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        TextFormField(
          initialValue: _goal.toString(),
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          onChanged: (v) {
            final parsed = int.tryParse(v);
            if (parsed != null && parsed >= 1 && parsed <= 6) {
              setState(() {
                _goal = parsed;
              });
            }
          },
        ),
      ],
    );
  }

  Widget _buildTakenExpansion() {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      title: const Text(
        "Modules I've already taken",
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF4F46E5), // accent purple
        ),
      ),
      subtitle: Text(
        '${_mandatoryCores.length} cores always included + ${_modules.length} electives',
        style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
      ),
      children: [
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'CSD Mandatory Cores (always taken by Term 6)',
            style: TextStyle(
              fontSize: 12,
              color: Colors.blueGrey.shade600,
            ),
          ),
        ),
        const SizedBox(height: 4),
        _buildModuleGrid(
          _mandatoryCores.entries.toList(),
          disabled: true,
          preChecked: true,
          onToggle: null,
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            "Electives (check any you've already taken)",
            style: TextStyle(
              fontSize: 12,
              color: Colors.blueGrey.shade600,
            ),
          ),
        ),
        const SizedBox(height: 4),
        _buildModuleGrid(
          _modules.entries.toList(),
          isTakenList: true,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildMustMapExpansion() {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      title: const Text(
        'Must-Map Modules (only show universities that offer these)',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF4F46E5),
        ),
      ),
      subtitle: Text(
        'Check any SUTD modules you must be able to map at the exchange university.',
        style: TextStyle(fontSize: 12, color: Colors.blueGrey),
      ),
      children: [
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            "Universities that don't offer all selected modules will be filtered out.",
            style: TextStyle(
              fontSize: 12,
              color: Colors.blueGrey.shade600,
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildModuleGrid(
          _modules.entries.toList(),
          isMustMapList: true,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildModuleGrid(
    List<MapEntry<String, String>> modules, {
    bool disabled = false,
    bool preChecked = false,
    bool isTakenList = false,
    bool isMustMapList = false,
    void Function(String code, bool checked)? onToggle,
  }) {
    // Compact "plain" checkboxes laid out in multiple columns.
    return Wrap(
      spacing: 16,
      runSpacing: 4,
      children: modules.map((entry) {
        final code = entry.key;
        final name = entry.value;

        bool checked = preChecked;
        bool effectiveDisabled = disabled;

        if (isTakenList) {
          checked = _taken.contains(code);
          if (_mustMap.contains(code)) {
            effectiveDisabled = true;
          }
        } else if (isMustMapList) {
          checked = _mustMap.contains(code);
          if (_taken.contains(code)) {
            effectiveDisabled = true;
          }
        }

        return SizedBox(
          width: 360, // ~2 columns on desktop
          child: Opacity(
            opacity: disabled ? 0.6 : 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: checked,
                  onChanged: effectiveDisabled
                      ? null
                      : (val) {
                          final newVal = val ?? false;
                          setState(() {
                            if (isTakenList) {
                              if (newVal) {
                                _taken.add(code);
                                _mustMap.remove(code);
                              } else {
                                _taken.remove(code);
                              }
                            } else if (isMustMapList) {
                              if (newVal) {
                                _mustMap.add(code);
                                _taken.remove(code);
                              } else {
                                _mustMap.remove(code);
                              }
                            }
                          });
                          onToggle?.call(code, newVal);
                        },
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '$code $name',
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildResultsCard(BuildContext context) {
    if (_results.isEmpty) {
      return Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.blueGrey.shade100),
        ),
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No universities yet. Choose your filters and click "Find Universities".',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final idealCount = _results.where((r) => r.isIdeal).length;
    final total = _results.length;
    final isNoTrack = _selectedTrack.isEmpty;
    final idealLabel = isNoTrack ? 'meet goal' : 'ideal';
    final mustMapCount = _mustMap.length;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.blueGrey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(14)),
              color: Colors.blueGrey.shade50,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '$total',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'universities found',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    if (mustMapCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Filtered to universities offering $mustMapCount must-map module${mustMapCount > 1 ? 's' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.indigo.shade600,
                          ),
                        ),
                      ),
                  ],
                ),
                Text(
                  '$idealCount $idealLabel · ${total - idealCount} viable',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.blueGrey.shade600,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 0),
          ListView.builder(
            padding: const EdgeInsets.all(16),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _results.length,
            itemBuilder: (context, index) {
              final rec = _results[index];
              return _buildResultCard(rec, isNoTrack: isNoTrack);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(Recommendation rec, {required bool isNoTrack}) {
    final badgeColor =
        rec.isIdeal ? const Color(0xFF15803D) : const Color(0xFF92400E);
    final badgeBg =
        rec.isIdeal ? const Color(0xFFDCFCE7) : const Color(0xFFFEEBC8);
    final badgeText =
        rec.isIdeal ? (isNoTrack ? 'MEETS GOAL' : 'IDEAL') : 'VIABLE';

    final periodChip = rec.period == null || rec.period!.isEmpty
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: rec.period == 'Fall'
                  ? const Color(0xFFFEF3C7)
                  : const Color(0xFFDBEAFE),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              rec.period!,
              style: TextStyle(
                fontSize: 11,
                color: rec.period == 'Fall'
                    ? const Color(0xFF92400E)
                    : const Color(0xFF1E40AF),
              ),
            ),
          );

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.blueGrey.shade100.withOpacity(0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      rec.university,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (periodChip != null) periodChip,
                  ],
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: badgeColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${rec.viabilityCount} modules',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blueGrey.shade600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (rec.trackHits.isNotEmpty)
              _buildHitsTable(
                title: 'TRACK MODULES (${rec.trackHits.length})',
                hits: rec.trackHits,
              ),
            if (rec.generalHits.isNotEmpty)
              _buildHitsTable(
                title:
                    '${_selectedTrack.isEmpty ? "CSD MODULES" : "CSD MODULES"} (${rec.generalHits.length})',
                hits: rec.generalHits,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHitsTable({
    required String title,
    required List<Hit> hits,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
              color: Colors.blueGrey.shade600,
            ),
          ),
          const SizedBox(height: 4),
          Table(
            columnWidths: const {
              0: FlexColumnWidth(2),
              1: FlexColumnWidth(2),
              2: FlexColumnWidth(1),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              const TableRow(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'SUTD',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Host',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Type',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              ...hits.map(
                (h) => TableRow(
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFF1F5F9)),
                    ),
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 4, horizontal: 2),
                      child: Text(
                        '${h.sutdCode} ${h.sutdName}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 4, horizontal: 2),
                      child: Text(
                        '${h.hostCode} — ${h.hostTitle}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 4, horizontal: 2),
                      child: _buildCategoryChip(h.category),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String category) {
    // Normalise server categories so both backend and sample data map nicely.
    final normalised = category.toLowerCase();

    Color bg;
    Color fg;
    String label;

    if (normalised.contains('core')) {
      // e.g. "track_core", "core"
      bg = const Color(0xFFEDE9FE);
      fg = const Color(0xFF6D28D9);
      label = 'Core';
    } else if (normalised.contains('elective')) {
      // e.g. "track_elective", "csd_elective"
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF0369A1);
      label = 'Elective';
    } else {
      bg = const Color(0xFFF1F5F9);
      fg = const Color(0xFF64748B);
      label = 'General';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: fg,
        ),
      ),
    );
  }
}

class Recommendation {
  final String university;
  final String? period;
  final bool isIdeal;
  final int viabilityCount;
  final List<Hit> trackHits;
  final List<Hit> generalHits;

  Recommendation({
    required this.university,
    required this.period,
    required this.isIdeal,
    required this.viabilityCount,
    required this.trackHits,
    required this.generalHits,
  });

  factory Recommendation.fromJson(Map<String, dynamic> json) {
    return Recommendation(
      university: json['university'] as String,
      period: json['period'] as String?,
      isIdeal: json['is_ideal'] as bool,
      viabilityCount: json['viability_count'] as int,
      trackHits: (json['track_hits'] as List<dynamic>)
          .map((e) => Hit.fromJson(e as Map<String, dynamic>))
          .toList(),
      generalHits: (json['general_hits'] as List<dynamic>)
          .map((e) => Hit.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class Hit {
  final String sutdCode;
  final String sutdName;
  final String hostCode;
  final String hostTitle;
  final String category;

  Hit({
    required this.sutdCode,
    required this.sutdName,
    required this.hostCode,
    required this.hostTitle,
    required this.category,
  });

  factory Hit.fromJson(Map<String, dynamic> json) {
    return Hit(
      sutdCode: json['sutd_code'] as String,
      sutdName: json['sutd_name'] as String,
      hostCode: json['host_code'] as String,
      hostTitle: json['host_title'] as String,
      category: json['category'] as String,
    );
  }
}

