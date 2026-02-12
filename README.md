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
```

## Deployment

### Automatic deployment via GitHub Actions

Push to `master` branch triggers:

1. Run full test suite (170 tests)
2. Deploy to Heroku (if tests pass)

### Manual deployment options

**Heroku:**

```bash
heroku create gexp-exchange-mapper
git push heroku master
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
