// =============================================================================
// test/recommender_test.dart — Port of tests/test_recommender.py
// =============================================================================
import 'package:flutter_test/flutter_test.dart';
import 'package:gexp_exchange_mapper_flutter/data/sutd_tracks.dart';
import 'package:gexp_exchange_mapper_flutter/models.dart';
import 'package:gexp_exchange_mapper_flutter/recommender.dart';
import 'package:gexp_exchange_mapper_flutter/track_engine.dart';

/// Helper to create a ModuleMapping quickly.
ModuleMapping _mm(String university, String hostCode, String sutdCode,
    {String period = 'Spring', String hostTitle = '', String remarks = ''}) {
  return ModuleMapping(
    university: university,
    hostCode: hostCode,
    hostTitle: hostTitle,
    sutdCode: sutdCode,
    period: period,
    remarks: remarks,
  );
}

void main() {
  late TrackEngine engine;
  late Recommender recommender;

  setUp(() {
    engine = TrackEngine(sutdTracksData);
    recommender = Recommender(engine);
  });

  // =========================================================================
  // Period Filtering
  // =========================================================================
  group('PeriodFiltering', () {
    test('fall matches fall/spring', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Fall/Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Fall/Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Fall');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 1);
      expect(recs[0].university, 'Uni A');
    });

    test('spring excludes fall only', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Fall'),
        _mm('Uni A', 'A2', '50.020', period: 'Fall'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 0);
    });

    test('mixed periods row level', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Fall'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni A', 'A3', '50.041', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 1);
      expect(recs[0].viabilityCount, 2);
    });

    test('empty period matches all — split into fall and spring cards', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Fall'),
        _mm('Uni A', 'A2', '50.020', period: 'Fall'),
        _mm('Uni A', 'A3', '50.041', period: 'Spring'),
        _mm('Uni A', 'A4', 'CSD_ELECTIVE', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: '');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 2);
      final periods = recs.map((r) => r.period).toSet();
      expect(periods, {'Fall', 'Spring'});
    });

    test('both equals fall plus spring', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Fall'),
        _mm('Uni A', 'A2', '50.020', period: 'Fall'),
        _mm('Uni A', 'A3', '50.041', period: 'Spring'),
        _mm('Uni A', 'A4', 'CSD_ELECTIVE', period: 'Spring'),
      ];
      final bothProfile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: '');
      final bothRecs = recommender.recommend(mappings, bothProfile);

      final fallProfile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Fall');
      final fallRecs = recommender.recommend(mappings, fallProfile);

      final springProfile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final springRecs = recommender.recommend(mappings, springProfile);

      final bothSet = bothRecs
          .map((r) => (r.university, r.period, r.viabilityCount))
          .toSet();
      final combinedSet = [...fallRecs, ...springRecs]
          .map((r) => (r.university, r.period, r.viabilityCount))
          .toSet();
      expect(bothSet, combinedSet);
    });

    test('fall/spring rows appear in both buckets', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Fall/Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Fall/Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: '');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 2);
      for (final r in recs) {
        expect(r.viabilityCount, 2);
      }
    });

    test('specific period gives single card', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Fall/Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Fall'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Fall');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 1);
      expect(recs[0].period, 'Fall');
      expect(recs[0].viabilityCount, 2);
    });
  });

  // =========================================================================
  // Taken Modules Exclusion
  // =========================================================================
  group('TakenModulesExclusion', () {
    test('taken modules excluded', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        takenModules: {'50.042'},
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 0);
    });

    test('taken modules cause inviability', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.041', period: 'Spring'),
      ];
      final profile = StudentProfile(
        takenModules: {'50.042'},
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 0);
    });

    test('taken modules still viable', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni A', 'A3', '50.041', period: 'Spring'),
      ];
      final profile = StudentProfile(
        takenModules: {'50.042'},
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 1);
      expect(recs[0].viabilityCount, 2);
    });
  });

  // =========================================================================
  // Viability Gate
  // =========================================================================
  group('ViabilityGate', () {
    test('rejects under 2', () {
      final mappings = [_mm('Uni A', 'A1', '50.042', period: 'Spring')];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 0);
    });

    test('accepts exactly 2', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 1);
    });

    test('accepts more than 2', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni A', 'A3', '50.041', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 1);
      expect(recs[0].viabilityCount, 3);
    });
  });

  // =========================================================================
  // Track Hits vs General Hits Categorization
  // =========================================================================
  group('Categorization', () {
    test('track core is track hit', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final trackCodes = recs[0].trackHits.map((h) => h.sutdCode).toSet();
      expect(trackCodes, contains('50.042'));
      expect(trackCodes, contains('50.020'));
    });

    test('track elective is track hit', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.041', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final trackCodes = recs[0].trackHits.map((h) => h.sutdCode).toSet();
      expect(trackCodes, contains('50.041'));
    });

    test('CSD_ELECTIVE is general hit', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', 'CSD_ELECTIVE', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final generalCodes =
          recs[0].generalHits.map((h) => h.sutdCode).toSet();
      expect(generalCodes, contains('CSD_ELECTIVE'));
    });

    test('not relevant excluded', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.041', period: 'Spring'),
        _mm('Uni A', 'A3', '40.242', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final allCodes = {
        ...recs[0].trackHits.map((h) => h.sutdCode),
        ...recs[0].generalHits.map((h) => h.sutdCode),
      };
      expect(allCodes, isNot(contains('40.242')));
      expect(recs[0].viabilityCount, 2);
    });

    test('mandatory core not counted', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.001', period: 'Spring'),
        _mm('Uni A', 'A2', '50.042', period: 'Spring'),
        _mm('Uni A', 'A3', '50.020', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final allCodes = {
        ...recs[0].trackHits.map((h) => h.sutdCode),
        ...recs[0].generalHits.map((h) => h.sutdCode),
      };
      expect(allCodes, isNot(contains('50.001')));
    });
  });

  // =========================================================================
  // Ideal Flag
  // =========================================================================
  group('IdealFlag', () {
    test('ideal when enough track hits', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        minTrackModsGoal: 2,
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs[0].isIdeal, isTrue);
    });

    test('not ideal when insufficient track hits', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', 'CSD_ELECTIVE', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        minTrackModsGoal: 2,
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs[0].isIdeal, isFalse);
    });

    test('ideal with goal 1', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', 'CSD_ELECTIVE', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        minTrackModsGoal: 1,
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs[0].isIdeal, isTrue);
    });
  });

  // =========================================================================
  // Sorting
  // =========================================================================
  group('Sorting', () {
    test('ideal ranked before non ideal', () {
      final mappings = [
        _mm('Uni NonIdeal', 'N1', '50.042', period: 'Spring'),
        _mm('Uni NonIdeal', 'N2', 'CSD_ELECTIVE', period: 'Spring'),
        _mm('Uni Ideal', 'I1', '50.042', period: 'Spring'),
        _mm('Uni Ideal', 'I2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        minTrackModsGoal: 2,
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs[0].university, 'Uni Ideal');
      expect(recs[0].isIdeal, isTrue);
    });

    test('more track hits ranked higher', () {
      final mappings = [
        _mm('Uni Less', 'L1', '50.042', period: 'Spring'),
        _mm('Uni Less', 'L2', 'CSD_ELECTIVE', period: 'Spring'),
        _mm('Uni More', 'M1', '50.042', period: 'Spring'),
        _mm('Uni More', 'M2', '50.041', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        minTrackModsGoal: 3,
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs[0].university, 'Uni More');
    });

    test('total count tiebreaker', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', 'CSD_ELECTIVE', period: 'Spring'),
        _mm('Uni B', 'B1', '50.042', period: 'Spring'),
        _mm('Uni B', 'B2', 'CSD_ELECTIVE', period: 'Spring'),
        _mm('Uni B', 'B3', '50.041', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        minTrackModsGoal: 3,
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs[0].university, 'Uni B');
    });
  });

  // =========================================================================
  // Module Names
  // =========================================================================
  group('ModuleNames', () {
    test('module names populated', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final names = {
        for (final h in recs[0].trackHits) h.sutdCode: h.sutdName
      };
      expect(names['50.042'], 'Foundations of Cybersecurity');
      expect(names['50.020'], 'Network Security');
    });

    test('CSD_ELECTIVE name', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', 'CSD_ELECTIVE', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final genNames = {
        for (final h in recs[0].generalHits) h.sutdCode: h.sutdName
      };
      expect(genNames['CSD_ELECTIVE'], 'General CSD Mapping Elective');
    });
  });

  // =========================================================================
  // Edge Cases
  // =========================================================================
  group('EdgeCases', () {
    test('empty data returns empty', () {
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend([], profile);
      expect(recs, isEmpty);
    });

    test('unrecognized code excluded', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '99.999', period: 'Spring'),
        _mm('Uni A', 'A3', '50.020', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final allCodes = {
        ...recs[0].trackHits.map((h) => h.sutdCode),
        ...recs[0].generalHits.map((h) => h.sutdCode),
      };
      expect(allCodes, isNot(contains('99.999')));
      expect(recs[0].viabilityCount, 2);
    });

    test('duplicate sutd code same uni counted once', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.042', period: 'Spring'),
        _mm('Uni A', 'A3', '50.020', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final trackCodes = recs[0].trackHits.map((h) => h.sutdCode).toList();
      expect(trackCodes.where((c) => c == '50.042').length, 1);
      expect(recs[0].viabilityCount, 2);
    });

    test('AI track OR core 50.007', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.007', period: 'Spring'),
        _mm('Uni A', 'A2', '50.021', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Artificial Intelligence',
        minTrackModsGoal: 1,
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      final coreCodes = recs[0]
          .trackHits
          .where((h) => h.category == 'track_core')
          .map((h) => h.sutdCode)
          .toSet();
      expect(coreCodes, contains('50.007'));
    });

    test('AI track OR core 40.319', () {
      final mappings = [
        _mm('Uni A', 'A1', '40.319', period: 'Spring'),
        _mm('Uni A', 'A2', '50.021', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Artificial Intelligence',
        minTrackModsGoal: 1,
        preferredPeriod: 'Spring',
      );
      final recs = recommender.recommend(mappings, profile);
      final coreCodes = recs[0]
          .trackHits
          .where((h) => h.category == 'track_core')
          .map((h) => h.sutdCode)
          .toSet();
      expect(coreCodes, contains('40.319'));
    });

    test('multiple universities', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni B', 'B1', '50.042', period: 'Spring'),
        _mm('Uni B', 'B2', '50.041', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: 'Security', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final unis = recs.map((r) => r.university).toSet();
      expect(unis, {'Uni A', 'Uni B'});
    });
  });

  // =========================================================================
  // No Track Mode
  // =========================================================================
  group('NoTrackMode', () {
    test('no track returns results', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: '', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 1);
      expect(recs[0].university, 'Uni A');
    });

    test('no track all hits are general', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: '', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      expect(recs[0].trackHits.length, 0);
      expect(recs[0].generalHits.length, 2);
    });

    test('no track excludes mandatory cores', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.001', period: 'Spring'),
        _mm('Uni A', 'A2', '50.042', period: 'Spring'),
        _mm('Uni A', 'A3', '50.020', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: '', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      final codes = recs[0].generalHits.map((h) => h.sutdCode).toSet();
      expect(codes, isNot(contains('50.001')));
      expect(codes, {'50.042', '50.020'});
    });

    test('no track ideal uses total count', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni A', 'A3', '50.021', period: 'Spring'),
      ];
      final profile = StudentProfile(targetTrack: '', minTrackModsGoal: 3);
      final recs = recommender.recommend(mappings, profile);
      expect(recs[0].isIdeal, isTrue);
    });

    test('no track not ideal below goal', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(targetTrack: '', minTrackModsGoal: 5);
      final recs = recommender.recommend(mappings, profile);
      expect(recs[0].isIdeal, isFalse);
    });

    test('no track viability gate still applies', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: '', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 0);
    });

    test('no track category is CSD_ELECTIVE', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', 'CSD_ELECTIVE', period: 'Spring'),
      ];
      final profile =
          StudentProfile(targetTrack: '', preferredPeriod: 'Spring');
      final recs = recommender.recommend(mappings, profile);
      for (final h in recs[0].generalHits) {
        expect(h.category, 'CSD_ELECTIVE');
      }
    });
  });

  // =========================================================================
  // Must-Map Modules Filtering
  // =========================================================================
  group('MustMapModules', () {
    test('must map single module keeps matching uni', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
        mustMapModules: {'50.042'},
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 1);
      expect(recs[0].university, 'Uni A');
    });

    test('must map single module excludes non matching uni', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni B', 'B1', '50.041', period: 'Spring'),
        _mm('Uni B', 'B2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
        mustMapModules: {'50.042'},
      );
      final recs = recommender.recommend(mappings, profile);
      final unis = recs.map((r) => r.university).toSet();
      expect(unis, contains('Uni A'));
      expect(unis, isNot(contains('Uni B')));
    });

    test('must map multiple modules all required', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni A', 'A3', '50.041', period: 'Spring'),
        _mm('Uni B', 'B1', '50.042', period: 'Spring'),
        _mm('Uni B', 'B2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
        mustMapModules: {'50.042', '50.041'},
      );
      final recs = recommender.recommend(mappings, profile);
      final unis = recs.map((r) => r.university).toSet();
      expect(unis, {'Uni A'});
    });

    test('must map empty set no filtering', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni B', 'B1', '50.041', period: 'Spring'),
        _mm('Uni B', 'B2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
        mustMapModules: {},
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 2);
    });

    test('must map with no track mode', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni B', 'B1', '50.041', period: 'Spring'),
        _mm('Uni B', 'B2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: '',
        preferredPeriod: 'Spring',
        mustMapModules: {'50.042'},
      );
      final recs = recommender.recommend(mappings, profile);
      final unis = recs.map((r) => r.university).toSet();
      expect(unis, {'Uni A'});
    });

    test('must map interacts with taken', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
        _mm('Uni A', 'A3', '50.041', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
        takenModules: {'50.042'},
        mustMapModules: {'50.042'},
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 0);
    });

    test('must map with period splitting', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Fall'),
        _mm('Uni A', 'A2', '50.020', period: 'Fall'),
        _mm('Uni A', 'A3', '50.041', period: 'Spring'),
        _mm('Uni A', 'A4', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        preferredPeriod: '',
        mustMapModules: {'50.042'},
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 1);
      expect(recs[0].period, 'Fall');
    });

    test('must map impossible module excludes all', () {
      final mappings = [
        _mm('Uni A', 'A1', '50.042', period: 'Spring'),
        _mm('Uni A', 'A2', '50.020', period: 'Spring'),
      ];
      final profile = StudentProfile(
        targetTrack: 'Security',
        preferredPeriod: 'Spring',
        mustMapModules: {'50.999'},
      );
      final recs = recommender.recommend(mappings, profile);
      expect(recs.length, 0);
    });
  });

  // =========================================================================
  // Period Matches (unit tests for the free function)
  // =========================================================================
  group('periodMatches', () {
    test('fall matches fall', () {
      expect(periodMatches('Fall', 'Fall'), isTrue);
    });

    test('spring matches spring', () {
      expect(periodMatches('Spring', 'Spring'), isTrue);
    });

    test('fall matches fall/spring', () {
      expect(periodMatches('Fall/Spring', 'Fall'), isTrue);
    });

    test('spring matches fall/spring', () {
      expect(periodMatches('Fall/Spring', 'Spring'), isTrue);
    });

    test('fall does not match spring', () {
      expect(periodMatches('Spring', 'Fall'), isFalse);
    });

    test('spring does not match fall', () {
      expect(periodMatches('Fall', 'Spring'), isFalse);
    });

    test('empty preference matches all', () {
      expect(periodMatches('Fall', ''), isTrue);
      expect(periodMatches('Spring', ''), isTrue);
      expect(periodMatches('Fall/Spring', ''), isTrue);
    });

    test('null period matches nothing', () {
      expect(periodMatches(null, 'Fall'), isFalse);
      expect(periodMatches(null, 'Spring'), isFalse);
    });
  });
}
