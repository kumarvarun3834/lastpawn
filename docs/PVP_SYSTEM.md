# ⚔️ Player vs Player (PvP) System Specification

The PvP system is the foundational module of **Last Pawn**, enabling both offline same-device competition and online real-time multiplayer.

---

## 1. Local Pass & Play Mode

### Overview
Local Pass & Play allows two human players to play on a single shared device screen.

### Features
- **Alternating Turn Enforcement**: Input is locked for the non-active player's pieces.
- **Clock Manager**: Two independent timers (White and Black) counting down based on the selected time format (e.g., Blitz `3|2`, Rapid `10|0`, Custom).
- **Captured Piece Tracker**: Displays material count and point lead (e.g., `+3` for White) at the top/bottom player headers.
- **Board Orientation Options**:
  - *Fixed View*: White remains at the bottom throughout the match.
  - *Auto-Flip View*: The board rotates 180 degrees automatically at the end of each turn.

---

## 2. Online Multiplayer Mode

### Overview
Online PvP enables remote players to connect via room codes and play in real time with synchronized game state.

### Firestore Database Schema

To minimize database writes and stay well within free-tier quotas (50,000 reads / 20,000 writes daily), each match is stored as a single lightweight document in the `matches` collection.

#### Document Path: `/matches/{matchId}`

```json
{
  "matchId": "Pawn-789234",
  "status": "active",
  "createdById": "user_white_abc",
  "whitePlayer": {
    "uid": "user_white_abc",
    "displayName": "GrandmasterX",
    "connected": true
  },
  "blackPlayer": {
    "uid": "user_black_xyz",
    "displayName": "KnightRider",
    "connected": true
  },
  "currentTurn": "W",
  "fen": "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1",
  "lastMove": {
    "from": "e2",
    "to": "e4",
    "san": "e4"
  },
  "clocks": {
    "whiteTimeMs": 600000,
    "blackTimeMs": 600000,
    "lastTurnTimestamp": 1765980000000
  },
  "winner": null,
  "endReason": null
}
```

---

## 3. Room Lifecycle & State Machine

```mermaid
stateDiagram-v2
    [*] --> LOBBY_CREATED: Host generates 6-digit code
    LOBBY_CREATED --> MATCH_ACTIVE: Opponent enters code & joins
    MATCH_ACTIVE --> TURN_WHITE: White's turn
    TURN_WHITE --> TURN_BLACK: White plays legal move
    TURN_BLACK --> TURN_WHITE: Black plays legal move
    MATCH_ACTIVE --> GAME_OVER: Checkmate / Resignation / Timeout / Draw
    GAME_OVER --> [*]
```

### Connection & Disconnect Handling
- **Heartbeat Listener**: Monitors `connected` status. If a player disconnects, a 30-second reconnection timer begins before declaring victory by abandonment.
- **Latency Compensation**: Clocks are recalculated using server timestamps (`lastTurnTimestamp`) to eliminate client-side lag exploitation.
