# =============================================================================
# tests/test_integration.py — Phase 5: End-to-end integration tests
# =============================================================================
"""
Integration tests that wire up the full pipeline:
  Excel → data_loader → TrackEngine → Recommender → results

These tests use the REAL Excel file so they also act as smoke tests for the
data quality. Skip them when the file is absent (CI environments).
"""
import pytest
from pathlib import Path
from src.data_loader import load_mapping_data
from src.track_engine import TrackEngine
from src.recommender import Recommender
from src.models import StudentProfile, UniRecommendation

EXCEL = Path(__file__).resolve().parent.parent / "GEXP Reference course list (CSD).xlsx"
KB = Path(__file__).resolve().parent.parent / "sutd_tracks.json"

pytestmark = pytest.mark.skipif(
    not EXCEL.exists(), reason="Excel file not found — skipping integration tests"
)


@pytest.fixture(scope="module")
def mappings():
    """Load once for the whole module — expensive I/O."""
    return load_mapping_data(str(EXCEL), str(KB))


@pytest.fixture(scope="module")
def engine():
    return TrackEngine(str(KB))


@pytest.fixture(scope="module")
def rec(engine):
    return Recommender(engine)


# ---------------------------------------------------------------------------
# Smoke Tests
# ---------------------------------------------------------------------------

class TestSmoke:
    """Basic pipeline smoke tests."""

    def test_load_returns_nonempty(self, mappings):
        """Excel should produce at least 100 mappings."""
        assert len(mappings) > 100

    def test_all_sutd_codes_normalised(self, mappings):
        """Every SUTD code should be a clean XX.XXX string or CSD_ELECTIVE."""
        import re
        pat = re.compile(r"^\d{2}\.\d{3}$")
        for m in mappings:
            if m.sutd_code == "CSD_ELECTIVE":
                continue
            assert pat.match(m.sutd_code), f"Bad code: {m.sutd_code!r} from {m.university}"

    def test_universities_present(self, mappings):
        """Should have at least 50 universities."""
        unis = {m.university for m in mappings}
        assert len(unis) >= 50

    def test_recommend_returns_results(self, rec, mappings):
        """Security track, Spring, should return at least one recommendation."""
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = rec.recommend(mappings, profile)
        assert len(recs) >= 1

    def test_recommend_all_periods(self, rec, mappings):
        """With no period preference, should get more results (split by period)."""
        profile = StudentProfile(target_track="Security", preferred_period="")
        recs = rec.recommend(mappings, profile)
        assert len(recs) >= 1
        # Each recommendation should have a concrete period, not "Fall/Spring"
        for r in recs:
            assert r.period in ("Fall", "Spring"), f"Unexpected period: {r.period}"

    def test_both_equals_fall_plus_spring_real_data(self, rec, mappings):
        """'Both' results should equal the union of Fall-only and Spring-only."""
        both = rec.recommend(mappings, StudentProfile(
            target_track="Security", preferred_period=""
        ))
        fall = rec.recommend(mappings, StudentProfile(
            target_track="Security", preferred_period="Fall"
        ))
        spring = rec.recommend(mappings, StudentProfile(
            target_track="Security", preferred_period="Spring"
        ))
        both_set = {(r.university, r.period, r.viability_count) for r in both}
        combined = {(r.university, r.period, r.viability_count) for r in fall + spring}
        assert both_set == combined


# ---------------------------------------------------------------------------
# Track-Specific End-to-End
# ---------------------------------------------------------------------------

class TestTrackEndToEnd:
    """Run recommendations for each of the 7 tracks and verify structure."""

    @pytest.mark.parametrize("track_name", [
        "Artificial Intelligence",
        "Data Analytics",
        "Financial Technology",
        "IoT and Intelligent Systems",
        "Security",
        "Software Engineering",
        "Visual Analytics and Computing",
    ])
    def test_track_returns_results(self, rec, mappings, track_name):
        """Every track should return at least 1 university when period is empty."""
        profile = StudentProfile(target_track=track_name, preferred_period="")
        recs = rec.recommend(mappings, profile)
        assert len(recs) >= 1, f"No results for {track_name}"

    @pytest.mark.parametrize("track_name", [
        "Artificial Intelligence",
        "Data Analytics",
        "Financial Technology",
        "IoT and Intelligent Systems",
        "Security",
        "Software Engineering",
        "Visual Analytics and Computing",
    ])
    def test_no_duplicate_track_hits(self, rec, mappings, track_name):
        """Within a single recommendation, no SUTD code should be duplicated."""
        profile = StudentProfile(target_track=track_name, preferred_period="")
        recs = rec.recommend(mappings, profile)
        for r in recs:
            track_codes = [h.sutd_code for h in r.track_hits]
            assert len(track_codes) == len(set(track_codes)), (
                f"Duplicate track hits at {r.university}: {track_codes}"
            )


# ---------------------------------------------------------------------------
# Realistic Scenario
# ---------------------------------------------------------------------------

class TestRealisticScenario:
    """Scenario tests that mimic real student use cases."""

    def test_student_with_taken_modules(self, rec, mappings):
        """A student who already took 50.042 and 50.020 — these should be excluded."""
        profile = StudentProfile(
            taken_modules={"50.042", "50.020"},
            target_track="Security",
            preferred_period="Spring",
        )
        recs = rec.recommend(mappings, profile)
        for r in recs:
            all_codes = {h.sutd_code for h in r.track_hits + r.general_hits}
            assert "50.042" not in all_codes, f"50.042 still in {r.university}"
            assert "50.020" not in all_codes, f"50.020 still in {r.university}"

    def test_student_high_goal(self, rec, mappings):
        """With a very high goal, fewer universities should be ideal."""
        profile_low = StudentProfile(
            target_track="Security", preferred_period="", min_track_mods_goal=1
        )
        profile_high = StudentProfile(
            target_track="Security", preferred_period="", min_track_mods_goal=6
        )
        recs_low = rec.recommend(mappings, profile_low)
        recs_high = rec.recommend(mappings, profile_high)
        ideal_low = sum(1 for r in recs_low if r.is_ideal)
        ideal_high = sum(1 for r in recs_high if r.is_ideal)
        assert ideal_low >= ideal_high, "Higher goal should produce fewer ideals"

    def test_output_structure(self, rec, mappings):
        """Every result should have properly structured UniRecommendation."""
        profile = StudentProfile(target_track="Security", preferred_period="Spring")
        recs = rec.recommend(mappings, profile)
        for r in recs:
            assert isinstance(r, UniRecommendation)
            assert isinstance(r.university, str) and r.university
            assert isinstance(r.track_hits, list)
            assert isinstance(r.general_hits, list)
            assert isinstance(r.is_ideal, bool)
            assert isinstance(r.viability_count, int) and r.viability_count >= 2
            for h in r.track_hits + r.general_hits:
                assert h.sutd_code
                assert h.sutd_name
                assert h.category in ("track_core", "track_elective", "CSD_ELECTIVE")
