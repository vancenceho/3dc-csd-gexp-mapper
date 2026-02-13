// =============================================================================
// test/integration_test.dart — Port of tests/test_integration.py
// =============================================================================
//
// End-to-end tests wiring TrackEngine + Recommender + real JSON mappings.
// Unlike the Python tests that read from Excel, these read from the
// pre-exported mappings_generated.json baked into assets.
//
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gexp_exchange_mapper_flutter/data/sutd_tracks.dart';
import 'package:gexp_exchange_mapper_flutter/models.dart';
import 'package:gexp_exchange_mapper_flutter/recommender.dart';
import 'package:gexp_exchange_mapper_flutter/track_engine.dart';

/// Load mappings from the JSON file directly (no Flutter rootBundle in tests).
List<ModuleMapping> _loadMappingsSync() {
  final file = File('lib/data/mappings_generated.json');
  if (!file.existsSync()) {
    throw StateError('mappings_generated.json not found — run export script first');
  }
  final raw = jsonDecode(file.readAsStringSync()) as List;
  return raw.map((e) => ModuleMapping.fromJson(e as Map<String, dynamic>)).toList();
}

void main() {
  late TrackEngine engine;
  late Recommender rec;
  late List<ModuleMapping> mappings;

  setUpAll(() {
    engine = TrackEngine(sutdTracksData);
    rec = Recommender(engine);
    mappings = _loadMappingsSync();
  });

  // =========================================================================
  // Smoke Tests
  // =========================================================================
  group('Smoke', () {
    test('load returns nonempty', () {
      expect(mappings.length, greaterThan(100));
    });

    test('all sutd codes normalised', () {
      final pat = RegExp(r'^\d{2}\.\d{3}$');
      for (final m in mappings) {
        if (m.sutdCode == 'CSD_ELECTIVE') continue;
        expect(pat.hasMatch(m.sutdCode), isTrue,
            reason: 'Bad code: ${m.sutdCode} from ${m.university}');
      }
    });

    test('universities present', () {
      final unis = mappings.map((m) => m.university).toSet();
      expect(unis.length, greaterThanOrEqualTo(50));
    });

    test('recommend returns results', () {
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = rec.recommend(mappings, profile);
      expect(recs.length, greaterThanOrEqualTo(1));
    });

    test('recommend all periods', () {
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: '');
      final recs = rec.recommend(mappings, profile);
      expect(recs.length, greaterThanOrEqualTo(1));
      for (final r in recs) {
        expect(r.period, anyOf('Fall', 'Spring'));
      }
    });

    test('both equals fall plus spring real data', () {
      final both = rec.recommend(
          mappings, StudentProfile(targetTrack: 'Security', preferredPeriod: ''));
      final fall = rec.recommend(
          mappings, StudentProfile(targetTrack: 'Security', preferredPeriod: 'Fall'));
      final spring = rec.recommend(
          mappings, StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring'));
      final bothSet =
          both.map((r) => (r.university, r.period, r.viabilityCount)).toSet();
      final combinedSet = [...fall, ...spring]
          .map((r) => (r.university, r.period, r.viabilityCount))
          .toSet();
      expect(bothSet, combinedSet);
    });
  });

  // =========================================================================
  // Track-Specific End-to-End
  // =========================================================================
  group('TrackEndToEnd', () {
    final tracks = [
      'Artificial Intelligence',
      'Data Analytics',
      'Financial Technology',
      'IoT and Intelligent Systems',
      'Security',
      'Software Engineering',
      'Visual Analytics and Computing',
    ];

    for (final trackName in tracks) {
      test('$trackName returns results', () {
        final profile =
            StudentProfile(targetTrack: trackName, preferredPeriod: '');
        final recs = rec.recommend(mappings, profile);
        expect(recs.length, greaterThanOrEqualTo(1),
            reason: 'No results for $trackName');
      });

      test('$trackName no duplicate track hits', () {
        final profile =
            StudentProfile(targetTrack: trackName, preferredPeriod: '');
        final recs = rec.recommend(mappings, profile);
        for (final r in recs) {
          final trackCodes = r.trackHits.map((h) => h.sutdCode).toList();
          expect(trackCodes.length, trackCodes.toSet().length,
              reason:
                  'Duplicate track hits at ${r.university}: $trackCodes');
        }
      });
    }
  });

  // =========================================================================
  // Realistic Scenario
  // =========================================================================
  group('RealisticScenario', () {
    test('student with taken modules', () {
      final profile = StudentProfile(
        takenModules: {'50.042', '50.020'},
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
      );
      final recs = rec.recommend(mappings, profile);
      for (final r in recs) {
        final allCodes = {
          ...r.trackHits.map((h) => h.sutdCode),
          ...r.generalHits.map((h) => h.sutdCode),
        };
        expect(allCodes, isNot(contains('50.042')));
        expect(allCodes, isNot(contains('50.020')));
      }
    });

    test('student high goal fewer ideals', () {
      final profileLow = StudentProfile(
        targetTrack: 'Security',
        preferredPeriod: '',
        minTrackModsGoal: 1,
      );
      final profileHigh = StudentProfile(
        targetTrack: 'Security',
        preferredPeriod: '',
        minTrackModsGoal: 6,
      );
      final recsLow = rec.recommend(mappings, profileLow);
      final recsHigh = rec.recommend(mappings, profileHigh);
      final idealLow = recsLow.where((r) => r.isIdeal).length;
      final idealHigh = recsHigh.where((r) => r.isIdeal).length;
      expect(idealLow, greaterThanOrEqualTo(idealHigh));
    });

    test('output structure', () {
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = rec.recommend(mappings, profile);
      for (final r in recs) {
        expect(r.university.trim(), isNotEmpty);
        expect(r.viabilityCount, greaterThanOrEqualTo(2));
        for (final h in [...r.trackHits, ...r.generalHits]) {
          expect(h.sutdCode, isNotEmpty);
          expect(h.sutdName, isNotEmpty);
          expect(
              h.category,
              anyOf(
                  'track_core', 'track_elective', 'CSD_ELECTIVE'));
        }
      }
    });
  });
}
