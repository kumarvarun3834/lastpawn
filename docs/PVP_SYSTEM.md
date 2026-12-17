# PvP System Design

The Player-vs-Player (PvP) system is the foundational phase of Last Pawn. It establishes the core rules of chess, board state management, and player interactions.

## 1. Game State Management
- **Notation**: FEN (Forsyth-Edwards Notation) is used as the single source of truth for the board state.
- **Move Log**: Standard Algebraic Notation (SAN) array (e.g., `[e4, e5, Nf3, Nc6]`).
- **Core Package**: Use or implement a Dart-based chess logic package (e.g., `chess` or custom engine) to handle:
  - Move generation (Legal moves).
  - Validation (Pins, Checks).
  - Special Moves (En Passant, Castling, Promotion).
  - Game End Conditions (Checkmate, Stalemate, 50-move rule, 3-fold repetition).

## 2. Local Mode (Pass & Play)
- Single device operation.
- **Turn Toggle**: System enforces alternating turns (White -> Black -> White).
- **Board Orientation**: Optional setting to auto-flip the board after every turn, or keep it static.
- **Clock**: Synchronized local timers for White and Black. When a move is completed, the active timer pauses and the opponent's timer resumes.

## 3. Online Mode (Networked Multiplayer)
### Syncing Strategy
To optimize database read/writes and minimize latency (respecting Firestore free tier limits):
- **Avoid**: Syncing the entire board state object continuously.
- **Do**: Sync the `FEN` string and the `Move Tuple` (`from`, `to`, `promotion`) on every turn.

### Firestore vs AWS Stream Limits
Based on the design docs ([`chess_bot_design_2.md`](../chats/chess_bot_design_2.md)):
- **Firestore Free Tier**:
  - 50,000 Reads/day
  - 20,000 Writes/day
  - Real-time listeners map well to turn-based chess.
- **Approach**: 
  - A `matches` collection.
  - Document ID = Room Code (e.g., `MATCH-123456`).
  - Document fields: `fen`, `lastMove`, `whiteTimeLeft`, `blackTimeLeft`, `turn`, `status`.

### Matchmaking Flow
1. Player 1 creates a match -> Gets a 6-digit join code -> Listens to document.
2. Player 2 enters the code -> Joins match -> Sets `status: active`.
3. UI initializes board based on assigned colors.
4. Players emit move updates to Firestore; opponent client receives update, validates locally, and visually moves the piece.
