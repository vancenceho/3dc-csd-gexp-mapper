# =============================================================================
# src/recommender.py — Recommendation pipeline: filter → classify → rank
# =============================================================================
"""
Orchestrates the full recommendation flow:

1. Filter mappings by preferred period (row-level).
2. Exclude already-taken modules.
3. Exclude unrecognised codes (not in master_module_names).
4. Group by university.
5. For each university, classify hits using TrackEngine.
6. De-duplicate SUTD codes per university (keep first host mapping).
7. Apply viability gate (≥ 2 mappable modules).
8. Set the is_ideal flag.
9. Sort: ideal DESC → track_hits count DESC → total count DESC.
"""
from __future__ import annotations

from collections import defaultdict
from typing import Dict, List, Set, Tuple

from src.data_loader import period_matches
from src.models import ModuleHit, ModuleMapping, StudentProfile, UniRecommendation
from src.track_engine import TrackEngine


# Minimum number of mappable modules for a university to be recommended
VIABILITY_THRESHOLD = 2


class Recommender:
    """Produces ranked university recommendations for a student profile."""

    def __init__(self, engine: TrackEngine):
        """
        Args:
            engine: A loaded TrackEngine with track definitions and module names.
        """
        self._engine = engine

    def recommend(
        self,
        mappings: List[ModuleMapping],
        profile: StudentProfile,
    ) -> List[UniRecommendation]:
        """Run the full recommendation pipeline.

        Args:
            mappings: Clean list of ModuleMapping (from data_loader).
            profile: The student's academic profile and preferences.

        Returns:
            A sorted list of UniRecommendation, best first.
        """
        known_codes: Set[str] = set(self._engine.module_names.keys())
        track_name = profile.target_track

        # --- Step 1 & 2 & 3: Filter rows ---
        # Group relevant rows by (university, effective_period).
        # A student goes for ONE semester, so a university's Fall and Spring
        # offerings are separate recommendations.  "Fall/Spring" rows
        # contribute to BOTH buckets.
        #
        # When the student picks a specific period (Fall or Spring), only
        # that period's bucket is populated.  When they pick "Both"
        # (preferred_period == ""), both buckets are populated.

        # Determine which effective periods to build buckets for
        if profile.preferred_period:
            # Specific preference — only one bucket
            target_periods = [profile.preferred_period]
        else:
            # "Both" — two separate buckets
            target_periods = ["Fall", "Spring"]

        # key = (university, effective_period)
        uni_period_rows: Dict[Tuple[str, str], List[ModuleMapping]] = defaultdict(list)

        for m in mappings:
            # Period filter — still applied at row level
            if not period_matches(m.period, profile.preferred_period):
                continue
            # Taken-module exclusion
            if m.sutd_code in profile.taken_modules:
                continue
            # Unrecognised code exclusion
            if m.sutd_code not in known_codes:
                continue

            # Assign the row to the correct (uni, period) bucket(s)
            if m.period == "Fall/Spring":
                # Available both semesters — add to each target bucket
                for tp in target_periods:
                    uni_period_rows[(m.university, tp)].append(m)
            else:
                # Single-period row goes into its own period bucket
                uni_period_rows[(m.university, m.period)].append(m)

        no_track = not track_name  # "No Track" mode

        # --- Step 4-9: Build recommendations per (university, period) ---
        results: List[UniRecommendation] = []
        for (uni, period), rows in uni_period_rows.items():
            track_hits: List[ModuleHit] = []
            general_hits: List[ModuleHit] = []
            seen_codes: Set[str] = set()  # de-duplication

            for row in rows:
                code = row.sutd_code
                # De-duplicate: only count each SUTD code once per uni-period
                if code in seen_codes:
                    continue
                seen_codes.add(code)

                if no_track:
                    # No Track mode — skip mandatory cores, everything else
                    # is a general hit.
                    if code in self._engine.mandatory_cores:
                        continue
                    name = self._engine.module_names.get(code, code)
                    hit = ModuleHit(
                        sutd_code=code,
                        sutd_name=name,
                        host_code=row.host_code,
                        host_title=row.host_title,
                        category="CSD_ELECTIVE",
                    )
                    general_hits.append(hit)
                else:
                    # Normal track mode — classify via TrackEngine
                    category = self._engine.classify(code, track_name)

                    if category == "not_relevant":
                        continue  # skip — doesn't help the student

                    # Look up human-readable name
                    name = self._engine.module_names.get(code, code)

                    hit = ModuleHit(
                        sutd_code=code,
                        sutd_name=name,
                        host_code=row.host_code,
                        host_title=row.host_title,
                        category=_normalize_category(category),
                    )

                    if category in ("track_core", "track_elective"):
                        track_hits.append(hit)
                    elif category == "general_csd":
                        # Map internal category label to what tests expect
                        general_hits.append(hit)

            # Total mappable modules (track + general)
            viability_count = len(track_hits) + len(general_hits)

            # Must-map gate — every must_map module must be in this bucket
            if profile.must_map_modules:
                if not profile.must_map_modules <= seen_codes:
                    continue

            # Viability gate
            if viability_count < VIABILITY_THRESHOLD:
                continue

            # Ideal flag — in no-track mode, ideal if total ≥ goal
            if no_track:
                is_ideal = viability_count >= profile.min_track_mods_goal
            else:
                is_ideal = len(track_hits) >= profile.min_track_mods_goal

            results.append(
                UniRecommendation(
                    university=uni,
                    track_hits=track_hits,
                    general_hits=general_hits,
                    is_ideal=is_ideal,
                    viability_count=viability_count,
                    period=period,
                )
            )

        # --- Sort: ideal DESC, then track_hits DESC, then viability DESC ---
        results.sort(
            key=lambda r: (
                r.is_ideal,               # True > False
                len(r.track_hits),         # more track hits = better
                r.viability_count,         # more total modules = better
            ),
            reverse=True,
        )

        return results


def _normalize_category(category: str) -> str:
    """Map internal category names to the output-facing labels.

    The TrackEngine returns "general_csd", but the tests expect "CSD_ELECTIVE"
    as the category label in ModuleHit.
    """
    if category == "general_csd":
        return "CSD_ELECTIVE"
    return category  # "track_core" and "track_elective" stay as-is
