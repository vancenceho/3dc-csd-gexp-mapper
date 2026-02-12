# =============================================================================
# tests/test_track_engine.py — Phase 3: Track requirement logic tests
# =============================================================================
"""
Tests for src/track_engine.py.
These cover module classification (core vs elective vs general),
OR-choice core handling, remaining requirement computation, and JSON validation.
"""
import pytest
from pathlib import Path
from src.track_engine import TrackEngine


@pytest.fixture
def engine():
    """Create a TrackEngine loaded from the real sutd_tracks.json."""
    kb_path = Path(__file__).resolve().parent.parent / "sutd_tracks.json"
    return TrackEngine(str(kb_path))


# ---------------------------------------------------------------------------
# JSON Structure Validation
# ---------------------------------------------------------------------------

class TestTrackStructure:
    """Validate the structure of sutd_tracks.json via TrackEngine."""

    def test_all_7_tracks_exist(self, engine):
        """There should be exactly 7 specialisation tracks."""
        expected = {
            "Artificial Intelligence",
            "Data Analytics",
            "Financial Technology",
            "IoT and Intelligent Systems",
            "Security",
            "Software Engineering",
            "Visual Analytics and Computing",
        }
        assert set(engine.track_names()) == expected

    def test_all_tracks_have_3_core_slots(self, engine):
        """Every track should have exactly 3 core slots (each is an OR-group list)."""
        for track_name in engine.track_names():
            slots = engine.get_core_slots(track_name)
            assert len(slots) == 3, f"{track_name} has {len(slots)} core slots, expected 3"

    def test_mandatory_cores_are_5(self, engine):
        """There should be exactly 5 mandatory CSD cores."""
        assert len(engine.mandatory_cores) == 5
        assert engine.mandatory_cores == {"50.001", "50.002", "50.003", "50.004", "50.005"}

    def test_invalid_track_raises_error(self, engine):
        """Querying a non-existent track should raise ValueError."""
        with pytest.raises(ValueError, match="Unknown track"):
            engine.classify("50.042", "Nonexistent Track")


# ---------------------------------------------------------------------------
# Module Classification
# ---------------------------------------------------------------------------

