#!/usr/bin/env python3
"""
One-time script: read the GEXP Excel file and emit a JSON array
that can be embedded as a Dart constant.

Usage:
    python scripts/export_mappings.py

Output:
    frontend/lib/data/mappings_generated.json
"""
import json
import sys
from pathlib import Path

# Add project root to path so we can import src.*
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from src.data_loader import load_mapping_data

EXCEL = ROOT / "GEXP Reference course list (CSD).xlsx"
KB = ROOT / "sutd_tracks.json"
OUT = ROOT / "frontend" / "lib" / "data" / "mappings_generated.json"


def main():
    mappings = load_mapping_data(str(EXCEL), str(KB))
    rows = []
    for m in mappings:
        rows.append({
            "university": m.university,
            "host_code": m.host_code,
            "host_title": m.host_title,
            "sutd_code": m.sutd_code,
            "sutd_title": m.sutd_title,
            "period": m.period,
            "remarks": m.remarks,
        })

    OUT.parent.mkdir(parents=True, exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(rows, f, indent=2, ensure_ascii=False)

    print(f"Exported {len(rows)} mappings → {OUT}")


if __name__ == "__main__":
    main()
