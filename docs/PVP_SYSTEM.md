# ⚔️ Player vs Player (PvP) System Specification

The PvP system is the core gameplay module of **Last Pawn**, enabling both offline same-device competition and online real-time multiplayer.

---

## 1. Local Pass & Play Mode

### Overview
Local Pass & Play allows two human players to play on a single shared device screen.

### Features
- **Alternating Turn Enforcement**: Input is locked for the non-active player's pieces.
- **Clock Manager**: Two independent timers (White and Black) counting down based on the selected time format (e.g., Blitz `3|2`, Rapid `10|0`, Custom).
- **Captured Piece Tracker**: Displays material count and score differential at the player headers.
- **Board Orientation Options**:
  - *Fixed View*: White remains at the bottom throughout the match.
  - *Auto-Flip View*: The board rotates 180 degrees automatically at the end of each turn.

---

## 2. Online Multiplayer Mode Architecture

### Hybrid In-Memory WebSockets + Firebase Archive

To deliver ultra-low latency while keeping database operations completely free:

1. **Live Gameplay (HF Space WebSockets)**:
   - Match creation (`PAWN-892134`), player joining, FEN moves, and live clocks run **100% in-memory** on the Hugging Face Space Node.js/C++ WebSocket microservice.
   - Zero database reads or writes occur while players are moving.
2. **Secure Match Archiving (Server-Side Firebase Admin SDK)**:
   - When a match ends (Checkmate, Resignation, Timeout), the **Hugging Face WebSocket Server** (not the client) writes **1 single archive record** to Firestore via Firebase Admin SDK.
   - Clients have **0 write access** to Firestore, making score spoofing or fake win injections impossible.

---

## 3. Secure Match Archive Schema & Auto-Deletion (TTL)

#### Collection: `/archives/{matchId}`

```json
{
  "matchId": "PAWN-892134",
  "playedAt": 1765980000000,
  "expireAt": 1766066400000,
  "whitePlayer": "GrandmasterX",
  "blackPlayer": "KnightRider",
  "winner": "white",
  "endReason": "checkmate",
  "totalMoves": 34,
  "finalFen": "r1bqkb1r/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4",
  "pgn": "1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. O-O Nf6 ...",
  "durationSeconds": 482
}
```

### 🧹 Automatic TTL Deletion Policy (24-Hour Retention)
- Each archive document includes an `expireAt` timestamp set to `playedAt + 24 hours`.
- **Firebase Firestore Time-To-Live (TTL)** automatically purges expired archive documents in the background for **$0 cost** and **0 document write quota consumption**.
- **Client Local Caching**: Upon match conclusion, the Flutter app saves the PGN locally to the device's storage so the user can review their game anytime offline.

---

## 4. Room State Machine

```mermaid
stateDiagram-v2
    [*] --> IN_MEMORY_LOBBY: Host generates 6-digit code via WS
    IN_MEMORY_LOBBY --> MATCH_ACTIVE: Opponent joins via WS
    MATCH_ACTIVE --> IN_MEMORY_GAMEPLAY: Real-Time WS Move Exchange
    IN_MEMORY_GAMEPLAY --> GAME_OVER: Checkmate / Resignation / Timeout
    GAME_OVER --> SERVER_SECURE_ARCHIVE: Server writes 1x record via Admin SDK
    SERVER_SECURE_ARCHIVE --> AUTO_TTL_PURGE: Firestore background purge after 24h
    AUTO_TTL_PURGE --> [*]
```
