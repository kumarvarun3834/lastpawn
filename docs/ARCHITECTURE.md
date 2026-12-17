# 🏗️ Last Pawn System Architecture

This document details the overall architectural structure, design patterns, and data pipelines for **Last Pawn** — a Flutter-powered Grandmaster Chess Platform supported by a Python Flask + Stockfish UCI backend and Firebase/PocketBase persistence.

---

## 1. Architectural Philosophy

Last Pawn follows **Clean Architecture** principles structured by feature. This separation decouples UI presentation, business logic (game state & move validation), and external cloud services (WebSocket live engine, Stockfish microservice, and Firestore archive).

```mermaid
flowchart TD
    subgraph PresentationLayer ["Presentation Layer (Flutter Client)"]
        BottomNav["4-Tab Navigation Shell"]
        PlayTab["Tab 1: Play Hub (Dashboard, Local, Online, Bot)"]
        LearnTab["Tab 2: Learn & Train Hub (Puzzles, Openings, Academy)"]
        StatsTab["Tab 3: Stats & Replay Hub (History, Stockfish Replay, Analytics)"]
        ProfileTab["Tab 4: Profile & Settings Hub (Profile, Leaderboards, Settings)"]
    end

    subgraph DomainLayer ["Domain Layer (Pure Dart Engine)"]
        BoardModel["Chess Board Model"]
        MoveGen["Legal Move Generator"]
        Rules["Rule Engine & Game Status"]
    end

    subgraph DataLayer ["Data Layer (Services & Network Repositories)"]
        ChessApiService["REST API Client (Bot & Analysis)"]
        PvPSocketService["WebSocket Client (Real-Time PvP)"]
        ArchiveRepo["Match Archive & Profile Repository"]
    end

    subgraph CloudBackend ["Cloud Backend Architecture (Docker / HF Space)"]
        FlaskServer["Python Flask Backend Server (Port 7860)"]
        StockfishEngine["C++ Stockfish UCI Engine"]
        Database[("Firebase Firestore / PocketBase Storage")]
    end

    BottomNav --> PlayTab & LearnTab & StatsTab & ProfileTab
    PresentationLayer <--> DomainLayer
    PresentationLayer <--> DataLayer
    
    ChessApiService <-->|HTTP REST POST| FlaskServer
    PvPSocketService <-->|Socket.IO WebSockets| FlaskServer
    FlaskServer <--> StockfishEngine
    DataLayer -->|Match Archives & Profiles| Database
```

---

## 2. Cloud Microservice Architecture (Hugging Face Spaces)

- **Runtime Environment**: Docker container (`python:3.11-slim`) running on Hugging Face Spaces (`https://tempo127-lastpawn.hf.space`).
- **Engine Process**: `stockfish` C++ UCI binary executed via `python-chess` wrapper.
- **Async WSGI Server**: `Gunicorn` + `Eventlet` running Flask-SocketIO on port `7860`.

### Microservice Components:
1. **Real-Time WebSocket PvP Relay (`rooms.py`)**:
   - Manages active game rooms in memory (`Map<RoomId, GameRoom>`).
   - Handles room creation (`PAWN-XXXXXX`), player joining, 3-point move verification, player turn switching, and game over broadcasts.
2. **Stockfish Bot Engine (`engine.py`)**:
   - Accepts FEN and difficulty level (`EASY`, `MEDIUM`, `HARD`, `GRANDMASTER`).
   - Executes UCI `go depth <d>` command and returns best move SAN/UCI.
3. **Post-Game Match Analysis (`engine.py`)**:
   - Takes full PGN string and analyzes every move at depth 12+.
   - Computes Centipawn Loss (CPL) per turn.
   - Classifies moves into `BEST`, `EXCELLENT`, `GOOD`, `INACCURACY`, `MISTAKE`, `BLUNDER`.
   - Generates White vs Black evaluation graph and overall move accuracy percentages.

---

## 3. Storage Data Schemas

### A. Player Profile Document (`users/{userId}`)
```json
{
  "userId": "usr_998124",
  "displayName": "GrandmasterX",
  "avatarUrl": "https://lastpawn.app/avatars/gm1.png",
  "eloRating": 1540,
  "highestElo": 1620,
  "stats": {
    "totalMatches": 128,
    "wins": 74,
    "losses": 46,
    "draws": 8,
    "winRate": 57.8,
    "puzzleRating": 1680,
    "currentStreak": 5
  },
  "createdAt": 1740000000000
}
```

### B. Match Record & Replay Document (`matches/{matchId}`)
```json
{
  "matchId": "PAWN-892134",
  "whitePlayer": { "userId": "usr_998124", "name": "GrandmasterX", "elo": 1540 },
  "blackPlayer": { "userId": "usr_771239", "name": "KnightRider", "elo": 1510 },
  "winner": "W",
  "endReason": "checkmate",
  "timeControl": "10+0",
  "pgn": "1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6 4. Ng5 d5...",
  "durationSeconds": 480,
  "playedAt": 1740005000000,
  "analysis": {
    "whiteAccuracy": 91.2,
    "blackAccuracy": 78.4,
    "whiteCpl": 22.4,
    "blackCpl": 58.1,
    "evalGraph": [0.2, 0.3, 0.1, -1.8, 2.5, 99.0],
    "blundersCount": { "white": 0, "black": 2 }
  }
}
```

---

## 4. Directory Blueprint

```text
lib/
├── core/
│   ├── config/                # ApiConfig (Base URLs & endpoints)
│   ├── engine/                # Pure Dart Chess Engine & Rules
│   │   ├── models/            # BoardSquare, ChessMove, Piece, GameStatus
│   │   └── chess_board.dart   # Move generator, FEN parser, Rules
│   ├── services/              # Network & Service Repositories
│   │   ├── chess_api_service.dart  # REST API Client (Bot & Analysis)
│   │   └── pvp_socket_service.dart # WebSocket Client (Real-time PvP)
│   └── theme/                 # AppTheme, AppColors (Gold/Ivory/Dark)
├── screens/                   # UI Presentation Layer (4 Tabs)
│   ├── dashboard/             # Main Dashboard Hub
│   ├── bot/                   # VS Stockfish Bot Screen
│   ├── pvp/
│   │   ├── local/             # Pass & Play Local PvP Screen
│   │   └── online/            # Online WebSocket PvP Screen
│   ├── learn/                 # Daily Puzzles, Openings, Academy
│   ├── stats/                 # Match History, Replay, Performance Analytics
│   └── profile/               # Player Profile, Leaderboards, Settings
└── main.dart                  # Application Entry Point
```
