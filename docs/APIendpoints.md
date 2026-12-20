# LastPawn Backend API & WebSocket Specification

This document details the REST API endpoints, Socket.IO WebSocket events, and request/response contracts for the **LastPawn** real-time chess backend (`backend/` / Hugging Face Docker Space).

---

## 1. Environment & Base URLs

| Environment | Base HTTP URL | Base WebSocket URL |
| :--- | :--- | :--- |
| **Production Primary (Fly.io)** | `https://lastpawn-api.fly.dev` | `wss://lastpawn-api.fly.dev` |
| **Production Secondary (Railway)** | `https://lastpawn-api-production.up.railway.app` | `wss://lastpawn-api-production.up.railway.app` |
| **Production Backup (Render)** | `https://lastpawn-api.onrender.com` *(from `varun3834/lastpawn-backend`)* | `wss://lastpawn-api.onrender.com` |
| **Local Development** | `http://10.0.2.2:7860` (Android) / `http://localhost:7860` (Desktop/Web) | `ws://10.0.2.2:7860` / `ws://localhost:7860` |

* **Failover:** `ChessApiService` and `PvPSocketService` automatically try Fly.io -> Railway -> Render on connection error, timeout, HTTP `402`/`404`/`5xx`. Override URLs with `--dart-define=FLY_BACKEND_URL=...`, `--dart-define=RAILWAY_BACKEND_URL=...`, or `--dart-define=RENDER_BACKEND_URL=...`.
* **Protocol & Transports:** Socket.IO v4+ using `['websocket']` transport.

---

## 2. REST API Endpoints (Implemented)

### 2.1 Server Health Check
Returns live server health, Stockfish binary availability, active room count, API version, and UTC timestamp. Both `/` and `/health` return the same JSON payload (no web frontend is hosted on the backend Space).

* **URLs:** `/` and `/health`
* **Method:** `GET`
* **Auth Required:** No

#### Response `200 OK`
```json
{
  "status": "UP",
  "name": "Last Pawn Real-Time Backend API",
  "version": "1.0.0",
  "engine": "Stockfish UCI (Python-Chess)",
  "stockfishAvailable": true,
  "activeRooms": 0,
  "timestamp": "2026-12-20T04:10:00Z",
  "endpoints": {
    "health": "/health",
    "botMove": "POST /api/v1/bot/move",
    "analyze": "POST /api/v1/analyze"
  }
}
```

---

### 2.2 Stockfish Bot Move Generation
Request a personality-driven Stockfish move for a given board position.

* **URL:** `/api/v1/bot/move`
* **Method:** `POST`
* **Auth Required:** No
* **Content-Type:** `application/json`

#### Request Body
```json
{
  "fen": "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1",
  "difficulty": "medium",
  "botId": "hex",
  "timeLimitMs": 800
}
```

* `difficulty` values (used when `botId` is omitted): `"beginner"` (400 Elo), `"easy"` (800 Elo), `"medium"` (1400 Elo), `"hard"` (2000 Elo), `"expert"` (2400 Elo), `"grandmaster"` (2850 Elo).
* `botId`: Optional roster bot ID (e.g., `"hex"`, `"pawnster"`, `"the_last_pawn"`). Also accepts `"custom_<elo>_<personality>"`.
* `timeLimitMs`: Clamped to `[50, 3000]` ms.

#### Response `200 OK`
```json
{
  "bestMove": "e7e5",
  "san": "e5",
  "fen": "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2",
  "isCheckmate": false,
  "isDraw": false,
  "botId": "hex",
  "botName": "Hex",
  "botElo": 1400,
  "botState": "Focused",
  "signature": "...",
  "weakness": "..."
}
```

#### Error Responses `400 Bad Request`
```json
{ "error": "MISSING_FEN", "message": "Parameter 'fen' is required." }
```
Other `error` codes: `INVALID_JSON`, `INVALID_FEN`, `GAME_OVER`, `NO_LEGAL_MOVES`.

---

### 2.3 Post-Match PGN Analysis
Analyze a full PGN game with single-pass Stockfish evaluation reuse.

