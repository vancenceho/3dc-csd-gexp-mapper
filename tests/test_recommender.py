# =============================================================================
# tests/test_recommender.py — Phase 4: Recommendation engine tests
# =============================================================================
"""
Tests for src/recommender.py.
These test the full recommendation pipeline: period filtering, taken-module
exclusion, viability gate, track classification, ideal flagging, and sorting.
Uses synthetic ModuleMapping data so tests run without the Excel file.
"""
import pytest
from pathlib import Path
from src.models import StudentProfile, ModuleMapping, ModuleHit, UniRecommendation
from src.track_engine import TrackEngine
from src.recommender import Recommender


@pytest.fixture
def engine():
    """Create a TrackEngine from the real sutd_tracks.json."""
    kb_path = Path(__file__).resolve().parent.parent / "sutd_tracks.json"
    return TrackEngine(str(kb_path))


@pytest.fixture
def recommender(engine):
    """Create a Recommender with the real TrackEngine."""
    return Recommender(engine)


def _mm(university, host_code, sutd_code, period="Spring", host_title="", remarks=""):
    """Helper to create a ModuleMapping quickly."""
    return ModuleMapping(
        university=university,
        host_code=host_code,
        host_title=host_title,
        sutd_code=sutd_code,
        period=period,
        remarks=remarks,
    )


# ---------------------------------------------------------------------------
# Period Filtering
# ---------------------------------------------------------------------------

