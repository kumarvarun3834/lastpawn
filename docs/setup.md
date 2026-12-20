# LastPawn Backend Hosting Setup (Fly.io, Railway, Render)

Step-by-step setup, deployment, redeploy, and troubleshooting guide for the **LastPawn** Flask + Socket.IO + Stockfish backend (`backend/`).

> **Note:** Hugging Face Spaces (`cpu-basic`) no longer permits Docker Spaces on free accounts (`limit=0` / `402 Payment Required`). Hosting uses a **3-tier failover chain** with an on-device Dart fallback for bot moves.

---

## 1. Architecture & Failover Overview

| Tier | Provider | Status | HTTP URL | WebSocket URL | Build-Time Override |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Primary** | Fly.io (`lastpawn-api`) | Live | `https://lastpawn-api.fly.dev` | `wss://lastpawn-api.fly.dev` | `--dart-define=FLY_BACKEND_URL=...` |
| **Secondary** | Railway (`authentic-determination` / `lastpawn-api`) | Live | `https://lastpawn-api-production.up.railway.app` | `wss://lastpawn-api-production.up.railway.app` | `--dart-define=RAILWAY_BACKEND_URL=...` |
| **Backup** | Render (`lastpawn-api`) | Live *(via `varun3834/lastpawn-backend`)* | `https://lastpawn-api.onrender.com` | `wss://lastpawn-api.onrender.com` | `--dart-define=RENDER_BACKEND_URL=...` |
| **Offline** | Local Dart Engine | Built-in | — | — | Bot moves only (`ChessApiService`) |

### How Failover Works
- Implemented in [`lib/core/config/api_config.dart`](../lib/core/config/api_config.dart), [`lib/core/services/chess_api_service.dart`](../lib/core/services/chess_api_service.dart), and [`lib/core/services/pvp_socket_service.dart`](../lib/core/services/pvp_socket_service.dart).
- Requests try `FLY_BACKEND_URL` → `RAILWAY_BACKEND_URL` → `RENDER_BACKEND_URL` in order.
- Failover triggers on timeout, network/socket error, or HTTP `402` / `404` / `5xx`.
- HTTP `400` (validation errors) and `429` (daily analysis quota exceeded) do **not** fail over.
- Once a host succeeds, `ApiConfig.setActiveBackend()` caches it as active for subsequent calls.

---

## 2. Shared Backend Requirements

All three providers build and run the same container from [`backend/Dockerfile`](../backend/Dockerfile):

- **Base image:** `python:3.11-slim` with `stockfish` installed via `apt-get` (binary path `/usr/games/stockfish`, resolved automatically by `find_stockfish_path()` in `backend/engine.py`).
- **Server command:**
  ```dockerfile
  gunicorn --worker-class gthread -w 1 --threads 100 --timeout 120 --bind 0.0.0.0:7860 app:app
  ```
  - Uses `async_mode="threading"` + `simple-websocket` (Gunicorn no longer ships the `eventlet` worker).
  - Keeps **1 worker** so in-memory Socket.IO rooms (`RoomManager`) stay consistent across connected players.
- **Required environment variables:**

| Variable | Value | Notes |
| :--- | :--- | :--- |
| `PORT` | `7860` | Must match `EXPOSE 7860` and the Gunicorn `--bind 0.0.0.0:7860` port. |
| `SECRET_KEY` | Random 64-char hex string | Generate per host; never commit secrets to Git. |

- **Health check endpoint:** `GET /health` (and `GET /`) returns `200 OK` JSON with `"status": "UP"` and `"stockfishAvailable": true`.

---

## 3. Fly.io Setup (Primary)

**Config file:** [`backend/fly.toml`](../backend/fly.toml)

- App: `lastpawn-api`
- Region: `iad`
- VM: `shared-cpu-1x`, `512mb` RAM
- Auto-sleep: `auto_stop_machines = "stop"`, `auto_start_machines = true`, `min_machines_running = 0`
- Internal port: `7860` (`force_https = true`)
- Health check: `GET /health` every `30s` (grace period `15s`, timeout `5s`)

