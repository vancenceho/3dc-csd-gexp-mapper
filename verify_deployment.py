#!/usr/bin/env python3
"""
Pre-deployment verification script.
Run this to ensure the app is ready for deployment.
"""

import sys
import subprocess
from pathlib import Path

def run_command(cmd, description):
    """Run a command and check if it succeeds."""
    print(f"✓ {description}...")
    try:
        result = subprocess.run(cmd, shell=True, check=True, capture_output=True, text=True)
        return True
    except subprocess.CalledProcessError as e:
        print(f"✗ {description} failed:")
        print(f"  Command: {cmd}")
        print(f"  Error: {e.stderr}")
        return False

def main():
    print("🚀 Pre-deployment verification for GEXP Exchange Mapper")
    print("=" * 60)
    
    # Check if we're in the right directory
    if not Path("app.py").exists():
        print("✗ Error: app.py not found. Run this from the project root.")
        sys.exit(1)
    
    # Check Python version
    version = sys.version_info
    if version.major != 3 or version.minor < 11:
        print(f"✗ Python {version.major}.{version.minor} detected. Need Python 3.11+")
        sys.exit(1)
    print(f"✓ Python {version.major}.{version.minor}.{version.micro} ✓")
    
    # Test imports
    try:
        import flask, pandas, openpyxl
        print(f"✓ Dependencies: flask={flask.__version__}, pandas={pandas.__version__}, openpyxl={openpyxl.__version__}")
    except ImportError as e:
        print(f"✗ Import error: {e}")
        sys.exit(1)
    
    # Test app import
    try:
        from app import app
        print("✓ Flask app imports successfully")
    except Exception as e:
        print(f"✗ App import failed: {e}")
        sys.exit(1)
    
    # Run tests
    tests_passed = run_command("python -m pytest tests/ --tb=short -q", "Running test suite")
    
    if not tests_passed:
        sys.exit(1)
    
    print("\n🎉 All checks passed! Ready for deployment.")
    print("\nNext steps:")
    print("1. Push to main branch to trigger GitHub Actions")
    print("2. Set up secrets in GitHub repo settings:")
    print("   - HEROKU_API_KEY (get from Heroku dashboard)")
    print("   - HEROKU_EMAIL (your Heroku account email)")
    print("3. Monitor deployment at: https://github.com/CYRAHAHAHA/3dc-hackathon/actions")

if __name__ == "__main__":
    main()