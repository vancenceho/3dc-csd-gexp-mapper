PYTHON ?= python3
BACKEND_URL ?= http://localhost:5001/api/meta
# Default local frontend URL (adjust if you use another port)
FRONTEND_URL ?= http://localhost:8080/

.PHONY: help backend-install backend-test deploy-frontend verify deploy-backend build

help:
	@echo "Available targets:"
	@echo "  backend-install    Install backend dependencies"
	@echo "  backend-test       Run backend pytest suite"
	@echo "  deploy-backend     Install deps, run tests, then start backend (python3 app.py)"
	@echo "  deploy-frontend    Build Flutter web frontend (release)"
	@echo "  build              Run backend install+tests, then deploy-frontend"
	@echo "  verify             Ping backend and frontend health URLs"

backend-install:
	cd backend && $(PYTHON) -m pip install --upgrade pip && $(PYTHON) -m pip install -r requirements.txt

backend-test:
	cd backend && $(PYTHON) -m pytest tests/ --tb=short -q

deploy-backend: backend-install backend-test
	cd backend && PORT=5001 $(PYTHON) app.py
	@echo ""
	@echo "Backend is running (default PORT=5001)."
	@echo "Next steps:"
	@echo "  - In another terminal: make deploy-frontend"
	@echo "  - Then open the Flutter web app in your browser."

deploy-frontend:
	@echo "Checking that backend is running at $(BACKEND_URL)..."
	@if curl -sSf "$(BACKEND_URL)" >/dev/null 2>&1; then \
		echo "✓ Backend is up. Starting Flutter web dev server..."; \
		cd frontend && flutter pub get && flutter run -d chrome; \
	else \
		echo "✗ Backend not reachable at $(BACKEND_URL)."; \
		echo "  Please run 'make deploy-backend' in another terminal first."; \
		exit 1; \
	fi

build: backend-install backend-test deploy-frontend
	@echo ""
	@echo "🎉 build: backend checks passed and frontend dev server started."

verify:
	@echo "Pinging LOCAL backend at $(BACKEND_URL)..."
	@if curl -sSf "$(BACKEND_URL)" >/dev/null 2>&1; then \
		echo "✓ Backend is reachable"; \
	else \
		echo "✗ Backend not reachable at $(BACKEND_URL)"; \
		exit 1; \
	fi
	@echo ""
	@echo "Pinging LOCAL frontend at $(FRONTEND_URL)..."
	@if curl -sSf "$(FRONTEND_URL)" >/dev/null 2>&1; then \
		echo "✓ Frontend is reachable"; \
	else \
		echo "✗ Frontend not reachable at $(FRONTEND_URL)"; \
		exit 1; \
	fi
	@echo ""
	@echo "🎉 verify: both LOCAL backend and frontend responded successfully."