* **URL:** `/api/v1/analyze`
* **Method:** `POST`
* **Auth Required:** No
* **Rate Limit:** 3 free analyses per day per `userId` (or client IP via `X-Forwarded-For` when `userId` is omitted). Invalid PGN requests do not consume quota.

#### Request Body
```json
{
  "pgn": "1. e4 e5 2. Nf3 Nc6",
  "userId": "optional-user-id",
  "depth": 12
}
```

* `depth`: Clamped to `[1, 18]`.

#### Response `200 OK`
```json
{
  "status": "SUCCESS",
  "accuracy": { "white": 92.5, "black": 88.0 },
  "averageCentipawnLoss": { "white": 15.0, "black": 24.0 },
  "summary": {
    "BEST": 2,
    "EXCELLENT": 1,
    "GOOD": 1,
    "INACCURACY": 0,
    "MISTAKE": 0,
    "BLUNDER": 0
  },
  "evalGraph": [0.25, 0.30, 0.35, 0.40, 0.32],
  "moves": [
    { "ply": 1, "turn": "W", "san": "e4", "eval": 0.30, "cpLoss": 0.0, "classification": "BEST" }
  ]
}
```

#### Error Responses
* `400 Bad Request`: `INVALID_JSON`, `MISSING_PGN`, `INVALID_PGN`
* `429 Too Many Requests`: `QUOTA_EXCEEDED`

---

### 2.4 Planned Endpoints (Not Implemented on Flask Backend)

The following routes are reserved in `ApiConfig` but are **not** served by the Flask backend; user profiles, stats, and match history are currently handled via **Firebase Firestore**:
- `GET /api/v1/user/profile`
- `GET /api/v1/user/stats`
- `GET /api/v1/user/matches`
- `GET /api/v1/leaderboard`

---

## 3. Real-Time Multiplayer WebSocket Contract (Socket.IO)

All event names are **UPPERCASE**.

### 3.1 Client -> Server Events

* `CREATE_ROOM`: `{ "displayName": "Player", "timeControl": "10+0" }`
* `JOIN_ROOM`: `{ "roomCode": "PAWN-123456", "displayName": "Player" }` (also accepts `roomId`)
* `MAKE_MOVE`: `{ "roomId": "PAWN-123456", "san": "e4", "uci": "e2e4", "fen": "..." }`
* `RESIGN`: `{ "roomId": "PAWN-123456" }`
* `PING`: `{ "timestamp": 123456789 }`

### 3.2 Server -> Client Events

* `CONNECTED`: `{ "message": "...", "sid": "..." }`
* `ROOM_CREATED`: `{ "action": "ROOM_CREATED", "roomId": "PAWN-123456", "assignedColor": "W", "room": { ... } }`
* `ROOM_JOINED`: `{ "action": "ROOM_JOINED", "roomId": "PAWN-123456", "assignedColor": "B", "opponentName": "..." }`
* `MATCH_STARTED`: `{ "action": "MATCH_STARTED", "roomId": "PAWN-123456", "initialFen": "...", "currentTurn": "W", "whitePlayer": "...", "blackPlayer": "..." }`
* `MOVE_RELAYED`: `{ "action": "MOVE_RELAYED", "roomId": "PAWN-123456", "san": "e4", "uci": "e2e4", "fen": "...", "nextTurn": "B", "isCheckmate": false, "isDraw": false, "winner": null }` (`winner` is `"W"`, `"B"`, or `null`)
* `INVALID_MOVE`: `{ "error": "...", "message": "..." }`
* `MATCH_ENDED`: `{ "action": "MATCH_ENDED", "roomId": "PAWN-123456", "winner": "W", "reason": "checkmate" | "draw" | "resignation", "finalFen": "..." }`
* `OPPONENT_DISCONNECTED`: `{ "roomId": "PAWN-123456", "gracePeriodSeconds": 30 }`
* `PONG`: `{ "timestamp": 123456789 }`
* `ERROR`: `{ "code": "...", "message": "..." }`