class TestClassifyModule:
    """Tests for engine.classify(code, track_name) → category string."""

    # -- Track Cores --

    def test_classify_security_core_50042(self, engine):
        """50.042 (Foundations of Cybersecurity) is a core for Security track."""
        assert engine.classify("50.042", "Security") == "track_core"

    def test_classify_security_core_50020(self, engine):
        """50.020 (Network Security) is a core for Security track."""
        assert engine.classify("50.020", "Security") == "track_core"

    def test_classify_security_core_50044(self, engine):
        """50.044 (System Security) is a core for Security track."""
        assert engine.classify("50.044", "Security") == "track_core"

    def test_classify_ai_core_or_choice_50007(self, engine):
        """50.007 (Machine Learning) is a core for AI track (OR with 40.319)."""
        assert engine.classify("50.007", "Artificial Intelligence") == "track_core"

    def test_classify_ai_core_or_choice_40319(self, engine):
        """40.319 (Statistical ML) is also a core for AI track (OR with 50.007)."""
        assert engine.classify("40.319", "Artificial Intelligence") == "track_core"

    def test_classify_ai_core_50039(self, engine):
        """50.039 (Deep Learning) is a core for AI track."""
        assert engine.classify("50.039", "Artificial Intelligence") == "track_core"

    def test_classify_ai_core_50021(self, engine):
        """50.021 (AI) is a core for AI track."""
        assert engine.classify("50.021", "Artificial Intelligence") == "track_core"

    def test_classify_iot_core_or_choice_50046(self, engine):
        """50.046 (Cloud Computing) is a core for IoT track (OR with 50.012)."""
        assert engine.classify("50.046", "IoT and Intelligent Systems") == "track_core"

    def test_classify_iot_core_or_choice_50012(self, engine):
        """50.012 (Networks) is also a core for IoT track (OR with 50.046)."""
        assert engine.classify("50.012", "IoT and Intelligent Systems") == "track_core"

    def test_classify_vac_core_or_choice_50035(self, engine):
        """50.035 (Computer Vision) is a core for VAC track (OR with 50.039)."""
        assert engine.classify("50.035", "Visual Analytics and Computing") == "track_core"

    def test_classify_vac_core_or_choice_50039(self, engine):
        """50.039 (Deep Learning) is also a core for VAC track (OR with 50.035)."""
        assert engine.classify("50.039", "Visual Analytics and Computing") == "track_core"

    def test_classify_fintech_core_40324(self, engine):
        """40.324 (Fundamentals of Investing) is a core for FinTech track."""
        assert engine.classify("40.324", "Financial Technology") == "track_core"

    def test_classify_se_core_50051(self, engine):
        """50.051 (PL Concepts) is a core for Software Engineering track."""
        assert engine.classify("50.051", "Software Engineering") == "track_core"

    def test_classify_se_core_50053(self, engine):
        """50.053 (Software Testing) is a core for Software Engineering track."""
        assert engine.classify("50.053", "Software Engineering") == "track_core"

    # -- Track Electives --

    def test_classify_track_elective_cross_pillar(self, engine):
        """01.116 (AI for Healthcare) is a listed track elective for Security."""
        assert engine.classify("01.116", "Security") == "track_elective"

    def test_classify_track_elective_cross_pillar_01117(self, engine):
        """01.117 (Brain-Inspired Computing) is a track elective for AI track."""
        assert engine.classify("01.117", "Artificial Intelligence") == "track_elective"

    def test_classify_track_elective_istd_50033_in_security(self, engine):
        """50.033 (Game Design) is an ISTD elective → track_elective for Security.
        Any 50.xxx that is NOT a core for the track counts as a track elective."""
        assert engine.classify("50.033", "Security") == "track_elective"

    def test_classify_track_elective_istd_50041_in_security(self, engine):
        """50.041 (Distributed Systems) is an ISTD elective → track_elective for Security."""
        assert engine.classify("50.041", "Security") == "track_elective"

    def test_classify_track_elective_40316_in_ai(self, engine):
        """40.316 (Game Theory) is a listed cross-pillar elective for AI track."""
        assert engine.classify("40.316", "Artificial Intelligence") == "track_elective"

    def test_classify_track_elective_30119_in_ai(self, engine):
        """30.119 (Intelligent Robotics) is a listed cross-pillar elective for AI track."""
        assert engine.classify("30.119", "Artificial Intelligence") == "track_elective"

    def test_classify_track_elective_40242_in_fintech(self, engine):
        """40.242 (Derivative Pricing) is a listed cross-pillar elective for FinTech."""
        assert engine.classify("40.242", "Financial Technology") == "track_elective"

    # -- Core NOT counted as elective --

    def test_core_not_counted_as_elective_security(self, engine):
        """50.042 is a CORE for Security — it should classify as core, not elective."""
        # This is important: the SUTD website says "Core courses are not
        # recognised as track electives."
        assert engine.classify("50.042", "Security") == "track_core"

    def test_core_not_counted_as_elective_ai(self, engine):
        """50.039 is a CORE for AI — should be core, not elective."""
        assert engine.classify("50.039", "Artificial Intelligence") == "track_core"

    # -- CSD_ELECTIVE --

    def test_classify_csd_elective_always_general(self, engine):
        """CSD_ELECTIVE is always 'general_csd' regardless of track."""
        assert engine.classify("CSD_ELECTIVE", "Security") == "general_csd"
        assert engine.classify("CSD_ELECTIVE", "Artificial Intelligence") == "general_csd"
        assert engine.classify("CSD_ELECTIVE", "Data Analytics") == "general_csd"

    # -- Not relevant --

    def test_classify_not_relevant_cross_pillar_not_listed(self, engine):
        """40.242 (Derivative Pricing) is NOT a listed elective for Security → not_relevant."""
        assert engine.classify("40.242", "Security") == "not_relevant"

    def test_classify_mandatory_core_not_relevant(self, engine):
        """50.001 is a mandatory CSD core — not track-specific, so not_relevant for track."""
        assert engine.classify("50.001", "Security") == "not_relevant"
        assert engine.classify("50.001", "Artificial Intelligence") == "not_relevant"

    def test_classify_30002_in_security_not_relevant(self, engine):
        """30.002 (Circuits) is listed for IoT but NOT for Security → not_relevant."""
        assert engine.classify("30.002", "Security") == "not_relevant"

    def test_classify_30002_in_iot_is_elective(self, engine):
        """30.002 (Circuits) IS a listed track elective for IoT → track_elective."""
        assert engine.classify("30.002", "IoT and Intelligent Systems") == "track_elective"


