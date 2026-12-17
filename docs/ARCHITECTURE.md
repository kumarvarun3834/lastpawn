# 🏗️ Last Pawn System Architecture

This document details the architectural structure, design patterns, and data flow pipelines for **Last Pawn**.

---

## 1. Architectural Philosophy

Last Pawn follows **Clean Architecture** principles structured by feature. This separation decouples UI presentation, business logic (game state & move validation), and external data services (WebSocket live engine/match service & Firebase archive).

```mermaid
flowchart TD
    subgraph PresentationLayer ["Presentation Layer (Flutter)"]
        UI["Widgets / Screens"]
        Notifiers["State Management / Riverpod / Notifiers"]
    end

    subgraph DomainLayer ["Domain Layer (Pure Dart)"]
        BoardModel["Chess Board Model"]
        MoveGen["Legal Move Generator"]
        Rules["Rule Engine & Game Status"]
    end

    subgraph DataLayer ["Data Layer (Services & Repositories)"]
        LocalRepo["Local Pass & Play Manager"]
        WSRepo["HuggingFace WebSocket Client - Live PvP & Bot"]
        ArchiveRepo["Firebase Firestore Archive Service"]
    end

    subgraph CloudBackend ["Cloud Backend Architecture"]
        HFSpace["Hugging Face Space - Node.js/C++ WebSocket Engine"]
        Firebase[("Firebase Firestore - Match Archive Only")]
    end

    UI <--> Notifiers
    Notifiers <--> DomainLayer
    Notifiers <--> DataLayer
    
    WSRepo <-->|Real-Time WebSockets| HFSpace
    ArchiveRepo -->|Single Write on Game Over| Firebase
```

---

## 2. Real-Time & Storage Architecture

### A. Live Gameplay (Hugging Face WebSockets)
- **Zero Database Overhead**: Active matches exist 100% in-memory inside the Hugging Face Space microservice (`Map<RoomId, RoomState>`).
- **Sub-10ms Latency**: Turn moves, room creation (`PAWN-123456`), and player clocks are broadcasted instantly over WebSockets.
- **Bot Engine Integration**: Bot moves (C++ UCI engine) run on the same WebSocket microservice.

### B. Match Archive (Firebase Firestore)
- **Zero Writes During Gameplay**: No database reads/writes occur while pieces are being moved.
- **Single Archive Write**: Only when a game finishes (Checkmate, Stalemate, Resignation, Timeout), a single match summary JSON (PGN, moves, duration, winner) is written to Firestore for historical replays and stats.

---

## 3. Real-Time Data Flow

```mermaid
sequenceDiagram
    autonumber
    participant P1 as Player 1 (White)
    participant WS as HF Space WebSockets (In-Memory)
    participant P2 as Player 2 (Black)
    participant FS as Firebase Firestore (Archive)

    P1->>WS: Connect & Create Room (PAWN-892134)
    P2->>WS: Join Room (PAWN-892134)
    
    loop Live Gameplay (In-Memory)
        P1->>WS: Send Move { from: "e2", to: "e4", fen: "..." }
        WS-->>P2: Relay Move { from: "e2", to: "e4", fen: "..." }
        P2->>WS: Send Move { from: "e7", to: "e5", fen: "..." }
        WS-->>P1: Relay Move { from: "e7", to: "e5", fen: "..." }
    end

    Note over P1,P2: Game Over (Checkmate)
    WS-->>P1: Match Finished Event { winner: "W", reason: "checkmate" }
    WS-->>P2: Match Finished Event { winner: "W", reason: "checkmate" }
    P1->>FS: Write Match Archive { pgn, moves, duration, winner }
```

---

## 4. Directory Blueprint

```text
lib/
├── core/
│   ├── engine/                # Pure Dart Chess Engine & Rules
│   │   ├── models/            # Piece, BoardSquare, ChessMove, GameStatus
│   │   └── chess_board.dart   # Move generator, FEN parser, Rules
│   └── theme/                 # AppTheme, Colors (Gold/Ivory/Dark)
├── screens/                   # UI Presentation Layer
│   ├── dashboard/             # Mode Selector Dashboard
│   └── pvp/
│       └── local/             # Pass & Play UI & Widgets
└── main.dart                  # Application entry point
```
