# =============================================================================
# tests/test_models.py — Phase 1: Model dataclass tests
# =============================================================================
"""
Tests for the pure data structures in src/models.py.
These verify that dataclasses can be constructed properly, have correct
defaults, and behave as expected with Python set/list operations.
"""
import pytest
from src.models import StudentProfile, ModuleMapping, ModuleHit, UniRecommendation


# ---- StudentProfile construction ----

class TestStudentProfile:
    """Tests for StudentProfile dataclass."""

    def test_default_construction(self):
        """A default StudentProfile should have empty taken_modules, no track, goal=1, no period."""
        profile = StudentProfile()
        assert profile.taken_modules == set()
        assert profile.target_track == ""
        assert profile.min_track_mods_goal == 1
        assert profile.preferred_period == ""

    def test_construction_with_values(self):
        """StudentProfile should store provided values correctly."""
        profile = StudentProfile(
            taken_modules={"50.001", "50.002"},
            target_track="Security",
            min_track_mods_goal=2,
            preferred_period="Spring",
        )
        assert profile.taken_modules == {"50.001", "50.002"}
        assert profile.target_track == "Security"
        assert profile.min_track_mods_goal == 2
        assert profile.preferred_period == "Spring"

    def test_taken_modules_is_a_set(self):
        """taken_modules should support set operations (add, discard, in)."""
        profile = StudentProfile(taken_modules={"50.001"})
        profile.taken_modules.add("50.042")
        assert "50.042" in profile.taken_modules
        assert len(profile.taken_modules) == 2

    def test_separate_instances_have_independent_sets(self):
        """Two StudentProfiles should not share the same taken_modules set."""
        p1 = StudentProfile()
        p2 = StudentProfile()
        p1.taken_modules.add("50.001")
        assert "50.001" not in p2.taken_modules


# ---- ModuleMapping construction ----

class TestModuleMapping:
    """Tests for ModuleMapping dataclass."""

    def test_construction_required_fields(self):
        """ModuleMapping requires university, host_code, host_title, sutd_code."""
        m = ModuleMapping(
            university="Aalto University",
            host_code="CS-E4300",
            host_title="Network Security",
            sutd_code="50.020",
        )
        assert m.university == "Aalto University"
        assert m.host_code == "CS-E4300"
        assert m.sutd_code == "50.020"

    def test_default_optional_fields(self):
        """Optional fields should default to empty strings."""
        m = ModuleMapping(
            university="Test Uni",
            host_code="X1",
            host_title="Test Course",
            sutd_code="50.001",
        )
        assert m.sutd_title == ""
        assert m.period == ""
        assert m.remarks == ""

    def test_full_construction(self):
        """ModuleMapping with all fields provided."""
        m = ModuleMapping(
            university="KTH Royal Institute of Technology",
            host_code="DD2482",
            host_title="Automated Testing",
            sutd_code="50.053",
            sutd_title="Software Testing and Verification",
            period="Fall",
            remarks="Must have Java background",
        )
        assert m.period == "Fall"
        assert m.remarks == "Must have Java background"


# ---- ModuleHit construction ----

class TestModuleHit:
    """Tests for ModuleHit dataclass."""

    def test_construction(self):
        """ModuleHit should store classification info for a single module match."""
        hit = ModuleHit(
            sutd_code="50.042",
            sutd_name="Foundations of Cybersecurity",
            host_code="CS-E4320",
            host_title="Cryptography and Data Security",
            category="track_core",
        )
        assert hit.sutd_code == "50.042"
        assert hit.category == "track_core"


# ---- UniRecommendation construction ----

class TestUniRecommendation:
    """Tests for UniRecommendation dataclass."""

    def test_default_construction(self):
        """Default UniRecommendation should have empty lists and False ideal."""
        rec = UniRecommendation(university="Test Uni")
        assert rec.university == "Test Uni"
        assert rec.track_hits == []
        assert rec.general_hits == []
        assert rec.is_ideal is False
        assert rec.viability_count == 0
        assert rec.period == ""

    def test_construction_with_hits(self):
        """UniRecommendation should accept lists of ModuleHit."""
        hit1 = ModuleHit("50.042", "Foundations of Cybersecurity", "H1", "Host1", "track_core")
        hit2 = ModuleHit("CSD_ELECTIVE", "General CSD Mapping Elective", "H2", "Host2", "general_csd")
        rec = UniRecommendation(
            university="Aalto University",
            track_hits=[hit1],
            general_hits=[hit2],
            is_ideal=True,
            viability_count=2,
            period="Fall",
        )
        assert len(rec.track_hits) == 1
        assert len(rec.general_hits) == 1
        assert rec.is_ideal is True
        assert rec.viability_count == 2

    def test_separate_instances_have_independent_lists(self):
        """Two UniRecommendations should not share the same hit lists."""
        r1 = UniRecommendation(university="A")
        r2 = UniRecommendation(university="B")
        r1.track_hits.append(
            ModuleHit("50.042", "Cybersec", "H1", "Host1", "track_core")
        )
        assert len(r2.track_hits) == 0
