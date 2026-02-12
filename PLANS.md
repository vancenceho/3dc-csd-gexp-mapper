# SUTD GEXP Exchange Mapper — TDD Build Plan

> Source of truth: `GEXP Reference course list (CSD).xlsx` + `sutd_tracks.json`
> Updated: 2026-02-12 from https://www.sutd.edu.sg/istd/education/undergraduate/specialisation-tracks/

---

## Architecture

```
src/
  models.py          # Dataclasses: StudentProfile, ModuleMapping, UniRecommendation
  data_loader.py     # Excel → clean list[ModuleMapping]. Normalization, exclusion sheets
  track_engine.py    # Track requirement logic: classify codes, compute remaining needs
  recommender.py     # Pipeline: filter → categorize → rank → output

tests/
  test_models.py          # Phase 1 tests
  test_data_loader.py     # Phase 2 tests
  test_track_engine.py    # Phase 3 tests
  test_recommender.py     # Phase 4 tests
  test_integration.py     # Phase 5 tests (real Excel)
```

---

## Phase 1 — Models (`src/models.py`)

**Test file:** `tests/test_models.py`

Defines pure data structures with no logic:

| Class               | Fields                                                                                  | Purpose                    |
| ------------------- | --------------------------------------------------------------------------------------- | -------------------------- |
| `StudentProfile`    | `taken_modules`, `target_track`, `min_track_mods_goal`, `preferred_period`              | Student's input            |
| `ModuleMapping`     | `university`, `host_code`, `host_title`, `sutd_code`, `sutd_title`, `period`, `remarks` | One row from Mapping sheet |
| `UniRecommendation` | `university`, `track_hits`, `general_hits`, `is_ideal`, `viability_count`, `period`     | Output per university      |

### Tests (Phase 1)

- Construction with valid data
- Default values
- Frozen/immutable where appropriate
- Set operations on taken_modules

---

## Phase 2 — Data Loader (`src/data_loader.py`)

**Test file:** `tests/test_data_loader.py`

Responsibilities:

1. Auto-detect header row in Excel sheet (rows 0-7 are disclaimers, row 8 is headers)
2. Normalize SUTD codes:
   - Float `50.02` → `"50.020"` (3 decimal places)
   - `"50.XXX"`, `" 50.XXX"`, `"50.XXX\t"` → `"CSD_ELECTIVE"`
   - `"CSD_ELECTIVE"` stays as-is
   - Strip whitespace from all string codes
3. Normalize periods:
   - Strip whitespace: `" Spring"` → `"Spring"`
   - Title-case: `"fall"` → `"Fall"`
   - `"Fall/Spring"`, `"Spring/Fall"`, `"Fall/ Spring"` → `"Fall/Spring"` (canonical)
   - `"Not offered"` → dropped
4. Collect exclusion triples from Obsolete/Rejected/Pending/Insufficient Info sheets
5. Remove excluded rows from Mapping data
6. Drop rows with missing university or SUTD code

### Tests (Phase 2)

- `test_normalize_sutd_code_float` — 50.02 → "50.020"
- `test_normalize_sutd_code_string` — "50.042" stays "50.042"
- `test_normalize_sutd_code_xxx_variants` — all XXX forms → "CSD_ELECTIVE"
- `test_normalize_sutd_code_whitespace` — " 50.042 " → "50.042"
- `test_normalize_sutd_code_nan` — NaN → None
- `test_normalize_period_strip` — " Spring" → "Spring"
- `test_normalize_period_case` — "fall" → "Fall"
- `test_normalize_period_slash_variants` — all slash forms → "Fall/Spring"
- `test_normalize_period_not_offered` — "Not offered" → None (dropped)
- `test_drop_rows_missing_university`
- `test_drop_rows_missing_sutd_code`
- `test_header_detection_from_real_excel` — integration with actual file
- `test_exclusion_filtering` — rows in Obsolete sheet are removed

---

## Phase 3 — Track Engine (`src/track_engine.py`)

**Test file:** `tests/test_track_engine.py`

Responsibilities:

1. Load track definitions from `sutd_tracks.json`
2. Handle OR-choice cores: `["50.007", "40.319"]` means either satisfies that slot
3. Classify any SUTD code as: `track_core`, `track_elective`, `general_csd`, `not_relevant`
   - A code is a `track_elective` if it's in the explicit cross-pillar list OR is any ISTD elective (50.xxx) that is NOT a core for this track
   - `CSD_ELECTIVE` is always `general_csd`
4. Compute remaining track needs given taken modules:
   - How many core slots still unfilled (out of 3, need 2)
   - How many track electives still needed (need 4)

### Tests (Phase 3)

