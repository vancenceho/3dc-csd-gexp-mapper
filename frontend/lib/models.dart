// =============================================================================
// lib/models.dart — Pure data structures for the GEXP Exchange Mapper
// =============================================================================

/// Represents a student's academic profile and exchange preferences.
class StudentProfile {
  /// Set of SUTD module codes already completed (e.g. {"50.001", "50.042"})
  final Set<String> takenModules;

  /// The CSD specialisation track name (e.g. "Security")
  final String targetTrack;

  /// Minimum number of track-relevant modules the student
  /// wants to clear during exchange
  final int minTrackModsGoal;

  /// "Fall", "Spring", or "" for both
  final String preferredPeriod;

  /// Set of SUTD module codes the student *must* be able to map at the
  /// exchange university. Only universities offering ALL are returned.
  final Set<String> mustMapModules;

  StudentProfile({
    Set<String>? takenModules,
    this.targetTrack = '',
    this.minTrackModsGoal = 1,
    this.preferredPeriod = '',
    Set<String>? mustMapModules,
  })  : takenModules = takenModules ?? <String>{},
        mustMapModules = mustMapModules ?? <String>{};
}

/// One row from the GEXP Mapping sheet — a host course mapped to an SUTD code.
class ModuleMapping {
  final String university;
  final String hostCode;
  final String hostTitle;
  final String sutdCode;
  final String sutdTitle;
  final String period;
  final String remarks;

  ModuleMapping({
    required this.university,
    required this.hostCode,
    required this.hostTitle,
    required this.sutdCode,
    this.sutdTitle = '',
    this.period = '',
    this.remarks = '',
  });

  /// Construct from a decoded JSON map (from mappings_generated.json).
  factory ModuleMapping.fromJson(Map<String, dynamic> json) {
    return ModuleMapping(
      university: json['university'] as String,
      hostCode: json['host_code'] as String,
      hostTitle: json['host_title'] as String,
      sutdCode: json['sutd_code'] as String,
      sutdTitle: (json['sutd_title'] as String?) ?? '',
      period: (json['period'] as String?) ?? '',
      remarks: (json['remarks'] as String?) ?? '',
    );
  }
}

/// A single module match at a university, with classification info.
class ModuleHit {
  final String sutdCode;
  final String sutdName;
  final String hostCode;
  final String hostTitle;

  /// "track_core", "track_elective", or "CSD_ELECTIVE"
  final String category;

  ModuleHit({
    required this.sutdCode,
    required this.sutdName,
    required this.hostCode,
    required this.hostTitle,
    required this.category,
  });
}

/// Aggregated recommendation for one university.
class UniRecommendation {
  final String university;
  final List<ModuleHit> trackHits;
  final List<ModuleHit> generalHits;
  final bool isIdeal;
  final int viabilityCount;
  final String period;

  UniRecommendation({
    required this.university,
    List<ModuleHit>? trackHits,
    List<ModuleHit>? generalHits,
    this.isIdeal = false,
    this.viabilityCount = 0,
    this.period = '',
  })  : trackHits = trackHits ?? <ModuleHit>[],
        generalHits = generalHits ?? <ModuleHit>[];
}
