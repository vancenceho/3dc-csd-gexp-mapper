# =============================================================================
# app.py — Simple Flask frontend for the GEXP Exchange Mapper
# =============================================================================
"""
Run with:  python app.py
Then open: http://localhost:5000
"""
from pathlib import Path

from flask import Flask, jsonify, render_template, request

from src.data_loader import load_mapping_data
from src.models import StudentProfile
from src.recommender import Recommender
from src.track_engine import TrackEngine

# ---------------------------------------------------------------------------
# Bootstrap
# ---------------------------------------------------------------------------

ROOT = Path(__file__).resolve().parent
EXCEL = ROOT / "GEXP Reference course list (CSD).xlsx"
KB = ROOT / "sutd_tracks.json"

app = Flask(__name__, template_folder="templates")

# Load once at startup — these are read-only and shared across requests
print("Loading track engine…")
engine = TrackEngine(str(KB))
recommender = Recommender(engine)

print("Loading Excel mappings…")
mappings = load_mapping_data(str(EXCEL), str(KB))
print(f"  → {len(mappings)} mappings from {len({m.university for m in mappings})} universities")

# Pre-compute module list for the "taken modules" checkboxes
all_module_names = engine.module_names  # code → name
# Exclude CSD_ELECTIVE and mandatory cores from the checklist
checklist_modules = {
    code: name
    for code, name in sorted(all_module_names.items())
    if code not in engine.mandatory_cores and code != "CSD_ELECTIVE"
}

# Mandatory cores dict for display in the UI (pre-checked, disabled)
mandatory_core_modules = {
    code: all_module_names[code]
    for code in sorted(engine.mandatory_cores)
}

# ---------------------------------------------------------------------------
# Routes
# ---------------------------------------------------------------------------

@app.after_request
def add_cors_headers(response):
    """Allow browser frontends (e.g. Flutter web) to call the API."""
    response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
    return response


@app.route("/")
def index():
    """Render the main form."""
    return render_template(
        "index.html",
        tracks=engine.track_names(),
        modules=checklist_modules,
        mandatory_cores=mandatory_core_modules,
    )


@app.route("/api/meta", methods=["GET"])
def api_meta():
    """
    JSON metadata for frontends:

    - available tracks
    - elective modules (code → name)
    - mandatory core modules (code → name)
    """
    return jsonify(
        {
            "tracks": engine.track_names(),
            "modules": checklist_modules,
            "mandatory_cores": mandatory_core_modules,
        }
    )


@app.route("/recommend", methods=["POST"])
def recommend():
    """Accept form data, run the recommender, return JSON results."""
    data = request.get_json(silent=True) or request.form

    track = data.get("track", "")  # empty string = "No Track"
    period = data.get("period", "")
    goal = int(data.get("goal", 1))
    taken_raw = data.getlist("taken") if hasattr(data, "getlist") else data.get("taken", [])
    if isinstance(taken_raw, str):
        taken_raw = [t.strip() for t in taken_raw.split(",") if t.strip()]

    must_map_raw = data.getlist("must_map") if hasattr(data, "getlist") else data.get("must_map", [])
    if isinstance(must_map_raw, str):
        must_map_raw = [m.strip() for m in must_map_raw.split(",") if m.strip()]

    # Mandatory cores (50.001–50.005) are always taken by Term 6
    taken_set = set(taken_raw) | engine.mandatory_cores

    profile = StudentProfile(
        taken_modules=taken_set,
        target_track=track,
        min_track_mods_goal=goal,
        preferred_period=period,
        must_map_modules=set(must_map_raw),
    )

    results = recommender.recommend(mappings, profile)

    # Serialise to plain dicts for JSON
    payload = []
    for r in results:
        payload.append({
            "university": r.university,
            "period": r.period,
            "is_ideal": r.is_ideal,
            "viability_count": r.viability_count,
            "track_hits": [
                {
                    "sutd_code": h.sutd_code,
                    "sutd_name": h.sutd_name,
                    "host_code": h.host_code,
                    "host_title": h.host_title,
                    "category": h.category,
                }
                for h in r.track_hits
            ],
            "general_hits": [
                {
                    "sutd_code": h.sutd_code,
                    "sutd_name": h.sutd_name,
                    "host_code": h.host_code,
                    "host_title": h.host_title,
                    "category": h.category,
                }
                for h in r.general_hits
            ],
        })

    return jsonify({"count": len(payload), "results": payload})


@app.route("/api/recommend", methods=["POST", "OPTIONS"])
def api_recommend():
    """
    CORS-friendly JSON API endpoint for frontend clients (e.g. Flutter web).

    It reuses the core logic in ``recommend`` so behaviour stays identical.
    """
    if request.method == "OPTIONS":
        # Allow CORS preflight checks from browsers
        return ("", 204)

    return recommend()


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    import os
    port = int(os.environ.get("PORT", 5000))
    debug = os.environ.get("FLASK_ENV", "development") == "development"
    app.run(debug=debug, host="0.0.0.0", port=port)
