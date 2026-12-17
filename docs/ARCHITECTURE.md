# 🏗️ Last Pawn System Architecture

This document details the architectural structure, design patterns, and data flow pipelines for **Last Pawn**.

---

## 1. Architectural Philosophy

Last Pawn follows **Clean Architecture** principles structured by feature. This separation decouples UI presentation, business logic (game state & move validation), and external data services (Firebase PvP sync, Cloud Engine API).

```mermaid
flowchart TD
    subgraph PresentationLayer [Presentation Layer (Flutter)]
        UI[Widgets / Screens]
        Notifiers[State Management / Riverpod / Notifiers]
    end

    subgraph DomainLayer [Domain Layer (Pure Dart)]
        BoardModel[Chess Board Model]
        MoveGen[Legal Move Generator]
        Rules[Rule Engine & Game Status]
    end

    subgraph DataLayer [Data Layer (Services & Repositories)]
        LocalRepo[Local Pass & Play Manager]
        OnlineRepo[Firestore PvP Sync Service]
        EngineRepo[Cloud UCI Bot Client]
    end

    UI <--> Notifiers
    Notifiers <--> DomainLayer
    Notifiers <--> DataLayer
    OnlineRepo <--> Firebase[(Firebase Firestore)]
    EngineRepo <--> EngineServer[AWS / HuggingFace Microservice]
```

---

## 2. System Layers

### A. Core Domain (`lib/core/chess/`)
- **Board State**: Represented internally via 8x8 piece grid, 64-bit Bitboards, or FEN strings.
- **Move Validation**: Generates pseudo-legal moves, verifies check constraints, en passant, castling rights, and pawn promotion.
- **Game Evaluator**: Determines game status (Active, Checkmate, Stalemate, Draw by 50-move rule or 3-fold repetition).

### B. PvP Feature (`lib/features/pvp/`)
- **Local PvP (`lib/features/pvp/local/`)**: Controls same-device play, alternating turns, auto-board rotation, and dual countdown timers.
- **Online PvP (`lib/features/pvp/online/`)**: Manages room creation, 6-digit match codes, player seat assignment (White/Black), and lightweight FEN syncing via Firestore.

### C. Bot Feature (`lib/features/bot/`)
- **Cloud Client**: Emits asynchronous move queries (`POST /move`) containing current FEN and difficulty parameters to the remote C++ engine endpoint.
- **Parser**: Parses standard UCI response strings (e.g. `bestmove e2e4`) into validated game moves.

---

## 3. Real-Time Data Flow

### Online PvP Move Synchronization Flow

```mermaid
sequenceDiagram
    autonumber
    participant P1 as Player 1 (White)
    participant FS as Firestore Room Doc
    participant P2 as Player 2 (Black)

    P1->>P1: Select & execute legal move
    P1->>P1: Update local board state
    P1->>FS: Write update { fen, lastMove, turn: "B" }
    FS-->>P2: Snapshot stream triggers
    P2->>P2: Validate and render move animation
    P2->>P2: Start Black player clock
```

---

## 4. Directory Blueprint

```text
lib/
├── core/
│   ├── chess/
│   │   ├── models/        # Board, Piece, Move, Square, Color
│   │   ├── engine/        # Move generator, FEN parser, Rules
│   │   └── constants/     # Piece values, initial FEN, board metrics
│   ├── theme/             # AppTheme, Colors (Gold/Ivory/Dark), Typography
│   └── utils/             # Sound effects, haptics, algebraic notation formatters
├── features/
│   ├── home/              # Splash & Mode Selection Dashboard
│   ├── pvp/
│   │   ├── presentation/  # BoardWidget, PlayerCard, MoveHistory, TimerWidget
│   │   ├── local/         # Local PvP Game Controller & State
│   │   └── online/        # Online Matchmaking & Firestore Repository
│   └── bot/               # Bot difficulty selector & API Service Client
└── main.dart              # Application entrypoint & ProviderScope setup
```
