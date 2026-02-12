# =============================================================================
# src/data_loader.py — Load and normalize GEXP Excel data into ModuleMapping list
# =============================================================================
"""
Reads the GEXP Reference course list Excel file and produces a clean
list of ModuleMapping objects.

Key responsibilities:
  1. Auto-detect header row (row 8 in the real file).
  2. Normalize SUTD codes (float → string, XXX → CSD_ELECTIVE, strip).
  3. Normalize periods (strip, title-case, canonical slash order).
  4. Collect exclusion triples from Obsolete / Rejected / Pending / Insufficient Info.
  5. Remove excluded and invalid rows.
"""
from __future__ import annotations

import json
import math
import re
from pathlib import Path
from typing import List, Optional, Set, Tuple

import pandas as pd

from src.models import ModuleMapping


# ---------------------------------------------------------------------------
# Normalizers — exported individually for unit-testability
# ---------------------------------------------------------------------------

def normalize_sutd_code(raw) -> Optional[str]:
    """Convert a raw SUTD code (float/string/NaN) into canonical form.

    Rules:
        - NaN / None / empty string → None (row will be dropped)
        - Float (50.02) → "50.020" (zero-padded to 3 decimals)
        - "50.XXX" / variants → "CSD_ELECTIVE"
        - "CSD_ELECTIVE" stays as-is
        - All strings stripped of whitespace/tabs and trailing dots
        - Cross-pillar codes like "01.116" or "40.319" pass through unchanged
    """
    # Handle None
    if raw is None:
        return None

    # Handle NaN (float NaN)
    if isinstance(raw, float):
        if math.isnan(raw):
            return None
        # Float like 50.02 → format to XX.XXX
        return _format_float_code(raw)

    # Handle integers (edge case: 50 → "50.000")
    if isinstance(raw, int):
        return _format_float_code(float(raw))

    # From here on, it must be a string
    raw = str(raw).strip().rstrip("\t")

    # Empty after stripping?
    if not raw:
        return None

    # Strip trailing dots (typos like "50.020.")
    raw = raw.rstrip(".")

    # Check for XXX pattern (any prefix + .XXX)
    if re.search(r"\.XXX", raw, re.IGNORECASE):
        return "CSD_ELECTIVE"

    # Already the sentinel value
    if raw == "CSD_ELECTIVE":
        return "CSD_ELECTIVE"

    # Try to parse as a float to normalise (handles cases like "50.02")
    try:
        val = float(raw)
        return _format_float_code(val)
    except ValueError:
        # Not numeric — return stripped string as-is
        return raw


def _format_float_code(val: float) -> str:
    """Format a numeric code as XX.XXX with zero-padding.

    50.02  → "50.020"
    50.007 → "50.007"
    01.116 → "01.116"
    """
    # Split into integer and decimal parts
    int_part = int(val)
    # Use round to avoid floating-point artefacts (e.g. 50.001 → 50.00099...)
    dec_part = round(val - int_part, 4)

    # Determine the decimal digits (at least 3)
    dec_str = f"{dec_part:.3f}"[2:]  # "0.020" → "020"

    # For codes with more than 3 decimal digits (e.g. 01.116 → "01.116")
    # Check if the raw float has >3 decimal significance
    # f"{val:.3f}" handles it correctly for all our cases
    return f"{int_part:02d}.{dec_str}"


def normalize_period(raw) -> Optional[str]:
    """Clean a period string into canonical form.

    Rules:
        - None / NaN / empty → None
        - Strip whitespace
        - Title-case ("fall" → "Fall")
        - Slash variants → "Fall/Spring" (canonical order)
        - "Not offered" → None
    """
    if raw is None:
        return None

    if isinstance(raw, float):
        if math.isnan(raw):
            return None
        return None  # numeric period makes no sense

    raw = str(raw).strip()
    if not raw:
        return None

    lowered = raw.lower()

    # "Not offered" in any casing → drop
    if "not offered" in lowered:
        return None

    # Handle slash variants: "Fall/Spring", "Spring/Fall", "Fall/ Spring"
    if "/" in raw:
        parts = [p.strip().title() for p in raw.split("/")]
        # Canonical order: always "Fall/Spring"
        parts_set = set(parts)
        if parts_set == {"Fall", "Spring"}:
            return "Fall/Spring"
        # Unknown slash combo — just join in canonical form
        return "/".join(sorted(parts))

    # Simple single-semester
    return raw.strip().title()


def period_matches(row_period: Optional[str], preference: str) -> bool:
    """Check if a mapping's period matches the student's preference.

    Args:
        row_period: The normalized period of the mapping row (e.g. "Fall", "Spring", "Fall/Spring", or None)
        preference: The student's preferred period ("Fall", "Spring", or "" for both)

    Returns:
        True if the row should be included for this preference.
    """
    # None period (dropped rows) never match
    if row_period is None:
        return False

    # Empty preference = student is open to both → match everything
    if not preference:
        return True

    # Exact match or the row covers both semesters
    if row_period == preference:
        return True
    if row_period == "Fall/Spring":
        return True

    return False


# ---------------------------------------------------------------------------
# Excel Loader
# ---------------------------------------------------------------------------

