// =============================================================================
// test/track_engine_test.dart — Port of tests/test_track_engine.py
// =============================================================================
import 'package:flutter_test/flutter_test.dart';
import 'package:gexp_exchange_mapper_flutter/data/sutd_tracks.dart';
import 'package:gexp_exchange_mapper_flutter/track_engine.dart';

void main() {
  late TrackEngine engine;

  setUp(() {
    engine = TrackEngine(sutdTracksData);
  });

  // ---------------------------------------------------------------------------
  // JSON Structure Validation
  // ---------------------------------------------------------------------------

  group('TrackStructure', () {
    test('all 7 tracks exist', () {
      final expected = {
        'Artificial Intelligence',
        'Data Analytics',
        'Financial Technology',
        'IoT and Intelligent Systems',
        'Security',
        'Software Engineering',
        'Visual Analytics and Computing',
      };
      expect(engine.trackNames().toSet(), expected);
    });

    test('all tracks have 3 core slots', () {
      for (final name in engine.trackNames()) {
        final slots = engine.getCoreSlots(name);
        expect(slots.length, 3, reason: '$name has ${slots.length} slots');
      }
    });

    test('mandatory cores are 5', () {
      expect(engine.mandatoryCores.length, 5);
      expect(engine.mandatoryCores,
          {'50.001', '50.002', '50.003', '50.004', '50.005'});
    });

    test('invalid track raises error', () {
      expect(
          () => engine.classify('50.042', 'Nonexistent Track'),
          throwsA(isA<ArgumentError>().having(
              (e) => e.message, 'message', contains('Unknown track'))));
    });
  });

  // ---------------------------------------------------------------------------
  // Module Classification
  // ---------------------------------------------------------------------------

  group('ClassifyModule', () {
    // -- Track Cores --
    test('security core 50.042', () {
      expect(engine.classify('50.042', 'Security'), 'track_core');
    });

    test('security core 50.020', () {
      expect(engine.classify('50.020', 'Security'), 'track_core');
    });

    test('security core 50.044', () {
      expect(engine.classify('50.044', 'Security'), 'track_core');
    });

    test('AI core OR choice 50.007', () {
      expect(
          engine.classify('50.007', 'Artificial Intelligence'), 'track_core');
    });

    test('AI core OR choice 40.319', () {
      expect(
          engine.classify('40.319', 'Artificial Intelligence'), 'track_core');
    });

    test('AI core 50.039', () {
      expect(
          engine.classify('50.039', 'Artificial Intelligence'), 'track_core');
    });

    test('AI core 50.021', () {
      expect(
          engine.classify('50.021', 'Artificial Intelligence'), 'track_core');
    });

    test('IoT core OR choice 50.046', () {
      expect(engine.classify('50.046', 'IoT and Intelligent Systems'),
          'track_core');
    });

    test('IoT core OR choice 50.012', () {
      expect(engine.classify('50.012', 'IoT and Intelligent Systems'),
          'track_core');
    });

    test('VAC core OR choice 50.035', () {
      expect(engine.classify('50.035', 'Visual Analytics and Computing'),
          'track_core');
    });

    test('VAC core OR choice 50.039', () {
      expect(engine.classify('50.039', 'Visual Analytics and Computing'),
          'track_core');
    });

    test('FinTech core 40.324', () {
      expect(
          engine.classify('40.324', 'Financial Technology'), 'track_core');
    });

    test('SE core 50.051', () {
      expect(
          engine.classify('50.051', 'Software Engineering'), 'track_core');
    });

    test('SE core 50.053', () {
      expect(
          engine.classify('50.053', 'Software Engineering'), 'track_core');
    });

    // -- Track Electives --
    test('track elective cross-pillar 01.116 for Security', () {
      expect(engine.classify('01.116', 'Security'), 'track_elective');
    });

    test('track elective cross-pillar 01.117 for AI', () {
      expect(engine.classify('01.117', 'Artificial Intelligence'),
          'track_elective');
    });

    test('ISTD elective 50.033 is track_elective for Security', () {
      expect(engine.classify('50.033', 'Security'), 'track_elective');
    });

    test('ISTD elective 50.041 is track_elective for Security', () {
      expect(engine.classify('50.041', 'Security'), 'track_elective');
    });

    test('40.316 is track_elective for AI', () {
      expect(engine.classify('40.316', 'Artificial Intelligence'),
          'track_elective');
    });

    test('30.119 is track_elective for AI', () {
      expect(engine.classify('30.119', 'Artificial Intelligence'),
          'track_elective');
    });

    test('40.242 is track_elective for FinTech', () {
      expect(engine.classify('40.242', 'Financial Technology'),
          'track_elective');
    });

    // -- Core NOT counted as elective --
    test('core not counted as elective - Security 50.042', () {
      expect(engine.classify('50.042', 'Security'), 'track_core');
    });

    test('core not counted as elective - AI 50.039', () {
      expect(
          engine.classify('50.039', 'Artificial Intelligence'), 'track_core');
    });

    // -- CSD_ELECTIVE --
    test('CSD_ELECTIVE always general_csd', () {
      expect(engine.classify('CSD_ELECTIVE', 'Security'), 'general_csd');
      expect(engine.classify('CSD_ELECTIVE', 'Artificial Intelligence'),
          'general_csd');
      expect(
          engine.classify('CSD_ELECTIVE', 'Data Analytics'), 'general_csd');
    });

    // -- Not relevant --
    test('40.242 not relevant for Security', () {
      expect(engine.classify('40.242', 'Security'), 'not_relevant');
    });

    test('mandatory core 50.001 not relevant', () {
      expect(engine.classify('50.001', 'Security'), 'not_relevant');
      expect(engine.classify('50.001', 'Artificial Intelligence'),
          'not_relevant');
    });

    test('30.002 not relevant for Security', () {
      expect(engine.classify('30.002', 'Security'), 'not_relevant');
    });

    test('30.002 is track_elective for IoT', () {
      expect(engine.classify('30.002', 'IoT and Intelligent Systems'),
          'track_elective');
    });
  });

  // ---------------------------------------------------------------------------
  // Remaining Requirements
  // ---------------------------------------------------------------------------

  group('RemainingNeeds', () {
    test('fresh student needs 2 cores 4 electives', () {
      final (cores, electives) = engine.remainingNeeds('Security', {});
      expect(cores, 2);
      expect(electives, 4);
    });

    test('one core taken', () {
      final (cores, electives) =
          engine.remainingNeeds('Security', {'50.042'});
      expect(cores, 1);
      expect(electives, 4);
    });

    test('two cores taken', () {
      final (cores, electives) =
          engine.remainingNeeds('Security', {'50.042', '50.020'});
      expect(cores, 0);
      expect(electives, 4);
    });

    test('all three cores taken', () {
      final (cores, _) =
          engine.remainingNeeds('Security', {'50.042', '50.020', '50.044'});
      expect(cores, 0);
    });

    test('OR core satisfied by either (50.007)', () {
      final (cores, _) =
          engine.remainingNeeds('Artificial Intelligence', {'50.007'});
      expect(cores, 1);
    });

    test('OR core satisfied by alt (40.319)', () {
      final (cores, _) =
          engine.remainingNeeds('Artificial Intelligence', {'40.319'});
      expect(cores, 1);
    });

    test('taking both OR options counts once', () {
      final (cores, _) = engine
          .remainingNeeds('Artificial Intelligence', {'50.007', '40.319'});
      expect(cores, 1);
    });

    test('electives reduce', () {
      final (_, electives) =
          engine.remainingNeeds('Security', {'50.041'});
      expect(electives, 3);
    });

    test('CSD_ELECTIVE does not reduce track electives', () {
      final (_, electives) =
          engine.remainingNeeds('Security', {'CSD_ELECTIVE'});
      expect(electives, 4);
    });

    test('fully completed track', () {
      final taken = {
        '50.042', '50.020', // 2 cores
        '50.041', '50.037', '50.033', '50.043', // 4 electives
      };
      final (cores, electives) = engine.remainingNeeds('Security', taken);
      expect(cores, 0);
      expect(electives, 0);
    });

    test('mandatory core not counted as track', () {
      final (cores, electives) =
          engine.remainingNeeds('Security', {'50.001'});
      expect(cores, 2);
      expect(electives, 4);
    });
  });
}
