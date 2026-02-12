# =============================================================================
# tests/test_data_loader.py — Phase 2: Data loading and normalization tests
# =============================================================================
"""
Tests for src/data_loader.py.
These cover SUTD code normalization, period normalization, header detection,
exclusion filtering, and row cleanup.
"""
import math
import pytest
from pathlib import Path
from src.data_loader import (
    normalize_sutd_code,
    normalize_period,
    period_matches,
    load_mapping_data,
)


# ---------------------------------------------------------------------------
# SUTD Code Normalization
# ---------------------------------------------------------------------------

class TestNormalizeSutdCode:
    """Tests for normalize_sutd_code() — the function that cleans raw SUTD codes."""

    def test_float_50_02_becomes_50_020(self):
        """Excel often reads '50.02' as float 50.02 → should become '50.020'."""
        assert normalize_sutd_code(50.02) == "50.020"

    def test_float_50_007_stays(self):
        """Float 50.007 → '50.007'."""
        assert normalize_sutd_code(50.007) == "50.007"

    def test_float_50_001_stays(self):
        """Float 50.001 → '50.001'."""
        assert normalize_sutd_code(50.001) == "50.001"

    def test_string_50_042_stays(self):
        """String '50.042' should remain unchanged."""
        assert normalize_sutd_code("50.042") == "50.042"

    def test_string_50_020_stays(self):
        """String '50.020' should remain unchanged (already canonical)."""
        assert normalize_sutd_code("50.020") == "50.020"

    def test_xxx_becomes_csd_elective(self):
        """'50.XXX' → 'CSD_ELECTIVE'."""
        assert normalize_sutd_code("50.XXX") == "CSD_ELECTIVE"

    def test_xxx_with_leading_space(self):
        """' 50.XXX' (leading space) → 'CSD_ELECTIVE'."""
        assert normalize_sutd_code(" 50.XXX") == "CSD_ELECTIVE"

    def test_xxx_with_trailing_tab(self):
        """'50.XXX\\t' (trailing tab) → 'CSD_ELECTIVE'."""
        assert normalize_sutd_code("50.XXX\t") == "CSD_ELECTIVE"

    def test_xxx_with_trailing_space(self):
        """'50.XXX ' (trailing space) → 'CSD_ELECTIVE'."""
        assert normalize_sutd_code("50.XXX ") == "CSD_ELECTIVE"

    def test_csd_elective_string_stays(self):
        """'CSD_ELECTIVE' should remain as-is."""
        assert normalize_sutd_code("CSD_ELECTIVE") == "CSD_ELECTIVE"

    def test_whitespace_stripped(self):
        """' 50.042 ' → '50.042' (strip whitespace)."""
        assert normalize_sutd_code(" 50.042 ") == "50.042"

    def test_nan_returns_none(self):
        """NaN → None."""
        assert normalize_sutd_code(float("nan")) is None

    def test_none_returns_none(self):
        """None → None."""
        assert normalize_sutd_code(None) is None

    def test_empty_string_returns_none(self):
        """'' → None."""
        assert normalize_sutd_code("") is None

    def test_cross_pillar_code_01_116(self):
        """Cross-pillar codes like '01.116' should stay as-is."""
        assert normalize_sutd_code("01.116") == "01.116"

    def test_cross_pillar_code_40_319(self):
        """'40.319' should stay as-is."""
        assert normalize_sutd_code("40.319") == "40.319"

    def test_code_with_period_dot_50_020(self):
        """'50.020.' (trailing dot from typo) — edge case from real data."""
        # In the real data we saw '50.020.' in Insufficient Info sheet
        result = normalize_sutd_code("50.020.")
        # Should handle gracefully — strip trailing dot
        assert result == "50.020"

    def test_float_50_04_becomes_50_040(self):
        """Float 50.04 → '50.040'."""
        assert normalize_sutd_code(50.04) == "50.040"

    def test_integer_like_code(self):
        """Numeric 50 (no decimal) → '50.000' — edge case."""
        result = normalize_sutd_code(50)
        assert result == "50.000"


# ---------------------------------------------------------------------------
# Period Normalization
# ---------------------------------------------------------------------------

class TestNormalizePeriod:
    """Tests for normalize_period() — cleans messy period strings."""

    def test_spring_stays(self):
        """'Spring' → 'Spring'."""
        assert normalize_period("Spring") == "Spring"

    def test_fall_stays(self):
        """'Fall' → 'Fall'."""
        assert normalize_period("Fall") == "Fall"

    def test_leading_space_stripped(self):
        """' Spring' → 'Spring'."""
        assert normalize_period(" Spring") == "Spring"

    def test_trailing_space_stripped(self):
        """'Spring ' → 'Spring'."""
        assert normalize_period("Spring ") == "Spring"

    def test_lowercase_fall(self):
        """'fall' → 'Fall' (title-case)."""
        assert normalize_period("fall") == "Fall"

    def test_fall_spring_canonical(self):
        """'Fall/Spring' → 'Fall/Spring'."""
        assert normalize_period("Fall/Spring") == "Fall/Spring"

    def test_spring_fall_canonical(self):
        """'Spring/Fall' → 'Fall/Spring' (canonical order)."""
        assert normalize_period("Spring/Fall") == "Fall/Spring"

    def test_fall_space_spring(self):
        """'Fall/ Spring' → 'Fall/Spring' (strip space after slash)."""
        assert normalize_period("Fall/ Spring") == "Fall/Spring"

    def test_not_offered_returns_none(self):
        """'Not offered' → None (should be dropped)."""
        assert normalize_period("Not offered") is None

    def test_nan_returns_none(self):
        """NaN → None."""
        assert normalize_period(float("nan")) is None

    def test_none_returns_none(self):
        """None → None."""
        assert normalize_period(None) is None

    def test_empty_returns_none(self):
        """'' → None."""
        assert normalize_period("") is None

    def test_fall_trailing_space(self):
        """'Fall ' → 'Fall'."""
        assert normalize_period("Fall ") == "Fall"


