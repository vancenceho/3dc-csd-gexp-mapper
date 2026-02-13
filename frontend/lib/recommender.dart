// =============================================================================
// lib/recommender.dart — Recommendation pipeline: filter → classify → rank
// =============================================================================
//
// Port of Python src/recommender.py.
//
// Pipeline:
// 1. Filter mappings by preferred period (row-level).
// 2. Exclude already-taken modules.
// 3. Exclude unrecognised codes (not in master_module_names).
// 4. Group by (university, effective_period).
// 5. For each bucket, classify hits using TrackEngine.
// 6. De-duplicate SUTD codes per bucket (keep first host mapping).
// 7. Apply must-map gate.
// 8. Apply viability gate (≥ 2 mappable modules).
// 9. Set the is_ideal flag.
// 10. Sort: ideal DESC → track_hits count DESC → total count DESC.

import 'models.dart';
import 'track_engine.dart';

/// Minimum number of mappable modules for a university to be recommended.
const int viabilityThreshold = 2;

/// Produces ranked university recommendations for a student profile.
class Recommender {
  final TrackEngine _engine;

  Recommender(this._engine);

  /// Run the full recommendation pipeline.
  List<UniRecommendation> recommend(
    List<ModuleMapping> mappings,
    StudentProfile profile,
  ) {
    final knownCodes = _engine.moduleNames.keys.toSet();
    final trackName = profile.targetTrack;
    final noTrack = trackName.isEmpty;

    // Determine which effective periods to build buckets for
    final List<String> targetPeriods;
    if (profile.preferredPeriod.isNotEmpty) {
      targetPeriods = [profile.preferredPeriod];
    } else {
      targetPeriods = ['Fall', 'Spring'];
    }

    // key = (university, effective_period)
    final uniPeriodRows = <(String, String), List<ModuleMapping>>{};

    for (final m in mappings) {
      // Period filter
      if (!periodMatches(m.period, profile.preferredPeriod)) continue;
      // Taken-module exclusion
      if (profile.takenModules.contains(m.sutdCode)) continue;
      // Unrecognised code exclusion
      if (!knownCodes.contains(m.sutdCode)) continue;

      // Assign the row to the correct (uni, period) bucket(s)
      if (m.period == 'Fall/Spring') {
        for (final tp in targetPeriods) {
          uniPeriodRows.putIfAbsent((m.university, tp), () => []).add(m);
        }
      } else {
        uniPeriodRows
            .putIfAbsent((m.university, m.period), () => [])
            .add(m);
      }
    }

    // Build recommendations per (university, period)
    final results = <UniRecommendation>[];

    for (final entry in uniPeriodRows.entries) {
      final (uni, period) = entry.key;
      final rows = entry.value;

      final trackHits = <ModuleHit>[];
      final generalHits = <ModuleHit>[];
      final seenCodes = <String>{};

      for (final row in rows) {
        final code = row.sutdCode;
        if (seenCodes.contains(code)) continue;
        seenCodes.add(code);

        if (noTrack) {
          // No Track mode — skip mandatory cores, everything else is general
          if (_engine.mandatoryCores.contains(code)) continue;
          final name = _engine.moduleNames[code] ?? code;
          generalHits.add(ModuleHit(
            sutdCode: code,
            sutdName: name,
            hostCode: row.hostCode,
            hostTitle: row.hostTitle,
            category: 'CSD_ELECTIVE',
          ));
        } else {
          final category = _engine.classify(code, trackName);
          if (category == 'not_relevant') continue;

          final name = _engine.moduleNames[code] ?? code;
          final normCat = _normalizeCategory(category);

          final hit = ModuleHit(
            sutdCode: code,
            sutdName: name,
            hostCode: row.hostCode,
            hostTitle: row.hostTitle,
            category: normCat,
          );

          if (category == 'track_core' || category == 'track_elective') {
            trackHits.add(hit);
          } else if (category == 'general_csd') {
            generalHits.add(hit);
          }
        }
      }

      final viabilityCount = trackHits.length + generalHits.length;

      // Must-map gate — every must_map module must be in this bucket
      if (profile.mustMapModules.isNotEmpty) {
        if (!profile.mustMapModules.every((m) => seenCodes.contains(m))) {
          continue;
        }
      }

      // Viability gate
      if (viabilityCount < viabilityThreshold) continue;

      // Ideal flag — in no-track mode, ideal if total ≥ goal
      final bool isIdeal;
      if (noTrack) {
        isIdeal = viabilityCount >= profile.minTrackModsGoal;
      } else {
        isIdeal = trackHits.length >= profile.minTrackModsGoal;
      }

      results.add(UniRecommendation(
        university: uni,
        trackHits: trackHits,
        generalHits: generalHits,
        isIdeal: isIdeal,
        viabilityCount: viabilityCount,
        period: period,
      ));
    }

    // Sort: ideal DESC, then track_hits DESC, then viability DESC
    results.sort((a, b) {
      // is_ideal: true > false
      final idealCmp = (b.isIdeal ? 1 : 0).compareTo(a.isIdeal ? 1 : 0);
      if (idealCmp != 0) return idealCmp;
      // more track hits = better
      final trackCmp = b.trackHits.length.compareTo(a.trackHits.length);
      if (trackCmp != 0) return trackCmp;
      // more total modules = better
      return b.viabilityCount.compareTo(a.viabilityCount);
    });

    return results;
  }
}

/// Check if a mapping's period matches the student's preference.
bool periodMatches(String? rowPeriod, String preference) {
  if (rowPeriod == null) return false;
  if (preference.isEmpty) return true;
  if (rowPeriod == preference) return true;
  if (rowPeriod == 'Fall/Spring') return true;
  return false;
}

/// Map internal category names to the output-facing labels.
String _normalizeCategory(String category) {
  if (category == 'general_csd') return 'CSD_ELECTIVE';
  return category; // "track_core" and "track_elective" stay as-is
}
