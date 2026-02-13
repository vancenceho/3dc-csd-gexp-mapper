// =============================================================================
// lib/track_engine.dart — Track requirement logic: classify, remaining needs
// =============================================================================
//
// Port of Python src/track_engine.py.
//
// Key design rules (from SUTD website):
// - Track completion = 2 out of 3 core subjects + 4 track electives
// - Core courses are NOT recognised as track electives
// - Any ISTD elective (50.xxx) not used as a core counts as a track elective
// - Certain cross-pillar courses (01.xxx, 30.xxx, 40.xxx, 60.xxx) are listed
//   as track electives for specific tracks
// - CSD_ELECTIVE is always "general_csd" — does NOT count toward track reqs
// - Mandatory cores (50.001–50.005) are NOT counted as track-relevant

class TrackEngine {
  final Map<String, dynamic> _data;
  final Map<String, String> _moduleNames;
  final Set<String> _mandatoryCores;
  final Map<String, dynamic> _tracks;

  TrackEngine(this._data)
      : _moduleNames = (_data['master_module_names'] as Map<String, dynamic>?)
                ?.map((k, v) => MapEntry(k, v.toString())) ??
            <String, String>{},
        _mandatoryCores =
            ((_data['mandatory_cores'] as List<dynamic>?) ?? <dynamic>[])
                .cast<String>()
                .toSet(),
        _tracks =
            (_data['tracks'] as Map<String, dynamic>?) ?? <String, dynamic>{};

  // ------------------------------------------------------------------
  // Public properties
  // ------------------------------------------------------------------

  /// The set of mandatory CSD core codes (e.g. 50.001–50.005).
  Set<String> get mandatoryCores => Set.of(_mandatoryCores);

  /// Master module-code → name dictionary.
  Map<String, String> get moduleNames => Map.of(_moduleNames);

  // ------------------------------------------------------------------
  // Public methods
  // ------------------------------------------------------------------

  /// Return a list of all available track names.
  List<String> trackNames() => _tracks.keys.toList();

  /// Return the OR-group core slots for a track.
  ///
  /// Each inner list is one "slot". Any code in the inner list satisfies
  /// that slot.  E.g. [["50.007","40.319"], ["50.039"], ["50.021"]]
  List<List<String>> getCoreSlots(String trackName) {
    _validateTrack(trackName);
    final cores = _tracks[trackName]!['track_cores'] as List<dynamic>;
    return cores
        .map((slot) => (slot as List<dynamic>).cast<String>().toList())
        .toList();
  }

  /// Classify a module code for a given track.
  ///
  /// Returns one of: "track_core", "track_elective", "general_csd",
  /// "not_relevant".
  String classify(String code, String trackName) {
    _validateTrack(trackName);

    // CSD_ELECTIVE is always general — graduation credit, not track
    if (code == 'CSD_ELECTIVE') return 'general_csd';

    // Mandatory CSD cores (50.001–50.005) are not track-relevant
    if (_mandatoryCores.contains(code)) return 'not_relevant';

    final track = _tracks[trackName]! as Map<String, dynamic>;
    final coreSlots = (track['track_cores'] as List<dynamic>)
        .map((s) => (s as List<dynamic>).cast<String>().toList())
        .toList();
    final listedElectives =
        ((track['track_electives'] as List<dynamic>?) ?? <dynamic>[])
            .cast<String>()
            .toList();

    // Gather all core codes across all slots
    final allCoreCodes = <String>{};
    for (final slot in coreSlots) {
      allCoreCodes.addAll(slot);
    }

    if (allCoreCodes.contains(code)) return 'track_core';

    // Check if code is a track elective
    if (listedElectives.contains(code)) return 'track_elective';

    if (_isIstdElective(code, allCoreCodes)) return 'track_elective';

    return 'not_relevant';
  }

  /// Compute how many core slots and elective slots are still unfilled.
  ///
  /// Returns (coresNeeded, electivesNeeded).
  (int, int) remainingNeeds(String trackName, Set<String> takenModules) {
    _validateTrack(trackName);

    final completionRule =
        (_data['track_completion_rule'] as Map<String, dynamic>?) ??
            <String, dynamic>{};
    final requiredCores = (completionRule['required_cores'] as int?) ?? 2;
    final requiredElectives =
        (completionRule['required_electives'] as int?) ?? 4;

    final track = _tracks[trackName]! as Map<String, dynamic>;
    final coreSlots = (track['track_cores'] as List<dynamic>)
        .map((s) => (s as List<dynamic>).cast<String>().toList())
        .toList();

    // Count how many core SLOTS are satisfied
    int slotsFilled = 0;
    for (final slot in coreSlots) {
      if (slot.any((code) => takenModules.contains(code))) {
        slotsFilled++;
      }
    }
    final coresNeeded = (requiredCores - slotsFilled).clamp(0, requiredCores);

    // Gather all core codes
    final allCoreCodes = <String>{};
    for (final slot in coreSlots) {
      allCoreCodes.addAll(slot);
    }

    final listedElectives =
        ((track['track_electives'] as List<dynamic>?) ?? <dynamic>[])
            .cast<String>()
            .toSet();

    int electivesFilled = 0;
    for (final code in takenModules) {
      if (allCoreCodes.contains(code)) continue; // cores don't count
      if (_mandatoryCores.contains(code)) continue;
      if (code == 'CSD_ELECTIVE') continue;
      if (listedElectives.contains(code) ||
          _isIstdElective(code, allCoreCodes)) {
        electivesFilled++;
      }
    }
    final electivesNeeded =
        (requiredElectives - electivesFilled).clamp(0, requiredElectives);

    return (coresNeeded, electivesNeeded);
  }

  // ------------------------------------------------------------------
  // Internal helpers
  // ------------------------------------------------------------------

  void _validateTrack(String trackName) {
    if (!_tracks.containsKey(trackName)) {
      throw ArgumentError('Unknown track: "$trackName"');
    }
  }

  /// True if code is a 50.xxx ISTD elective that is NOT a core for the
  /// current track and NOT a mandatory core.
  bool _isIstdElective(String code, Set<String> allCoreCodes) {
    if (!code.startsWith('50.')) return false;
    if (_mandatoryCores.contains(code)) return false;
    if (allCoreCodes.contains(code)) return false;
    return true;
  }
}
