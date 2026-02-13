// =============================================================================
// test/models_test.dart — Port of tests/test_models.py
// =============================================================================
import 'package:flutter_test/flutter_test.dart';
import 'package:gexp_exchange_mapper_flutter/models.dart';

void main() {
  // ---- StudentProfile construction ----

  group('StudentProfile', () {
    test('default construction', () {
      final p = StudentProfile();
      expect(p.takenModules, isEmpty);
      expect(p.targetTrack, '');
      expect(p.minTrackModsGoal, 1);
      expect(p.preferredPeriod, '');
      expect(p.mustMapModules, isEmpty);
    });

    test('construction with values', () {
      final p = StudentProfile(
        takenModules: {'50.001', '50.002'},
        targetTrack: 'Security',
        minTrackModsGoal: 2,
        preferredPeriod: 'Spring',
      );
      expect(p.takenModules, {'50.001', '50.002'});
      expect(p.targetTrack, 'Security');
      expect(p.minTrackModsGoal, 2);
      expect(p.preferredPeriod, 'Spring');
    });

    test('taken_modules is a set', () {
      final p = StudentProfile(takenModules: {'50.001'});
      expect(p.takenModules.contains('50.001'), isTrue);
      expect(p.takenModules.length, 1);
    });

    test('must_map_modules construction', () {
      final p = StudentProfile(mustMapModules: {'50.042', '50.020'});
      expect(p.mustMapModules, {'50.042', '50.020'});
    });
  });

  // ---- ModuleMapping construction ----

  group('ModuleMapping', () {
    test('construction required fields', () {
      final m = ModuleMapping(
        university: 'Aalto University',
        hostCode: 'CS-E4300',
        hostTitle: 'Network Security',
        sutdCode: '50.020',
      );
      expect(m.university, 'Aalto University');
      expect(m.hostCode, 'CS-E4300');
      expect(m.sutdCode, '50.020');
    });

    test('default optional fields', () {
      final m = ModuleMapping(
        university: 'Test Uni',
        hostCode: 'X1',
        hostTitle: 'Test Course',
        sutdCode: '50.001',
      );
      expect(m.sutdTitle, '');
      expect(m.period, '');
      expect(m.remarks, '');
    });

    test('full construction', () {
      final m = ModuleMapping(
        university: 'KTH Royal Institute of Technology',
        hostCode: 'DD2482',
        hostTitle: 'Automated Testing',
        sutdCode: '50.053',
        sutdTitle: 'Software Testing and Verification',
        period: 'Fall',
        remarks: 'Must have Java background',
      );
      expect(m.period, 'Fall');
      expect(m.remarks, 'Must have Java background');
    });
  });

  // ---- ModuleHit construction ----

  group('ModuleHit', () {
    test('construction', () {
      final hit = ModuleHit(
        sutdCode: '50.042',
        sutdName: 'Foundations of Cybersecurity',
        hostCode: 'CS-E4320',
        hostTitle: 'Cryptography and Data Security',
        category: 'track_core',
      );
      expect(hit.sutdCode, '50.042');
      expect(hit.category, 'track_core');
    });
  });

  // ---- UniRecommendation construction ----

  group('UniRecommendation', () {
    test('default construction', () {
      final rec = UniRecommendation(university: 'Test Uni');
      expect(rec.university, 'Test Uni');
      expect(rec.trackHits, isEmpty);
      expect(rec.generalHits, isEmpty);
      expect(rec.isIdeal, isFalse);
      expect(rec.viabilityCount, 0);
      expect(rec.period, '');
    });

    test('construction with hits', () {
      final hit1 = ModuleHit(
        sutdCode: '50.042',
        sutdName: 'Foundations of Cybersecurity',
        hostCode: 'H1',
        hostTitle: 'Host1',
        category: 'track_core',
      );
      final hit2 = ModuleHit(
        sutdCode: 'CSD_ELECTIVE',
        sutdName: 'General CSD Mapping Elective',
        hostCode: 'H2',
        hostTitle: 'Host2',
        category: 'CSD_ELECTIVE',
      );
      final rec = UniRecommendation(
        university: 'Aalto University',
        trackHits: [hit1],
        generalHits: [hit2],
        isIdeal: true,
        viabilityCount: 2,
        period: 'Fall',
      );
      expect(rec.trackHits.length, 1);
      expect(rec.generalHits.length, 1);
      expect(rec.isIdeal, isTrue);
      expect(rec.viabilityCount, 2);
    });

    test('separate instances have independent lists', () {
      final r1 = UniRecommendation(university: 'A');
      final r2 = UniRecommendation(university: 'B');
      r1.trackHits.add(ModuleHit(
        sutdCode: '50.042',
        sutdName: 'Cybersec',
        hostCode: 'H1',
        hostTitle: 'Host1',
        category: 'track_core',
      ));
      expect(r2.trackHits, isEmpty);
    });
  });
}
