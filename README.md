# GEXP Exchange Mapper

A web application for SUTD CSD students to find partner universities for Term 6 exchange programs.

## Features

- **Track-based recommendations**: Filter by CSD specialization tracks (AI, Security, IoT, etc.)
- **Period-aware filtering**: Separate Fall/Spring recommendations
- **Must-map modules**: Only show universities that offer specific required modules
- **Viability scoring**: Universities ranked by number of mappable modules
- **No-track mode**: For students who haven't chosen a specialization

## Development

### Setup

```bash
python -m venv .venv
.venv\Scripts\activate  # Windows
pip install -r requirements.txt
```

### Run locally

```bash
python app.py
```

Visit http://localhost:5000

### Run tests

```bash
pytest tests/ -v
# Or run pre-deployment verification:
python verify_deployment.py
```

## Deployment

### Pre-deployment verification

Before pushing to main, verify everything works locally:

```bash
python verify_deployment.py
```

### Automatic deployment via GitHub Actions

Push to `main` branch triggers:

1. Run full test suite (170 tests)
2. Deploy to Heroku (with fallback methods if primary fails)

**Setup GitHub Secrets (Settings → Secrets and variables → Actions):**

- `HEROKU_API_KEY`: Get from [Heroku Dashboard](https://dashboard.heroku.com/account) → Account Settings → API Key
- `HEROKU_EMAIL`: Your Heroku account email

**Alternative deployment platforms:**

- **Render**: Connect GitHub repo at [render.com](https://render.com) - auto-deploys on push (easiest)
- **Railway**: Set `RAILWAY_TOKEN` secret and uncomment Railway section in workflow
- **Heroku**: Uses current GitHub Actions setup with dual fallback methods

### Manual deployment options

**Heroku:**

```bash
heroku create gexp-exchange-mapper
git push heroku main
```

**Railway:**

```bash
railway login
railway init
railway up
```

### Environment Variables

For production deployment, set:

- `FLASK_ENV=production`
- `PORT` (auto-set by most platforms)

## Data Sources

- `GEXP Reference course list (CSD).xlsx`: 1639 mappings across 72 universities
- `sutd_tracks.json`: Track definitions and module classifications

## Architecture

- **Backend**: Flask + pandas for Excel processing
- **Frontend**: Vanilla HTML/CSS/JS (no framework dependencies)
- **Testing**: pytest with 170 comprehensive tests
- **CI/CD**: GitHub Actions
