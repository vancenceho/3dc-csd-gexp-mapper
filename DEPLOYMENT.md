# Deployment Troubleshooting Guide

## GitHub Actions Deployment Issues

### 1. "heroku: not found" Error

**Problem**: Heroku CLI not available in runner
**Solution**: The workflow now has 2 fallback methods:

- Method 1: Uses `akhileshns/heroku-deploy` action
- Method 2: Manually installs Heroku CLI if method 1 fails

### 2. Missing Secrets

**Problem**: `HEROKU_API_KEY` or `HEROKU_EMAIL` not set
**Solution**:

1. Go to GitHub repo → Settings → Secrets and variables → Actions
2. Add `HEROKU_API_KEY` (from Heroku dashboard → Account settings)
3. Add `HEROKU_EMAIL` (your Heroku login email)

### 3. App Already Exists

**Problem**: `gexp-exchange-mapper` app name taken
**Solution**: Change app name in `.github/workflows/deploy.yml`:

```yaml
heroku_app_name: "your-unique-app-name"
```

### 4. Pandas Compatibility Issues

**Problem**: pandas version conflicts with Python 3.12
**Solution**: Already fixed in `requirements.txt` with `pandas>=2.1.0`

## Alternative Deployment Options

### Option 1: Render (Recommended - Easiest)

1. Go to [render.com](https://render.com)
2. Connect your GitHub account
3. Select this repository
4. Choose "Web Service"
5. Settings:
   - Build Command: `pip install -r requirements.txt`
   - Start Command: `gunicorn app:app`
   - Python Version: 3.12.x
6. Deploy automatically on every push to main

### Option 2: Railway

1. Go to [railway.app](https://railway.app)
2. Connect GitHub account
3. Deploy from repository
4. Railway auto-detects Python and requirements.txt

### Option 3: Manual Heroku (if GitHub Actions fails)

```bash
# Install Heroku CLI locally
npm install -g heroku

# Login and deploy
heroku login
heroku create your-app-name
git push heroku main
```

## Local Development Issues

### "Module not found" errors

```bash
# Recreate virtual environment
rm -rf .venv
python -m venv .venv
.venv\Scripts\activate  # Windows
pip install -r requirements.txt
```

### Excel file not found

- Ensure `GEXP Reference course list (CSD).xlsx` is in project root
- Check file permissions

### Port already in use

```bash
# Kill process on port 5000
lsof -ti:5000 | xargs kill -9  # macOS/Linux
netstat -ano | findstr :5000   # Windows
```

## Verification Steps

Always run before deployment:

```bash
python verify_deployment.py
```

This checks:

- Python version compatibility
- All dependencies installed
- App imports successfully
- All 170 tests pass
