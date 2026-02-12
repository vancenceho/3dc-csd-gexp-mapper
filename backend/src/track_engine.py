# =============================================================================
# src/track_engine.py — Track requirement logic: classify, remaining needs
# =============================================================================
"""
Loads CSD specialisation track definitions from sutd_tracks.json and provides:

1. classify(code, track_name) → category string
   Determines whether a module is a track_core, track_elective, general_csd,
   or not_relevant for a given specialisation track.

2. remaining_needs(track_name, taken_modules) → (cores_needed, electives_needed)
   Computes how many core slots and elective slots are still unfilled.

Key design rules (from https://www.sutd.edu.sg/istd/education/undergraduate/specialisation-tracks/):
- Track completion = 2 out of 3 core subjects + 4 track electives
- Core courses are NOT recognised as track electives
- Any ISTD elective (50.xxx) not used as a core counts as a track elective
- Certain cross-pillar courses (01.xxx, 30.xxx, 40.xxx, 60.xxx) are listed
  as track electives for specific tracks
- CSD_ELECTIVE is always "general_csd" — it does NOT count toward track requirements
- Mandatory cores (50.001–50.005) are NOT counted as track-relevant
"""
from __future__ import annotations

import json
from pathlib import Path
from typing import Dict, List, Set, Tuple


class TrackEngine:
    """Classifies modules and computes track completion status.

    Attributes:
        _data: The raw parsed JSON data from sutd_tracks.json.
        _module_names: Map of SUTD code → human-readable name.
        _mandatory_cores: Set of mandatory CSD core codes (50.001–50.005).
    """

    def __init__(self, kb_path: str):
        """Load track knowledge-base from JSON file.

        Args:
            kb_path: Absolute path to sutd_tracks.json.
        """
        with open(kb_path, "r", encoding="utf-8") as f:
            self._data = json.load(f)

        self._module_names: Dict[str, str] = self._data.get("master_module_names", {})
        self._mandatory_cores: Set[str] = set(self._data.get("mandatory_cores", []))
        self._tracks: Dict = self._data.get("tracks", {})

    # ------------------------------------------------------------------
    # Public properties
    # ------------------------------------------------------------------

    @property
    def mandatory_cores(self) -> Set[str]:
        """Return the set of mandatory CSD core codes (e.g. 50.001–50.005)."""
        return set(self._mandatory_cores)

    @property
    def module_names(self) -> Dict[str, str]:
        """Return the master module names dictionary."""
        return dict(self._module_names)

    # ------------------------------------------------------------------
    # Public methods
    # ------------------------------------------------------------------

    def track_names(self) -> List[str]:
        """Return a list of all available track names."""
        return list(self._tracks.keys())

    def get_core_slots(self, track_name: str) -> List[List[str]]:
        """Return the OR-group core slots for a track.

        Each inner list is one "slot". Any code in the inner list satisfies that slot.
        For example: [["50.007", "40.319"], ["50.039"], ["50.021"]]

        Args:
            track_name: Exact track name (e.g. "Artificial Intelligence").

        Returns:
            List of OR-group lists.

        Raises:
            ValueError: If track_name is not recognised.
        """
        self._validate_track(track_name)
        return self._tracks[track_name]["track_cores"]

    def classify(self, code: str, track_name: str) -> str:
        """Classify a module code for a given track.

        Args:
            code: Normalised SUTD module code (e.g. "50.042" or "CSD_ELECTIVE").
            track_name: The specialisation track name.

        Returns:
            One of: "track_core", "track_elective", "general_csd", "not_relevant".

        Raises:
            ValueError: If track_name is not recognised.
        """
        self._validate_track(track_name)

        # CSD_ELECTIVE is always general — it's a graduation credit, not track
        if code == "CSD_ELECTIVE":
            return "general_csd"

        # Mandatory CSD cores (50.001–50.005) are not track-relevant
        if code in self._mandatory_cores:
            return "not_relevant"

        track = self._tracks[track_name]
        core_slots: List[List[str]] = track["track_cores"]
        listed_electives: List[str] = track.get("track_electives", [])

        # --- Check if code is a track core (in any OR-group slot) ---
        all_core_codes = set()
        for slot in core_slots:
            all_core_codes.update(slot)

        if code in all_core_codes:
            return "track_core"

        # --- Check if code is a track elective ---
        # A code is a track elective if:
        #   (a) It's in the explicit cross-pillar elective list, OR
        #   (b) It's any ISTD elective (50.xxx) that is NOT a core for this track
        #       and NOT a mandatory core
        if code in listed_electives:
            return "track_elective"

        if self._is_istd_elective(code, all_core_codes):
            return "track_elective"

        # Not relevant for this track
        return "not_relevant"

    def remaining_needs(
        self,
        track_name: str,
        taken_modules: Set[str],
    ) -> Tuple[int, int]:
        """Compute how many core slots and elective slots are still unfilled.

        Args:
            track_name: The specialisation track name.
            taken_modules: Set of SUTD codes the student has already completed.

        Returns:
            (cores_needed, electives_needed) — both integers ≥ 0.

        Rules:
            - Track requires 2 cores (out of 3 slots) and 4 track electives.
            - A core slot is "filled" if the student has taken ANY code in the OR-group.
            - Taking both options in an OR-group only fills ONE slot.
            - A track elective is any module classified as "track_elective" for this track.
            - CSD_ELECTIVE does NOT fill an elective slot.
            - Mandatory cores do NOT fill any slot.
        """
        self._validate_track(track_name)
        required_cores = self._data.get("track_completion_rule", {}).get("required_cores", 2)
        required_electives = self._data.get("track_completion_rule", {}).get("required_electives", 4)

        track = self._tracks[track_name]
        core_slots: List[List[str]] = track["track_cores"]

        # Count how many core SLOTS are satisfied
        slots_filled = 0
        for slot in core_slots:
            # If the student has taken ANY code in this OR-group, the slot is filled
            if any(code in taken_modules for code in slot):
                slots_filled += 1

        cores_needed = max(0, required_cores - slots_filled)

        # Count track electives taken
        # Gather all core codes (so we can exclude them — cores are NOT electives)
        all_core_codes = set()
        for slot in core_slots:
            all_core_codes.update(slot)

        listed_electives = set(track.get("track_electives", []))
        electives_filled = 0
        for code in taken_modules:
            if code in all_core_codes:
                continue  # cores don't count as electives
            if code in self._mandatory_cores:
                continue  # mandatory cores don't count
            if code == "CSD_ELECTIVE":
                continue  # general elective, not track
            # Check if it qualifies as a track elective
            if code in listed_electives or self._is_istd_elective(code, all_core_codes):
                electives_filled += 1

        electives_needed = max(0, required_electives - electives_filled)

        return (cores_needed, electives_needed)

    # ------------------------------------------------------------------
    # Private helpers
    # ------------------------------------------------------------------

    def _validate_track(self, track_name: str) -> None:
        """Raise ValueError if track_name is not a recognised track."""
        if track_name not in self._tracks:
            raise ValueError(
                f"Unknown track: '{track_name}'. "
                f"Available: {list(self._tracks.keys())}"
            )

    def _is_istd_elective(self, code: str, core_codes_for_track: Set[str]) -> bool:
        """Check if a code is an ISTD elective (50.xxx, not a core, not mandatory).

        Any 50.xxx module that is:
          - NOT a core for the current track
          - NOT a mandatory CSD core (50.001–50.005)
        counts as a track elective.
        """
        if not code.startswith("50."):
            return False
        if code in core_codes_for_track:
            return False
        if code in self._mandatory_cores:
            return False
        return True