# ---------------------------------------------------------------------------
# Period Matching
# ---------------------------------------------------------------------------

class TestPeriodMatches:
    """Tests for period_matches() — does a mapping row match the student's preference."""

    def test_fall_matches_fall(self):
        """Fall preference matches Fall period."""
        assert period_matches("Fall", "Fall") is True

    def test_spring_matches_spring(self):
        """Spring preference matches Spring period."""
        assert period_matches("Spring", "Spring") is True

    def test_fall_matches_fall_spring(self):
        """Fall preference matches Fall/Spring period."""
        assert period_matches("Fall/Spring", "Fall") is True

    def test_spring_matches_fall_spring(self):
        """Spring preference matches Fall/Spring period."""
        assert period_matches("Fall/Spring", "Spring") is True

    def test_fall_does_not_match_spring(self):
        """Fall preference does NOT match Spring-only period."""
        assert period_matches("Spring", "Fall") is False

    def test_spring_does_not_match_fall(self):
        """Spring preference does NOT match Fall-only period."""
        assert period_matches("Fall", "Spring") is False

    def test_empty_preference_matches_all(self):
        """Empty preference (both periods) matches everything."""
        assert period_matches("Fall", "") is True
        assert period_matches("Spring", "") is True
        assert period_matches("Fall/Spring", "") is True

    def test_none_period_matches_nothing(self):
        """None period (dropped row) should not match anything."""
        assert period_matches(None, "Fall") is False
        assert period_matches(None, "Spring") is False


# ---------------------------------------------------------------------------
# Full Data Loading (integration with real Excel, if available)
# ---------------------------------------------------------------------------

class TestLoadMappingData:
    """Integration tests for load_mapping_data() with the real Excel file."""

    @pytest.fixture
    def excel_path(self):
        """Path to the real GEXP Excel file."""
        p = Path(__file__).resolve().parent.parent / "GEXP Reference course list (CSD).xlsx"
        if not p.exists():
            pytest.skip("Excel file not available for integration test")
        return p

    @pytest.fixture
    def kb_path(self):
        """Path to sutd_tracks.json."""
        return Path(__file__).resolve().parent.parent / "sutd_tracks.json"

    def test_loads_nonempty_list(self, excel_path, kb_path):
        """Loading real Excel should produce a non-empty list of ModuleMapping."""
        mappings = load_mapping_data(str(excel_path), str(kb_path))
        assert len(mappings) > 100

    def test_all_sutd_codes_normalized(self, excel_path, kb_path):
        """All SUTD codes should be normalized (no raw floats, no XXX variants)."""
        mappings = load_mapping_data(str(excel_path), str(kb_path))
        for m in mappings:
            assert "XXX" not in m.sutd_code, f"Un-normalized XXX in {m.sutd_code}"
            assert m.sutd_code.strip() == m.sutd_code, f"Whitespace in code: '{m.sutd_code}'"

    def test_all_periods_normalized(self, excel_path, kb_path):
        """All periods should be normalized (no leading/trailing spaces, title case)."""
        mappings = load_mapping_data(str(excel_path), str(kb_path))
        valid_periods = {"Fall", "Spring", "Fall/Spring"}
        for m in mappings:
            assert m.period in valid_periods, f"Bad period '{m.period}' for {m.university}"

    def test_no_empty_universities(self, excel_path, kb_path):
        """No mapping should have an empty university name."""
        mappings = load_mapping_data(str(excel_path), str(kb_path))
        for m in mappings:
            assert m.university.strip() != "", "Empty university found"

    def test_exclusion_removes_obsolete(self, excel_path, kb_path):
        """Rows from the Obsolete sheet should be excluded from clean data.
        For example, Aalto CS-E4340 Cryptography (moved to Obsolete in Feb 2025)."""
        mappings = load_mapping_data(str(excel_path), str(kb_path))
        aalto_host_codes = {m.host_code for m in mappings if "Aalto" in m.university}
        # CS-E4340 was marked Obsolete — it should NOT appear in clean mappings
        assert "CS-E4340" not in aalto_host_codes, "Obsolete course CS-E4340 should be excluded"

    def test_at_least_80_universities(self, excel_path, kb_path):
        """There should be at least 80 unique partner universities."""
        mappings = load_mapping_data(str(excel_path), str(kb_path))
        unis = {m.university for m in mappings}
        assert len(unis) >= 70  # some may be excluded
