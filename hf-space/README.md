---
title: Last Pawn Flask Backend
emoji: ♟️
colorFrom: blue
colorTo: indigo
sdk: docker
pinned: false
---

# ♟️ Last Pawn Backend (Python Flask + Stockfish)

Real-time backend microservice for **Last Pawn** providing:
- **Real-Time PvP WebSockets**: Sub-10ms in-memory move relay and match state management.
- **Stockfish Bot Engine**: Multi-difficulty computer bot moves (`POST /api/v1/bot/move`).
- **Post-Game Match Analysis**: Stockfish centipawn loss (CPL) and move classification (`POST /api/v1/analyze`).
- **Rate-Limiting & Quotas**: Built-in daily analysis quotas to protect server capacity.

---

## 🚀 Hugging Face Spaces Deployment

This backend is packaged as a Docker container configured for **Hugging Face Spaces**:
- **Port**: `7860`
- **WSGI / Async Engine**: `Gunicorn` + `Eventlet` (Flask-SocketIO)
- **Engine**: Stockfish Linux x86_64 C++ UCI binary (`python-chess`)

### Endpoints
- **Server Health (Root)**: `GET /` and `GET /health` return current JSON server health (`status`, `stockfishAvailable`, `activeRooms`, `version`, `timestamp`)
- **API Base URL**: `https://tempo127-lastpawn.hf.space`
- **Space Page**: `https://huggingface.co/spaces/Tempo127/lastpawn`
