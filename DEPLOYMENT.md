# Deployment & CI/CD

This project uses **GitHub Actions** to test the backend and deploy the **Flutter web frontend** to **GitHub Pages**. The backend is designed to be deployed separately to any Python‑friendly hosting provider.

## GitHub Actions workflow

The workflow is defined in `.github/workflows/deploy.yml` and consists of two jobs: `test` and `deploy`.

### 1. `test` job (runs on push/PR to `main`)

- Runs on `ubuntu-latest`
- Sets up **Python 3.12**
- Installs backend dependencies:

  ```bash
  cd backend
  python -m pip install --upgrade pip
  pip install -r requirements.txt
  ```

- Executes the backend test suite:

  ```bash
  cd backend
  python -m pytest tests/ --tb=short -v
  ```

If this job fails, the `deploy` job will not run.

### 2. `deploy` job (runs only on push to `main`)

Triggered when:

- The `test` job succeeds, **and**
- The event is a **push** to the `main` branch.

Steps:

1. Check out the repository
2. Set up Flutter (stable channel) via `subosito/flutter-action@v2`
3. Build the Flutter web frontend from the `frontend/` directory:

   ```bash
   cd frontend
   flutter pub get
   flutter build web --release --base-href "/${GITHUB_REPOSITORY#*/}/"
   ```

4. Configure GitHub Pages
5. Upload `frontend/build/web` as an artifact
6. Deploy the artifact to GitHub Pages using `actions/deploy-pages@v4`

The `--base-href` flag ensures the app works when served under `/\<repo-name\>/` on GitHub Pages.

## Setting up GitHub Pages

To ensure deployments succeed and are visible:

1. Go to your GitHub repository
2. Open **Settings → Pages**
3. Set **Source** to **GitHub Actions**
4. Save the changes

After a successful `deploy` job, GitHub Pages will host the built Flutter web app at:

- `https://<github-username>.github.io/<repo-name>/`

The exact URL is shown on the **Pages** settings screen.

## Local verification before pushing

Before pushing changes to `main`, you can verify things locally using the `Makefile` from the project root.

### 1. Install backend dependencies and run tests

```bash
make backend-install
make backend-test
```

### 2. Run backend and frontend locally

Terminal 1:

```bash
make deploy-backend    # Starts Flask backend on PORT=5001
```

Terminal 2:

```bash
make deploy-frontend   # Ensures backend is up, then runs Flutter web in Chrome
```

### 3. Verify both services are reachable

With both backend and frontend running:

```bash
make verify
```

By default this pings:

- `BACKEND_URL` (default `http://localhost:5001/api/meta`)
- `FRONTEND_URL` (default `http://localhost:8080/`)

If Flutter is serving on a different port, or your backend port differs, override these:

```bash
BACKEND_URL=http://localhost:5001/api/meta \
FRONTEND_URL=http://localhost:12345/ \
make verify
```

## Common deployment issues

### GitHub Pages 404 or blank page

- Confirm **Settings → Pages → Source** is set to **GitHub Actions**
- Make sure the `deploy` job completed successfully in **Actions**
- The app must be accessed at `https://<github-username>.github.io/<repo-name>/` (not at the root domain without the repo name)

### Flutter build failures in CI

- Check the `deploy` job logs in GitHub Actions
- Ensure any new Flutter/Dart dependencies are added correctly to `pubspec.yaml`
- Verify the project builds locally with:

  ```bash
  cd frontend
  flutter pub get
  flutter build web --release
  ```

### Backend not reachable from frontend

- Make sure the backend is running and reachable at the URL the frontend expects
- When hosting the backend separately (Render/Railway/etc.), update the frontend configuration to point to the deployed backend URL rather than `localhost`

## Backend hosting (outside GitHub Pages)

GitHub Pages only serves the **static Flutter frontend**. To deploy the backend:

- Use any platform that supports Python web apps (e.g. Render, Railway, Fly.io, etc.)
- Configure it to:
  - Install dependencies from `backend/requirements.txt`
  - Run the app with something like `gunicorn app:app` (from the `backend/` directory)
  - Provide a `PORT` environment variable (most platforms do this automatically)

Once deployed, update the frontend’s API base URL to point at the hosted backend.