# ---------------------------------------------------------------------------
# Remaining Requirements
# ---------------------------------------------------------------------------

class TestRemainingNeeds:
    """Tests for engine.remaining_needs(track_name, taken_modules) → (cores_needed, electives_needed)."""

    def test_fresh_student_needs_2_cores_4_electives(self, engine):
        """A student who has taken nothing needs 2 cores and 4 electives."""
        cores_needed, electives_needed = engine.remaining_needs("Security", set())
        assert cores_needed == 2
        assert electives_needed == 4

    def test_one_core_taken(self, engine):
        """Taking 1 core reduces cores_needed to 1."""
        cores_needed, electives_needed = engine.remaining_needs("Security", {"50.042"})
        assert cores_needed == 1
        assert electives_needed == 4

    def test_two_cores_taken(self, engine):
        """Taking 2 cores satisfies core requirement (0 remaining)."""
        cores_needed, electives_needed = engine.remaining_needs("Security", {"50.042", "50.020"})
        assert cores_needed == 0
        assert electives_needed == 4

    def test_all_three_cores_taken(self, engine):
        """Taking all 3 cores still means 0 cores needed (max is 2)."""
        cores_needed, _ = engine.remaining_needs("Security", {"50.042", "50.020", "50.044"})
        assert cores_needed == 0

    def test_or_core_satisfied_by_either(self, engine):
        """In AI track, taking 50.007 satisfies the [50.007, 40.319] core slot."""
        cores_needed, _ = engine.remaining_needs("Artificial Intelligence", {"50.007"})
        assert cores_needed == 1  # 1 core slot filled → 1 more needed

    def test_or_core_satisfied_by_alt(self, engine):
        """In AI track, taking 40.319 also satisfies the [50.007, 40.319] core slot."""
        cores_needed, _ = engine.remaining_needs("Artificial Intelligence", {"40.319"})
        assert cores_needed == 1

    def test_taking_both_or_options_counts_once(self, engine):
        """Taking both 50.007 AND 40.319 only fills ONE core slot, not two."""
        cores_needed, _ = engine.remaining_needs("Artificial Intelligence", {"50.007", "40.319"})
        assert cores_needed == 1  # only 1 slot filled, still need 1 more

    def test_electives_reduce(self, engine):
        """Taking track electives reduces electives_needed."""
        # 50.041 is a track elective for Security (ISTD elective, not a core)
        _, electives_needed = engine.remaining_needs("Security", {"50.041"})
        assert electives_needed == 3

    def test_csd_elective_does_not_reduce_track_electives(self, engine):
        """CSD_ELECTIVE is general, not a track elective — should NOT reduce count."""
        _, electives_needed = engine.remaining_needs("Security", {"CSD_ELECTIVE"})
        assert electives_needed == 4

    def test_fully_completed_track(self, engine):
        """A student who completed all track requirements should have 0, 0."""
        # Security: 2 cores + 4 electives
        taken = {"50.042", "50.020", "50.041", "50.037", "50.033", "50.043"}
        cores_needed, electives_needed = engine.remaining_needs("Security", taken)
        assert cores_needed == 0
        assert electives_needed == 0

    def test_mandatory_core_not_counted_as_track(self, engine):
        """50.001 (mandatory core) should NOT count toward Security track progress."""
        cores_needed, electives_needed = engine.remaining_needs("Security", {"50.001"})
        assert cores_needed == 2  # unchanged
        assert electives_needed == 4  # unchanged