- `test_classify_track_core` — 50.042 in Security → track_core
- `test_classify_track_core_or_choice` — 50.007 in AI → track_core (OR with 40.319)
- `test_classify_track_core_or_choice_alt` — 40.319 in AI → track_core
- `test_classify_track_elective_istd` — 50.033 in Security → track_elective (any 50.xxx)
- `test_classify_track_elective_cross_pillar` — 01.116 in Security → track_elective
- `test_classify_csd_elective` — CSD_ELECTIVE in any track → general_csd
- `test_classify_not_relevant` — 40.242 in Security → not_relevant
- `test_classify_mandatory_core` — 50.001 → not_relevant (already mandatory, not track)
- `test_core_not_counted_as_elective` — 50.042 in Security is core, NOT elective
- `test_remaining_needs_fresh_student` — 0 taken → need 2 cores + 4 electives
- `test_remaining_needs_partial` — taken 1 core + 2 electives → need 1 core + 2 electives
- `test_remaining_needs_or_core_satisfied` — taken 50.007 satisfies AI core slot [50.007, 40.319]
- `test_remaining_needs_fully_done` — all done → need 0, 0
- `test_all_tracks_have_3_core_slots` — validate JSON structure
- `test_all_tracks_exist` — 7 tracks
- `test_invalid_track_name` — raises ValueError

---

## Phase 4 — Recommender (`src/recommender.py`)

**Test file:** `tests/test_recommender.py`

Responsibilities:

1. Filter mappings by preferred period (row-level):
   - `"Fall"` matches `"Fall"` and `"Fall/Spring"`
   - `"Spring"` matches `"Spring"` and `"Fall/Spring"`
2. Exclude already-taken modules
3. Exclude modules not in `master_module_names` (unrecognized codes)
4. Group by university → for each uni, use TrackEngine to categorize hits
5. Viability gate: discard universities with < 2 total mappable modules
6. Ideal flag: `len(track_hits) >= min_track_mods_goal`
7. Sort: ideal DESC → track_hits count DESC → total count DESC
8. Support both-periods mode (preferred_period = "" → show Fall and Spring results)

### Tests (Phase 4)

- `test_period_filter_fall_matches_fall_spring` — Fall/Spring rows included for Fall preference
- `test_period_filter_spring_excludes_fall_only` — Fall-only rows excluded for Spring
- `test_taken_modules_excluded` — already-done modules not counted
- `test_viability_gate_rejects_under_2` — uni with 1 match excluded
- `test_viability_gate_accepts_2` — uni with exactly 2 matches included
- `test_track_hits_vs_general_hits_categorization` — core/elective → track_hits, CSD_ELECTIVE → general
- `test_ideal_flag_true` — enough track hits → ideal
- `test_ideal_flag_false` — not enough track hits → not ideal
- `test_sorting_ideal_first` — ideal unis before non-ideal
- `test_sorting_by_track_hits_within_ideal` — more track hits ranked higher
- `test_module_names_populated` — each hit has human-readable name
- `test_unrecognized_codes_excluded` — codes not in master list dropped
- `test_duplicate_mappings_same_uni` — same SUTD code mapped twice → counted once
- `test_both_periods_mode` — empty preferred_period → results from both periods
- `test_empty_data_returns_empty` — no mappings → no results
- `test_security_track_real_scenario` — Security student, taken 50.042, Spring → expected unis
- `test_ai_track_or_core_counted` — 50.007 OR 40.319 both recognized as core hit

---

## Phase 5 — Integration Tests (`tests/test_integration.py`)

**Test file:** `tests/test_integration.py`

End-to-end tests using real Excel data:

- `test_load_real_excel_has_universities` — at least 80 universities loaded
- `test_load_real_excel_has_mappings` — at least 1000 mapping rows
- `test_exclusion_removes_obsolete` — Aalto CS-E4340 (Obsolete) not in clean data
- `test_full_pipeline_security_spring` — Security track, Spring → non-empty ranked results
- `test_full_pipeline_ai_fall` — AI track, Fall → non-empty ranked results
- `test_all_result_codes_are_recognized` — every SUTD code in results is in master_module_names
- `test_viability_minimum_enforced` — all results have >= 2 modules

---

## Phase 6 — Flask API (future, after core logic is solid)

- `GET /` → form
- `POST /recommend` → JSON results
- Simple HTML frontend

---

## Key Design Decisions

1. **Track cores use OR-groups**: `[["50.007", "40.319"], ["50.039"], ["50.021"]]` — each inner list is one "slot", any code in the list satisfies it
2. **Track electives = explicit cross-pillar list + any ISTD (50.xxx) elective** (excluding cores for that track)
3. **Core courses are NOT counted as track electives** (per SUTD website)
4. **CSD_ELECTIVE is always "general"** — it counts toward graduation credits but NOT toward track requirements
5. **No Country column** — the Excel doesn't have one
6. **Read Excel directly** — no CSV caching; the file is small (~1600 rows)