### Prerequisites & Login
```powershell
# Install CLI (Windows)
winget install --id Fly.io.flyctl

# Authenticate
flyctl auth login
```

### Initial Provisioning (already done for `lastpawn-api`)
```powershell
cd backend

# Create the app without deploying yet
flyctl apps create lastpawn-api --org personal

# Generate and store SECRET_KEY (never print it)
$secret = python -c "import secrets; print(secrets.token_hex(32))"
flyctl secrets set "SECRET_KEY=$secret" --stage --app lastpawn-api
```

### Deploy / Redeploy
```powershell
cd backend
flyctl deploy
```

### Useful Operations
```powershell
flyctl status --app lastpawn-api
flyctl logs --app lastpawn-api
flyctl secrets list --app lastpawn-api
```

> **Note:** Fly.io wakes stopped machines automatically on the first HTTP/WebSocket request (`auto_start_machines = true`). Cold start takes a few seconds.

---

## 4. Railway Setup (Secondary)

**Current deployment:**
- Workspace: `Beelzebub IP's Projects`
- Project: `authentic-determination`
- Environment: `production`
- Service: `lastpawn-api`
- Domain: `https://lastpawn-api-production.up.railway.app` (port `7860`)

### Prerequisites & Login
```powershell
# Install CLI (requires postinstall scripts for native binary)
npm install -g --allow-scripts=@railway/cli @railway/cli

# Authenticate
railway login
railway whoami
```

### Initial Setup (Free Plan Notes)
> **Important:** The Railway Free plan allows **1 project**. Running `railway up --new` fails with `Free plan resource provision limit exceeded` if a project already exists. Link into your existing project instead.

```powershell
# Inspect existing projects
railway list

# Link backend/ to the project and environment
cd backend
railway link -p <PROJECT_ID> -e production

# Create the service with PORT=7860
railway add --service lastpawn-api --variables "PORT=7860" --json
railway service link lastpawn-api

# Set a random SECRET_KEY without redeploying yet
$secret = python -c "import secrets; print(secrets.token_hex(32))"
railway variable set "SECRET_KEY=$secret" --service lastpawn-api --skip-deploys
```

### Deploy / Redeploy
```powershell
cd backend
railway up --service lastpawn-api --ci -m "Deploy LastPawn Flask + Stockfish backend"
```

### Generate / Inspect Public Domain
```powershell
# First-time domain generation (must match container port 7860)
railway domain --port 7860 --service lastpawn-api --json

# Check existing domains and deployment status
railway domain list --service lastpawn-api --json
railway service status --service lastpawn-api --json
```

### Useful Operations
```powershell
railway service logs --service lastpawn-api
railway service redeploy --service lastpawn-api
```

---

## 5. Render Setup (Backup)

**Config file:** [`render.yaml`](../render.yaml) (at repo root)

- Service name: `lastpawn-api`
- Runtime: `docker` (`dockerfilePath: ./backend/Dockerfile`, `dockerContext: ./backend`)
- Plan: `free`
- Region: `oregon`
- Health check path: `/health`
- Env vars: `PORT=7860`, `SECRET_KEY` (`generateValue: true`)

### Prerequisites & Login
```powershell
# Install CLI (Windows) or download from render.com
render login
render workspaces list

# Validate the Blueprint locally
render blueprints validate ./render.yaml
```

### Deployment Options
Render **cannot** upload a local folder directly via CLI. Choose one of the three methods below to create the live backup service:

#### Option A — GitHub App Blueprint (Recommended if GitHub auth is allowed)
1. Authorize the **Render GitHub App** on `kumarvarun3834/lastpawn` in the Render Dashboard.
2. Go to **Blueprints → New Blueprint Instance**, select the repository & branch `v1-backend-ui-integrated`, and apply `render.yaml`.
3. Render builds `backend/Dockerfile` automatically on every push.