class TestPeriodFiltering:
    """Tests that period filtering works at the row level."""

    def test_fall_matches_fall_spring(self, recommender):
        """A Fall/Spring mapping should be included for a Fall preference."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Fall/Spring"),
            _mm("Uni A", "A2", "50.020", "Fall/Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Fall")
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 1
        assert recs[0].university == "Uni A"

    def test_spring_excludes_fall_only(self, recommender):
        """A Fall-only mapping should be excluded for a Spring preference."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Fall"),
            _mm("Uni A", "A2", "50.020", "Fall"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        # Uni A has 0 matches for Spring → excluded by viability gate
        assert len(recs) == 0

    def test_mixed_periods_row_level(self, recommender):
        """Only matching-period rows should be counted, not the whole university."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Fall"),      # excluded for Spring
            _mm("Uni A", "A2", "50.020", "Spring"),     # included
            _mm("Uni A", "A3", "50.041", "Spring"),     # included
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 1
        # Should only count A2 and A3, not A1
        assert recs[0].viability_count == 2

    def test_empty_period_matches_all(self, recommender):
        """Empty preferred_period should split into Fall and Spring cards."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Fall"),
            _mm("Uni A", "A2", "50.020", "Fall"),
            _mm("Uni A", "A3", "50.041", "Spring"),
            _mm("Uni A", "A4", "CSD_ELECTIVE", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="")
        recs = recommender.recommend(mappings, profile)
        # Should get 2 separate cards: one for Fall, one for Spring
        assert len(recs) == 2
        periods = {r.period for r in recs}
        assert periods == {"Fall", "Spring"}

    def test_both_equals_fall_plus_spring(self, recommender):
        """'Both' should produce the union of what Fall-only and Spring-only produce."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Fall"),
            _mm("Uni A", "A2", "50.020", "Fall"),
            _mm("Uni A", "A3", "50.041", "Spring"),
            _mm("Uni A", "A4", "CSD_ELECTIVE", "Spring"),
        ]
        # Run with "Both"
        both_profile = StudentProfile(target_track="Security", preferred_period="")
        both_recs = recommender.recommend(mappings, both_profile)
        # Run with "Fall" only
        fall_profile = StudentProfile(target_track="Security", preferred_period="Fall")
        fall_recs = recommender.recommend(mappings, fall_profile)
        # Run with "Spring" only
        spring_profile = StudentProfile(target_track="Security", preferred_period="Spring")
        spring_recs = recommender.recommend(mappings, spring_profile)

        # "Both" should equal Fall results + Spring results
        both_set = {(r.university, r.period, r.viability_count) for r in both_recs}
        combined = {(r.university, r.period, r.viability_count) for r in fall_recs + spring_recs}
        assert both_set == combined

    def test_fall_spring_rows_appear_in_both_buckets(self, recommender):
        """A 'Fall/Spring' row should contribute to both Fall and Spring cards."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Fall/Spring"),
            _mm("Uni A", "A2", "50.020", "Fall/Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="")
        recs = recommender.recommend(mappings, profile)
        # Both periods should have cards since Fall/Spring rows go to both
        assert len(recs) == 2
        for r in recs:
            assert r.viability_count == 2

    def test_specific_period_gives_single_card(self, recommender):
        """Selecting a specific period always gives one card per uni, not two."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Fall/Spring"),
            _mm("Uni A", "A2", "50.020", "Fall"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Fall")
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 1
        assert recs[0].period == "Fall"
        assert recs[0].viability_count == 2


# ---------------------------------------------------------------------------
# Taken Modules Exclusion
# ---------------------------------------------------------------------------

class TestTakenModulesExclusion:
    """Tests that already-taken modules are excluded from recommendations."""

    def test_taken_modules_excluded(self, recommender):
        """A module the student already took should not be counted."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            taken_modules={"50.042"},
            target_track="Security",
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        # Only 1 module left → below viability threshold of 2
        assert len(recs) == 0

    def test_taken_modules_cause_inviability(self, recommender):
        """If taking away modules drops below 2, university is excluded."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.041", "Spring"),
        ]
        profile = StudentProfile(
            taken_modules={"50.042"},
            target_track="Security",
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 0

    def test_taken_modules_still_viable(self, recommender):
        """Uni remains viable even after excluding taken modules if >= 2 remain."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
            _mm("Uni A", "A3", "50.041", "Spring"),
        ]
        profile = StudentProfile(
            taken_modules={"50.042"},
            target_track="Security",
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 1
        # 50.042 excluded, 50.020 (core) + 50.041 (elective) remain
        assert recs[0].viability_count == 2


# ---------------------------------------------------------------------------
# Viability Gate
# ---------------------------------------------------------------------------

class TestViabilityGate:
    """Tests for the minimum 2-module viability requirement."""

    def test_rejects_under_2(self, recommender):
        """University with only 1 mappable module is rejected."""
        mappings = [_mm("Uni A", "A1", "50.042", "Spring")]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 0

    def test_accepts_exactly_2(self, recommender):
        """University with exactly 2 mappable modules is accepted."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 1

    def test_accepts_more_than_2(self, recommender):
        """University with 3+ modules is accepted."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
            _mm("Uni A", "A3", "50.041", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 1
        assert recs[0].viability_count == 3


# ---------------------------------------------------------------------------
# Track Hits vs General Hits Categorization
# ---------------------------------------------------------------------------

class TestCategorization:
    """Tests for proper classification of hits into track vs general."""

    def test_track_core_is_track_hit(self, recommender):
        """A track core module should appear in track_hits."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),  # Security core
            _mm("Uni A", "A2", "50.020", "Spring"),  # Security core
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        track_codes = {h.sutd_code for h in recs[0].track_hits}
        assert "50.042" in track_codes
        assert "50.020" in track_codes

    def test_track_elective_is_track_hit(self, recommender):
        """A track elective should appear in track_hits."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),  # Security core
            _mm("Uni A", "A2", "50.041", "Spring"),  # Security track elective (ISTD elective)
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        track_codes = {h.sutd_code for h in recs[0].track_hits}
        assert "50.041" in track_codes

    def test_csd_elective_is_general_hit(self, recommender):
        """CSD_ELECTIVE should appear in general_hits, not track_hits."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "CSD_ELECTIVE", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        general_codes = {h.sutd_code for h in recs[0].general_hits}
        assert "CSD_ELECTIVE" in general_codes

    def test_not_relevant_excluded(self, recommender):
        """A module classified as not_relevant should not appear in any hits."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),  # Security core
            _mm("Uni A", "A2", "50.041", "Spring"),  # Security elective
            _mm("Uni A", "A3", "40.242", "Spring"),  # NOT relevant for Security
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        all_codes = {h.sutd_code for h in recs[0].track_hits + recs[0].general_hits}
        assert "40.242" not in all_codes
        # viability should be 2, not 3
        assert recs[0].viability_count == 2

    def test_mandatory_core_not_counted(self, recommender):
        """Mandatory cores (50.001-50.005) should be excluded — not relevant for track."""
        mappings = [
            _mm("Uni A", "A1", "50.001", "Spring"),
            _mm("Uni A", "A2", "50.042", "Spring"),
            _mm("Uni A", "A3", "50.020", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        all_codes = {h.sutd_code for h in recs[0].track_hits + recs[0].general_hits}
        assert "50.001" not in all_codes


# ---------------------------------------------------------------------------
# Ideal Flag
# ---------------------------------------------------------------------------

class TestIdealFlag:
    """Tests for the is_ideal boolean flag."""

    def test_ideal_when_enough_track_hits(self, recommender):
        """is_ideal should be True when track_hits >= min_track_mods_goal."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            min_track_mods_goal=2,
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        assert recs[0].is_ideal is True

    def test_not_ideal_when_insufficient_track_hits(self, recommender):
        """is_ideal should be False when track_hits < min_track_mods_goal."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "CSD_ELECTIVE", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            min_track_mods_goal=2,
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        assert recs[0].is_ideal is False

    def test_ideal_with_goal_1(self, recommender):
        """With goal=1, even 1 track hit makes it ideal."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "CSD_ELECTIVE", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            min_track_mods_goal=1,
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        assert recs[0].is_ideal is True


# ---------------------------------------------------------------------------
# Sorting
# ---------------------------------------------------------------------------

class TestSorting:
    """Tests for result ordering: ideal first, then by track_hits count."""

    def test_ideal_ranked_before_non_ideal(self, recommender):
        """Ideal universities should appear before non-ideal ones."""
        mappings = [
            # Uni NonIdeal: 1 track hit + 1 general
            _mm("Uni NonIdeal", "N1", "50.042", "Spring"),
            _mm("Uni NonIdeal", "N2", "CSD_ELECTIVE", "Spring"),
            # Uni Ideal: 2 track hits
            _mm("Uni Ideal", "I1", "50.042", "Spring"),
            _mm("Uni Ideal", "I2", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            min_track_mods_goal=2,
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        assert recs[0].university == "Uni Ideal"
        assert recs[0].is_ideal is True

    def test_more_track_hits_ranked_higher(self, recommender):
        """Among non-ideal results, more track hits should rank higher."""
        mappings = [
            # Uni Less: 1 track hit + 1 general
            _mm("Uni Less", "L1", "50.042", "Spring"),
            _mm("Uni Less", "L2", "CSD_ELECTIVE", "Spring"),
            # Uni More: 2 track hits
            _mm("Uni More", "M1", "50.042", "Spring"),
            _mm("Uni More", "M2", "50.041", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            min_track_mods_goal=3,  # neither is ideal
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        assert recs[0].university == "Uni More"

    def test_total_count_tiebreaker(self, recommender):
        """With same track hits, more total modules should rank higher."""
        mappings = [
            # Uni A: 1 track + 1 general = 2 total
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "CSD_ELECTIVE", "Spring"),
            # Uni B: 1 track + 1 general + 1 track elective = 3 total (2 track + 1 general)
            _mm("Uni B", "B1", "50.042", "Spring"),
            _mm("Uni B", "B2", "CSD_ELECTIVE", "Spring"),
            _mm("Uni B", "B3", "50.041", "Spring"),  # ISTD elective → track_elective
        ]
        profile = StudentProfile(
            target_track="Security",
            min_track_mods_goal=3,
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        assert recs[0].university == "Uni B"


# ---------------------------------------------------------------------------
# Module Names
# ---------------------------------------------------------------------------

class TestModuleNames:
    """Tests that human-readable module names are populated."""

    def test_module_names_populated(self, recommender):
        """Each ModuleHit should have the human-readable SUTD module name."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        names = {h.sutd_code: h.sutd_name for h in recs[0].track_hits}
        assert names["50.042"] == "Foundations of Cybersecurity"
        assert names["50.020"] == "Network Security"

    def test_csd_elective_name(self, recommender):
        """CSD_ELECTIVE should have the name 'General CSD Mapping Elective'."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "CSD_ELECTIVE", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        gen_names = {h.sutd_code: h.sutd_name for h in recs[0].general_hits}
        assert gen_names["CSD_ELECTIVE"] == "General CSD Mapping Elective"


# ---------------------------------------------------------------------------
# Edge Cases
# ---------------------------------------------------------------------------

class TestEdgeCases:
    """Edge case tests for the recommender."""

    def test_empty_data_returns_empty(self, recommender):
        """No mappings → no results."""
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend([], profile)
        assert recs == []

    def test_unrecognized_code_excluded(self, recommender):
        """Codes not in master_module_names should be silently dropped."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "99.999", "Spring"),  # not in master list
            _mm("Uni A", "A3", "50.020", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        all_codes = {h.sutd_code for h in recs[0].track_hits + recs[0].general_hits}
        assert "99.999" not in all_codes
        assert recs[0].viability_count == 2

    def test_duplicate_sutd_code_same_uni_counted_once(self, recommender):
        """If a uni maps two host courses to the same SUTD code, count it once."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.042", "Spring"),  # duplicate SUTD code
            _mm("Uni A", "A3", "50.020", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        track_codes = [h.sutd_code for h in recs[0].track_hits]
        assert track_codes.count("50.042") == 1
        assert recs[0].viability_count == 2

    def test_ai_track_or_core_50007(self, recommender):
        """50.007 should be recognized as a track core hit for AI track."""
        mappings = [
            _mm("Uni A", "A1", "50.007", "Spring"),
            _mm("Uni A", "A2", "50.021", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Artificial Intelligence",
            min_track_mods_goal=1,
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        core_codes = {h.sutd_code for h in recs[0].track_hits if h.category == "track_core"}
        assert "50.007" in core_codes

    def test_ai_track_or_core_40319(self, recommender):
        """40.319 should also be recognized as a track core hit for AI track."""
        mappings = [
            _mm("Uni A", "A1", "40.319", "Spring"),
            _mm("Uni A", "A2", "50.021", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Artificial Intelligence",
            min_track_mods_goal=1,
            preferred_period="Spring",
        )
        recs = recommender.recommend(mappings, profile)
        core_codes = {h.sutd_code for h in recs[0].track_hits if h.category == "track_core"}
        assert "40.319" in core_codes

    def test_multiple_universities(self, recommender):
        """Multiple universities should each get their own recommendation."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
            _mm("Uni B", "B1", "50.042", "Spring"),
            _mm("Uni B", "B2", "50.041", "Spring"),
        ]
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        unis = {r.university for r in recs}
        assert unis == {"Uni A", "Uni B"}


# ---------------------------------------------------------------------------
# No Track Mode
# ---------------------------------------------------------------------------

class TestNoTrackMode:
    """Tests for the 'No Track' option (target_track='')."""

    def test_no_track_returns_results(self, recommender):
        """With empty target_track, recommendation should still work."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
        ]
        profile = StudentProfile(target_track="", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 1
        assert recs[0].university == "Uni A"

    def test_no_track_all_hits_are_general(self, recommender):
        """In no-track mode, all hits should be general (no track_hits)."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),  # would be Security core normally
            _mm("Uni A", "A2", "50.020", "Spring"),  # would be track elective
        ]
        profile = StudentProfile(target_track="", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        assert len(recs[0].track_hits) == 0
        assert len(recs[0].general_hits) == 2

    def test_no_track_excludes_mandatory_cores(self, recommender):
        """Mandatory cores (50.001-50.005) should still be excluded in no-track mode."""
        mappings = [
            _mm("Uni A", "A1", "50.001", "Spring"),  # mandatory core
            _mm("Uni A", "A2", "50.042", "Spring"),
            _mm("Uni A", "A3", "50.020", "Spring"),
        ]
        profile = StudentProfile(target_track="", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        codes = {h.sutd_code for h in recs[0].general_hits}
        assert "50.001" not in codes
        assert codes == {"50.042", "50.020"}

    def test_no_track_ideal_uses_total_count(self, recommender):
        """In no-track mode, ideal flag = total viability_count >= goal."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
            _mm("Uni A", "A3", "50.021", "Spring"),
        ]
        profile = StudentProfile(target_track="", min_track_mods_goal=3)
        recs = recommender.recommend(mappings, profile)
        assert recs[0].is_ideal is True

    def test_no_track_not_ideal_below_goal(self, recommender):
        """In no-track mode, not ideal if total < goal."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
        ]
        profile = StudentProfile(target_track="", min_track_mods_goal=5)
        recs = recommender.recommend(mappings, profile)
        assert recs[0].is_ideal is False

    def test_no_track_viability_gate_still_applies(self, recommender):
        """Viability threshold (>= 2) still applies in no-track mode."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
        ]
        profile = StudentProfile(target_track="", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 0

    def test_no_track_category_is_csd_elective(self, recommender):
        """All hits in no-track mode should have category 'CSD_ELECTIVE'."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "CSD_ELECTIVE", "Spring"),
        ]
        profile = StudentProfile(target_track="", preferred_period="Spring")
        recs = recommender.recommend(mappings, profile)
        for h in recs[0].general_hits:
            assert h.category == "CSD_ELECTIVE"


# ---------------------------------------------------------------------------
# Must-Map Modules Filtering
# ---------------------------------------------------------------------------

class TestMustMapModules:
    """Tests for the must_map_modules filtering feature."""

    def test_must_map_single_module_keeps_matching_uni(self, recommender):
        """A uni that offers the must-map module should be included."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            preferred_period="Spring",
            must_map_modules={"50.042"},
        )
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 1
        assert recs[0].university == "Uni A"

    def test_must_map_single_module_excludes_non_matching_uni(self, recommender):
        """A uni that does NOT offer the must-map module should be excluded."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
            _mm("Uni B", "B1", "50.041", "Spring"),
            _mm("Uni B", "B2", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            preferred_period="Spring",
            must_map_modules={"50.042"},
        )
        recs = recommender.recommend(mappings, profile)
        unis = {r.university for r in recs}
        assert "Uni A" in unis
        assert "Uni B" not in unis

    def test_must_map_multiple_modules_all_required(self, recommender):
        """All must-map modules must be present — partial match is excluded."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
            _mm("Uni A", "A3", "50.041", "Spring"),
            _mm("Uni B", "B1", "50.042", "Spring"),
            _mm("Uni B", "B2", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            preferred_period="Spring",
            must_map_modules={"50.042", "50.041"},
        )
        recs = recommender.recommend(mappings, profile)
        # Only Uni A has both 50.042 AND 50.041
        unis = {r.university for r in recs}
        assert unis == {"Uni A"}

    def test_must_map_empty_set_no_filtering(self, recommender):
        """Empty must_map_modules should not filter anything."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
            _mm("Uni B", "B1", "50.041", "Spring"),
            _mm("Uni B", "B2", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            preferred_period="Spring",
            must_map_modules=set(),
        )
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 2

    def test_must_map_with_no_track_mode(self, recommender):
        """Must-map filtering should work in no-track mode too."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
            _mm("Uni B", "B1", "50.041", "Spring"),
            _mm("Uni B", "B2", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            target_track="",
            preferred_period="Spring",
            must_map_modules={"50.042"},
        )
        recs = recommender.recommend(mappings, profile)
        unis = {r.university for r in recs}
        assert unis == {"Uni A"}

    def test_must_map_interacts_with_taken(self, recommender):
        """A must-map module that is also taken is excluded — so the uni fails the must-map check."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
            _mm("Uni A", "A3", "50.041", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            preferred_period="Spring",
            taken_modules={"50.042"},
            must_map_modules={"50.042"},
        )
        recs = recommender.recommend(mappings, profile)
        # 50.042 is taken → excluded from hits → must-map check fails
        assert len(recs) == 0

    def test_must_map_with_period_splitting(self, recommender):
        """Must-map filtering applies per (uni, period) bucket."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Fall"),
            _mm("Uni A", "A2", "50.020", "Fall"),
            _mm("Uni A", "A3", "50.041", "Spring"),
            _mm("Uni A", "A4", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            preferred_period="",  # Both
            must_map_modules={"50.042"},
        )
        recs = recommender.recommend(mappings, profile)
        # Only the Fall bucket has 50.042 — Spring bucket should be excluded
        assert len(recs) == 1
        assert recs[0].period == "Fall"

    def test_must_map_impossible_module_excludes_all(self, recommender):
        """If the must-map module doesn't exist at any uni, result is empty."""
        mappings = [
            _mm("Uni A", "A1", "50.042", "Spring"),
            _mm("Uni A", "A2", "50.020", "Spring"),
        ]
        profile = StudentProfile(
            target_track="Security",
            preferred_period="Spring",
            must_map_modules={"50.999"},  # doesn't exist anywhere
        )
        recs = recommender.recommend(mappings, profile)
        assert len(recs) == 0
