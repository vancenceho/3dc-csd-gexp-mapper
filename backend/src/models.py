# =============================================================================
# src/models.py — Pure data structures for the GEXP Exchange Mapper
# =============================================================================
from __future__ import annotations

from dataclasses import dataclass, field
from typing import Dict, List, Optional, Set


@dataclass
class StudentProfile:
    """Represents a student's academic profile and exchange preferences.

    Attributes:
        taken_modules: Set of SUTD module codes already completed (e.g. {"50.001", "50.042"})
        target_track: The CSD specialisation track name (e.g. "Security")
        min_track_mods_goal: Minimum number of track-relevant modules the student
                             wants to clear during exchange
        preferred_period: "Fall", "Spring", or "" for both
        must_map_modules: Set of SUTD module codes the student *must* be able to
                          map at the exchange university.  Only universities that
                          offer ALL of these modules will be returned.
    """
    taken_modules: Set[str] = field(default_factory=set)
    target_track: str = ""
    min_track_mods_goal: int = 1
    preferred_period: str = ""  # "Fall", "Spring", or "" for both
    must_map_modules: Set[str] = field(default_factory=set)


@dataclass
class ModuleMapping:
    """One row from the GEXP Mapping sheet — a host course mapped to an SUTD code.

    Attributes:
        university: Partner university name
        host_code: The host university's course code
        host_title: The host university's course title
        sutd_code: Normalized SUTD course code (e.g. "50.042" or "CSD_ELECTIVE")
        sutd_title: SUTD course title
        period: Normalized exchange period ("Fall", "Spring", or "Fall/Spring")
        remarks: Any remarks from the mapping sheet
    """
    university: str
    host_code: str
    host_title: str
    sutd_code: str
    sutd_title: str = ""
    period: str = ""
    remarks: str = ""


@dataclass
class ModuleHit:
    """A single module match at a university, with classification info.

    Attributes:
        sutd_code: The SUTD module code
        sutd_name: Human-readable module name
        host_code: The host university's course code
        host_title: The host university's course title
        category: "track_core", "track_elective", or "general_csd"
    """
    sutd_code: str
    sutd_name: str
    host_code: str
    host_title: str
    category: str  # "track_core", "track_elective", "general_csd"


@dataclass
class UniRecommendation:
    """Aggregated recommendation for one university.

    Attributes:
        university: Partner university name
        track_hits: Modules that help fulfil track requirements (cores + electives)
        general_hits: Modules that are CSD electives (graduation credits, not track)
        is_ideal: True if track_hits count >= student's min_track_mods_goal
        viability_count: Total number of mappable modules (track + general)
        period: The exchange period this recommendation is for
    """
    university: str
    track_hits: List[ModuleHit] = field(default_factory=list)
    general_hits: List[ModuleHit] = field(default_factory=list)
    is_ideal: bool = False
    viability_count: int = 0
    period: str = ""