#### Option B — Docker Hub Prebuilt Image (No GitHub auth required)
1. Start **Docker Desktop** and log in to Docker Hub (`docker login`).
2. Build and push the backend image:
   ```powershell
   docker build -t <YOUR_DOCKERHUB_USER>/lastpawn-api:latest ./backend
   docker push <YOUR_DOCKERHUB_USER>/lastpawn-api:latest
   ```
3. In the Render Dashboard, create **New → Web Service → Existing Image**:
   - Image URL: `docker.io/<YOUR_DOCKERHUB_USER>/lastpawn-api:latest`
   - Plan: `Free`
   - Region: `Oregon`
   - Health Check Path: `/health`
   - Environment Variables: `PORT=7860` and a random `SECRET_KEY`

#### Option C — Public Backend-Only Git Repository
1. Push **only** the contents of `backend/` (no Flutter code or secrets) to a public GitHub/GitLab repository.
2. In the Render Dashboard, create **New → Web Service → Public Git Repository** using that URL, runtime **Docker**, plan **Free**, health check `/health`, `PORT=7860`, and generated `SECRET_KEY`.

### After Deploying Render
- Verify the assigned URL (default expected: `https://lastpawn-api.onrender.com`).
- If Render assigns a different subdomain, update `backupBackendUrl` in [`lib/core/config/api_config.dart`](../lib/core/config/api_config.dart) or pass `--dart-define=RENDER_BACKEND_URL=https://<your-service>.onrender.com` at build time.
- Remember: Render Free services spin down after inactivity; first request can take ~30–60 seconds to wake up.

---

## 6. Flutter Client Build Overrides

Defaults already point to Fly.io → Railway → Render. To override any tier at build or run time:

```powershell
flutter run `
  --dart-define=FLY_BACKEND_URL=https://lastpawn-api.fly.dev `
  --dart-define=RAILWAY_BACKEND_URL=https://lastpawn-api-production.up.railway.app `
  --dart-define=RENDER_BACKEND_URL=https://lastpawn-api.onrender.com
```

Same flags apply to `flutter build apk`, `flutter build appbundle`, and `flutter build web`.

---

## 7. Smoke Test Checklist

Run these checks against each live host after deploying or updating backend code (replace `$base` with the target URL):

### PowerShell
```powershell
$base = "https://lastpawn-api-production.up.railway.app"  # or fly.dev / onrender.com

# 1. Root & health check (confirm stockfishAvailable == true)
Invoke-RestMethod -Uri "$base/" -Method Get | ConvertTo-Json -Depth 5
Invoke-RestMethod -Uri "$base/health" -Method Get | ConvertTo-Json -Depth 5

# 2. Bot move generation
$botBody = @{
  fen = "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"
  difficulty = "hard"
  timeLimitMs = 300
} | ConvertTo-Json
Invoke-RestMethod -Uri "$base/api/v1/bot/move" -Method Post -ContentType "application/json" -Body $botBody | ConvertTo-Json -Depth 5

# 3. Post-match PGN analysis
$anBody = @{
  pgn = "1. e4 e5 2. Nf3 Nc6"
  depth = 8
} | ConvertTo-Json
Invoke-RestMethod -Uri "$base/api/v1/analyze" -Method Post -ContentType "application/json" -Body $anBody | ConvertTo-Json -Depth 5
```

### curl (macOS/Linux/Git Bash)
```bash
BASE="https://lastpawn-api.fly.dev"
curl -s "$BASE/health"
curl -s -X POST "$BASE/api/v1/bot/move" \
  -H "Content-Type: application/json" \
  -d '{"fen":"rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1","difficulty":"hard","timeLimitMs":300}'
curl -s -X POST "$BASE/api/v1/analyze" \
  -H "Content-Type: application/json" \
  -d '{"pgn":"1. e4 e5 2. Nf3 Nc6","depth":8}'