def load_mapping_data(
    excel_path: str,
    kb_path: str | None = None,
) -> List[ModuleMapping]:
    """Load and clean the GEXP Excel mapping data.

    Args:
        excel_path: Path to the .xlsx file.
        kb_path: Optional path to sutd_tracks.json (unused here but accepted
                 for forward-compatibility with filtering by known codes).

    Returns:
        A list of clean ModuleMapping objects.
    """
    excel_path = Path(excel_path)

    # --- Step 1: Load the Mapping sheet and auto-detect the header row ---
    mapping_df = _load_sheet_with_header(excel_path, "Mapping")

    # --- Step 2: Collect exclusion triples from the other sheets ---
    exclusions = _collect_exclusion_triples(excel_path)

    # --- Step 3: Clean and filter rows ---
    results: List[ModuleMapping] = []
    for _, row in mapping_df.iterrows():
        uni = _get_column(row, ["Partner University (PU)", "Partner University",
                                "University", "PU"])
        if not uni:
            continue

        host_code = _get_column(row, ["PU Course Code", "Host Code",
                                      "Host Course Code"])
        host_title = _get_column(row, ["PU Course Title", "Host Title",
                                       "Host Course Title"])

        # Try multiple column name patterns for SUTD code
        raw_sutd = _get_sutd_code_column(row)
        sutd_code = normalize_sutd_code(raw_sutd)
        if sutd_code is None:
            continue

        sutd_title = _get_column(row, ["SUTD Course Title", "SUTD Title"])

        raw_period = _get_column_raw(row, [
            "Exchange Term (SUTD Fall or Spring)", "Period", "Semester",
        ])
        period = normalize_period(raw_period)
        if period is None:
            continue

        remarks = _get_column(row, ["Remarks"])

        # --- Exclusion check ---
        triple = (uni.lower(), host_code.lower(), sutd_code.lower())
        if triple in exclusions:
            continue

        results.append(
            ModuleMapping(
                university=uni,
                host_code=host_code,
                host_title=host_title,
                sutd_code=sutd_code,
                sutd_title=sutd_title,
                period=period,
                remarks=remarks,
            )
        )

    return results


# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

def _clean_str(val) -> str:
    """Convert any value to a stripped string, treating NaN as empty."""
    if val is None:
        return ""
    if isinstance(val, float) and math.isnan(val):
        return ""
    return str(val).strip()


def _get_column(row: pd.Series, candidates: List[str]) -> str:
    """Try each candidate column name, returning the first non-empty stripped string."""
    for col in candidates:
        if col in row.index:
            return _clean_str(row[col])
    return ""


def _get_column_raw(row: pd.Series, candidates: List[str]):
    """Try each candidate column name, returning the first raw value found."""
    for col in candidates:
        if col in row.index:
            return row[col]
    return ""


def _load_sheet_with_header(excel_path: Path, sheet_name: str) -> pd.DataFrame:
    """Load an Excel sheet, auto-detecting the header row.

    Strategy: Try rows 0..15. The header row is the one that has BOTH a
    university-like column AND a course-code-like column — this avoids
    false positives from disclaimer text that happens to mention "university".
    """
    for header_row in range(0, 16):
        try:
            df = pd.read_excel(excel_path, sheet_name=sheet_name, header=header_row)
            cols_lower = [str(c).lower().strip() for c in df.columns]
            has_uni = any(
                c.startswith("partner university")
                or c.startswith("university")
                or c == "pu"
                for c in cols_lower
            )
            has_code = any(
                "course code" in c or "host code" in c or "pu course" in c
                for c in cols_lower
            )
            if has_uni and has_code:
                return df
        except Exception:
            continue
    # Fallback: just use row 0
    return pd.read_excel(excel_path, sheet_name=sheet_name, header=0)


def _get_sutd_code_column(row: pd.Series):
    """Extract the SUTD code value from a row, trying common column names."""
    for col_name in [
        "SUTD Course Code", "SUTD Code", "SUTD course code",
        "SUTD code", "Course Code", "SUTD Mod Code",
    ]:
        if col_name in row.index:
            return row[col_name]
    # Fallback: look for any column containing "SUTD" and ("Code" or "course")
    for col_name in row.index:
        col_lower = str(col_name).lower()
        if "sutd" in col_lower and ("code" in col_lower or "course" in col_lower):
            return row[col_name]
    return None


def _collect_exclusion_triples(excel_path: Path) -> Set[Tuple[str, str, str]]:
    """Gather (university, host_code, sutd_code) triples from exclusion sheets.

    These sheets contain courses that should NOT appear in clean recommendations:
    Obsolete, Rejected, Pending, Insufficient Info.

    The exclusion sheets have disclaimer rows at the top (like the Mapping sheet)
    and the actual data starts around row 7. Since they don't have proper named
    headers, we load with header=None and use positional columns:
      col 0 = university, col 1 = host code, col 5 = SUTD course code.
    We skip rows that look like disclaimers (first cell is a long sentence).
    """
    exclusion_sheets = ["Obsolete", "Rejected", "Pending", "Insufficient Info"]
    triples: Set[Tuple[str, str, str]] = set()

    for sheet in exclusion_sheets:
        try:
            df = pd.read_excel(excel_path, sheet_name=sheet, header=None)
        except Exception:
            continue  # Sheet may not exist — skip silently

        for _, row in df.iterrows():
            if len(row) < 6:
                continue

            # Positional columns: 0=uni, 1=host_code, 5=sutd_code
            raw_uni = row.iloc[0]
            raw_host = row.iloc[1]
            raw_sutd = row.iloc[5]

            uni = _clean_str(raw_uni)
            # Skip disclaimer rows — they tend to be very long sentences
            if not uni or len(uni) > 100:
                continue
            # Skip rows where the "university" column looks like a header/disclaimer
            if any(word in uni.lower() for word in ["course", "information", "student", "mapping", "list"]):
                continue

            host_code = _clean_str(raw_host)
            sutd_code = normalize_sutd_code(raw_sutd)

            if uni and sutd_code:
                triples.add((uni.lower(), host_code.lower(), sutd_code.lower()))

    return triples
