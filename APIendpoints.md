# LastPawn Backend API & WebSocket Specification

This document details the REST API endpoints, Socket.IO WebSocket events, request/response contracts, and authentication specifications for the **LastPawn** real-time chess platform.

---

## 1. Environment & Base URLs

| Environment | Base HTTP URL | Base WebSocket URL |
| :--- | :--- | :--- |
| **Production (Hosted)** | `https://tempo127-lastpawn.hf.space` | `wss://tempo127-lastpawn.hf.space` |
| **Local Development** | `http://10.0.2.2:7860` (Android) / `http://localhost:7860` (Desktop/Web) | `ws://10.0.2.2:7860` / `ws://localhost:7860` |

* **Protocol & Transports:** Socket.IO v4+ using `['polling', 'websocket']` transports (required for Cloudflare / Hugging Face Spaces proxy support).

---

## 2. REST API Endpoints

### 2.1 Health Check
Check server and Stockfish engine availability.

* **URL:** `/health`
* **Method:** `GET`
* **Auth Required:** No

#### Response `200 OK`
```json
{
  "status": "ok",
  "version": "1.0.0",
  "stockfish": true,
  "timestamp": "2025-02-23T12:00:00Z"
}
```

---

### 2.2 Stockfish Bot Move Generation
Request the Stockfish engine to generate the next move for a given board position.

* **URL:** `/api/v1/bot/move`
* **Method:** `POST`
* **Auth Required:** No
* **Content-Type:** `application/json`

#### Request Body
```json
{
  "fen": "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1",
  "difficulty": "medium"
}
```

* `difficulty` values: `"easy"` (800 Elo), `"medium"` (1400 Elo), `"hard"` (2000 Elo), `"grandmaster"` (2800+ Elo).

#### Response `200 OK`
```json
{
  "fen": "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2",
  "san": "e5",
  "uci": "e7e5",
  "isCheckmate": false,
  "isDraw": false
}
```

#### Error Response `400 Bad Request`
```json
{
  "code": "INVALID_FEN",
  "message": "The provided FEN string is invalid or illegal."
}
```

---

### 2.3 Position Analysis
Evaluate a position and retrieve best line suggestions.

* **URL:** `/api/v1/analyze`
* **Method:** `POST`
* **Auth Required:** No

#### Request Body
```json
{
  "fen": "r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3",
  "depth": 15
}
```

#### Response `200 OK`
```json
{
  "evaluation": "+0.45",
  "bestMove": "b1c3",
  "pv": ["b1c3", "g8f6", "d2d4"]
}
```

---

### 2.4 User Profile & Career Stats

#### GET `/api/v1/user/profile`
Retrieve user profile, Elo rating, and rank.

* **Auth Required:** Optional / Bearer Token

##### Response `200 OK`
```json
{
  "id": "#PAWN-0001",
  "name": "Player",
  "elo": 1200,
  "rank": "UNRANKED",
  "winRate": "0.0%",
  "totalMatches": 0,
  "wins": 0,
  "losses": 0
}
```

#### GET `/api/v1/user/matches`
Retrieve user match history.

##### Response `200 OK`
```json
[
  {
    "id": "match_9012",
    "opponent": "KnightRider",
    "result": "VICTORY",
    "pgn": "1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6",
    "timeControl": "10+0 Online",
    "date": "2025-02-23T14:20:00Z"
  }
]
```

#### GET `/api/v1/leaderboard`
Retrieve global top players leaderboard.

##### Response `200 OK`
```json
[
  { "rank": 1, "name": "GrandmasterX", "elo": 2850 },
  { "rank": 2, "name": "DeepPawn", "elo": 2790 }
]
```

---

## 3. Real-time Multiplayer WebSocket Contract (Socket.IO)

### 3.1 Client -> Server Events (Emitted by Client)

#### `CREATE_ROOM`
Create a new online match room.

```json
{
  "displayName": "Player",
  "timeControl": "10+0",
  "isRated": true
}
```

#### `JOIN_ROOM`
Join an existing room using a 6-character room code.

```json
{
  "roomId": "ROOM_4892",
  "displayName": "Player"
}
```

#### `MAKE_MOVE`
Relay a move played on the client chessboard.

```json
{
  "roomId": "ROOM_4892",
  "san": "e4",
  "uci": "e2e4",
  "fen": "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"
}
```

#### `RESIGN`
Resign from an ongoing match.

```json
{
  "roomId": "ROOM_4892"
}
```

---

### 3.2 Server -> Client Events (Listened by Client)

#### `ROOM_CREATED`
Emitted to creator when room is successfully created.

```json
{
  "roomId": "ROOM_4892",
  "color": "white"
}
```

#### `ROOM_JOINED`
Emitted to joiner when successfully connected to room.

```json
{
  "roomId": "ROOM_4892",
  "color": "black",
  "opponentName": "Player"
}
```

#### `MATCH_STARTED`
Emitted to both players when match starts.

```json
{
  "roomId": "ROOM_4892",
  "whitePlayer": "Player 1",
  "blackPlayer": "Player 2",
  "timeControl": "10+0",
  "timeSeconds": 600
}
```

#### `MOVE_RELAYED`
Broadcasted to opponent when a move is accepted.

```json
{
  "roomId": "ROOM_4892",
  "san": "e4",
  "uci": "e2e4",
  "fen": "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1",
  "senderSocketId": "socket_abc123"
}
```

#### `INVALID_MOVE`
Emitted to sender if move is rejected by server backend.

```json
{
  "message": "Illegal move attempted"
}
```

#### `MATCH_ENDED`
Broadcasted when match concludes.

```json
{
  "roomId": "ROOM_4892",
  "winner": "white",
  "reason": "checkmate"
}
```
* `winner`: `"white"`, `"black"`, or `"draw"`.
* `reason`: `"checkmate"`, `"resignation"`, `"timeout"`, or `"stalemate"`.

#### `OPPONENT_DISCONNECTED`
Emitted if opponent disconnects mid-game.

```json
{
  "roomId": "ROOM_4892",
  "message": "Opponent disconnected"
}
```

#### `ERROR`
Emitted on general WebSocket errors.

```json
{
  "code": "ROOM_NOT_FOUND",
  "message": "The specified room code does not exist or has expired."
}
```