```

### Expected Signals
- `GET /` and `GET /health`: `"status": "UP"`, `"stockfishAvailable": true`, `"version": "1.0.0"`
- `POST /api/v1/bot/move`: returns `bestMove`, `san`, updated `fen`, `botName`, `botElo`
- `POST /api/v1/analyze`: returns `"status": "SUCCESS"`, `accuracy`, `evalGraph`, and per-move `moves`

---

## 8. Troubleshooting

| Issue | Likely Cause | Fix |
| :--- | :--- | :--- |
| `stockfishAvailable: false` on `/health` | Binary installed at `/usr/games/stockfish` (not on slim image `PATH`) | Ensure `find_stockfish_path()` in `backend/engine.py` checks `/usr/games/stockfish` and `stockfish` is installed in `Dockerfile`. |
| `Entry point ('gunicorn.workers', 'eventlet') not found` | Latest Gunicorn removed the `eventlet` worker | Use `gthread` + `simple-websocket` (`async_mode="threading"` in `app.py`). |
| Railway `Free plan resource provision limit exceeded` | `--new` attempted to create a 2nd project on the Free plan | Run `railway list`, then `railway link -p <PROJECT_ID> -e production` and `railway add --service lastpawn-api`. |
| Render `400: repository ... could not be accessed` | Private repo without Render GitHub App access | Use Option A (authorize GitHub App), Option B (Docker Hub image), or Option C (public backend-only repo). |
| `dockerDesktopLinuxEngine` not found on Windows | Docker Desktop isn't started | Start Docker Desktop before running `docker build` / `docker push`. |
| PvP rooms disappear between requests | Multiple Gunicorn workers running | Keep `-w 1` in `Dockerfile` (scale with `--threads`, not workers, until Redis/shared room state is added). |
| `SECRET_KEY` missing warnings | Env var not set on host | Set a random 64-hex `SECRET_KEY` via provider secrets/variables (do not commit it). |

---

## 9. Firebase Admin SDK & Secure Secrets

`backend/firebase_admin_service.py` loads credentials in priority order (never commit JSON keys or `.env`):
1. `FIREBASE_SERVICE_ACCOUNT_JSON` (raw single-line JSON — recommended for cloud hosts)
2. `FIREBASE_SERVICE_ACCOUNT_BASE64` (base64-encoded JSON — safest in shells that escape quotes/newlines)
3. `FIREBASE_SERVICE_ACCOUNT_PATH` (local JSON path outside git)
4. `GOOGLE_APPLICATION_CREDENTIALS` (standard Google ADC path)

### Generate Key
1. Open **Firebase Console → `lastpawn` → Project settings → Service accounts**.
2. Click **Generate new private key** and save it **outside** the repo (or in a gitignored path such as `backend/firebase-service-account.json`).

### Set Secrets Securely (PowerShell — never echoed into git)
```powershell
$keyPath = "C:\path\to\lastpawn-firebase-adminsdk.json"
$b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($keyPath))

# 1. Fly.io
flyctl secrets set FIREBASE_PROJECT_ID=lastpawn FIREBASE_SERVICE_ACCOUNT_BASE64="$b64" -a lastpawn-api

# 2. Railway (linked to project/service)
railway variables --set "FIREBASE_PROJECT_ID=lastpawn" --set "FIREBASE_SERVICE_ACCOUNT_BASE64=$b64"

# 3. Render Dashboard (or render env-var update)
# Add env var: FIREBASE_SERVICE_ACCOUNT_BASE64 = <paste $b64> (marked secret in render.yaml as sync: false)
```

> **Note:** After configuring keys, verify via `GET /health` → `"firebase": { "enabled": true, "projectId": "lastpawn", "credentialSource": "env:FIREBASE_SERVICE_ACCOUNT_BASE64" }` (no key material is ever exposed). Delete the local downloaded JSON once stored in your password manager/cloud secrets.
