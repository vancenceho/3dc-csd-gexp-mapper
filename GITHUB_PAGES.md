# GitHub Pages Deployment Instructions

## ✅ Static HTML Version Created

The GEXP Exchange Mapper now has a static HTML version (`index.html`) that works without a backend server!

### Features:

- ✅ Complete UI with all form controls
- ✅ Track selection and period filtering
- ✅ Taken modules and must-map modules checkboxes
- ✅ Mutual exclusion logic (taken ↔ must-map)
- ✅ Sample data with realistic university recommendations
- ✅ Responsive design matching the Flask app

### Deployment:

**GitHub Pages (Automatic)**

1. Push to `main` branch
2. GitHub Actions runs tests + deploys automatically
3. Live at: https://cyrahahaha.github.io/3dc-hackathon/

**Enable GitHub Pages:**

1. Go to repo Settings → Pages
2. Source: "GitHub Actions"
3. Done! No secrets needed.

### Local Testing:

```bash
# Start local server
python -m http.server 8080
# Visit: http://localhost:8080/index.html
```

### For Production with Real Data:

The static version uses sample data. For the full Flask app with Excel processing:

**Option 1: Render.com** (Easiest)

1. Go to [render.com](https://render.com)
2. Connect GitHub repo
3. Auto-deploys Flask app

**Option 2: Railway**

1. Go to [railway.app](https://railway.app)
2. Connect GitHub repo
3. Auto-deploys Flask app

**Option 3: Heroku** (Complex)

- See DEPLOYMENT.md for full instructions
- Requires API key setup

## 🚀 Ready to Deploy!

The static version provides a great demo and the GitHub Actions workflow is now simplified and reliable!
