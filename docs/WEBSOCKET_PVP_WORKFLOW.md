# ⚡ WebSocket PvP Workflow & Protocol Specification

This document defines the complete real-time WebSocket protocol, message envelope format, in-memory state machine, 3-point move verification, and communication workflow for **Last Pawn**'s Online PvP mode.

---

## 1. Architectural Principles

- **Zero-Latency In-Memory Relay**: All live match interactions (room joining, move validation, clock updates, draws, resignations) occur 100% in-memory within the Hugging Face Space WebSocket server.
- **Zero Database Reads/Writes During Play**: No database queries are performed during a live match.
- **Single Archive Event**: Upon match conclusion (`MATCH_ENDED`), the server securely writes 1 single summary payload to Firebase Firestore for history & replays.
- **3-Point Verification**: Every move is validated by the origin client, verified by the master server, and resynced by the receiver client.

---

## 2. Standard Message Envelope Format

All WebSocket messages exchanged between the Flutter client and the Hugging Face microservice use a uniform JSON structure:

```json
{
  "action": "ACTION_NAME",
  "roomId": "PAWN-892134",
  "senderId": "user_white_992",
  "timestamp": 1765980000000,
  "payload": {}
}
```

---

## 3. Client-to-Server (C2S) Action Catalog

| Action | Description | Payload Parameters |
| --- | --- | --- |
| `CREATE_ROOM` | Host requests creation of a new game room | `{ "timeControl": "10+0", "timeSeconds": 600, "incrementSeconds": 0 }` |
| `JOIN_ROOM` | Opponent joins using a 6-digit room code | `{ "roomCode": "PAWN-892134", "displayName": "GrandmasterX" }` |
| `MAKE_MOVE` | Active player submits an executed move | `{ "from": "e2", "to": "e4", "san": "e4", "fen": "...", "promotion": null }` |
| `OFFER_DRAW` | Player proposes a draw to opponent | `{}` |
| `RESPOND_DRAW` | Opponent accepts or declines draw offer | `{ "accepted": true }` |
| `RESIGN` | Player forfeits the match | `{}` |
| `PING` | Periodic heartbeat for latency & connection tracking | `{}` |
| `RECONNECT` | Re-establishes session after brief disconnect | `{ "playerToken": "token_abc123" }` |

---

## 4. Server-to-Client (S2C) Event Catalog

| Event | Description | Payload Content |
| --- | --- | --- |
| `ROOM_CREATED` | Confirms room creation to host | `{ "roomId": "PAWN-892134", "assignedColor": "W", "playerToken": "..." }` |
| `PLAYER_JOINED` | Notifies host opponent has joined | `{ "opponentName": "KnightRider", "blackToken": "..." }` |
| `MATCH_STARTED` | Broadcasted to both players to start clocks | `{ "initialFen": "...", "currentTurn": "W", "whiteTimeMs": 600000, "blackTimeMs": 600000 }` |
| `MOVE_RELAYED` | Relays validated move & updated clocks | `{ "from": "e2", "to": "e4", "san": "e4", "fen": "...", "nextTurn": "B", "whiteTimeMs": 598000 }` |
| `INVALID_MOVE` | Server rejects illegal move submission | `{ "reason": "King in check", "correctFen": "..." }` |
| `DRAW_OFFERED` | Notifies opponent of incoming draw offer | `{ "offeredBy": "W" }` |
| `OPPONENT_DISCONNECTED` | Starts 30s grace period countdown | `{ "gracePeriodSeconds": 30 }` |
| `OPPONENT_RECONNECTED` | Resumes match following disconnect | `{}` |
| `MATCH_ENDED` | Announces final outcome & archive payload | `{ "winner": "W", "reason": "checkmate", "finalFen": "...", "pgn": "..." }` |

---

## 5. 🛡️ 3-Point Move Verification Architecture

To guarantee instant UI responsiveness while strictly enforcing anti-cheat security and move integrity, every move passes through 3 independent verification points:

```mermaid
flowchart LR
    subgraph Point1 ["1. Client Pre-Check (Origin)"]
        C1["Flutter App (Sender)"] -->|Verify in legalMoves| LocalCheck1["Instant Local Move"]
    end

    subgraph Point2 ["2. Master Server Check (HF Space)"]
        LocalCheck1 -->|C2S: MAKE_MOVE| Server["WebSocket Server"]
        Server -->|Verify turn, FEN & rules| ServerEval["Update Master State"]
    end

    subgraph Point3 ["3. Client Post-Check (Receiver)"]
        ServerEval -->|S2C: MOVE_RELAYED| C2["Flutter App (Receiver)"]
        C2 -->|Verify local FEN vs payload| LocalCheck2["Animate Opponent Move"]
    end
```

### Verification Breakdown

1. **Point 1: Client-Side Pre-Move Check (Origin Device)**
   - **Where**: Sender's Flutter Client (`lib/core/engine/chess_board.dart`).
   - **What**: When a player taps a piece, the local Dart engine calculates `getLegalMoves(square)`. Tapping is permitted ONLY on validated legal squares.
   - **Why**: Delivers instant UI responsiveness and prevents emitting illegal or malformed move packets over the network.

2. **Point 2: Master Server Verification (HF Space Server)**
   - **Where**: Hugging Face WebSocket Server (`server.js`).
   - **What**: The server maintains a master `ChessBoard` state for every active room. Upon receiving `MAKE_MOVE`:
     - Verifies sender token matches `currentTurn`.
     - Validates move legality against the server's master FEN.
     - Recalculates player clocks using server timestamps.
   - **Why**: Anti-cheat shield. Rejects hacked clients, illegal move injections, or out-of-turn attempts. Emits `INVALID_MOVE` if validation fails.

3. **Point 3: Client-Side Post-Relay Validation (Destination Device)**
   - **Where**: Receiver's Flutter Client (`lib/screens/pvp/online/`).
   - **What**: Upon receiving `MOVE_RELAYED`, the receiver's local Dart engine applies the move and verifies its local FEN matches `payload.fen`.
   - **Why**: Guarantees perfect synchronization across devices. If a discrepancy is detected (e.g. dropped packet), the client requests a full state resync (`RESYNC_STATE`).

---

## 6. Complete Sequence Workflows

### A. Match Creation & Room Joining

```mermaid
sequenceDiagram
    autonumber
    participant Host as Player 1 (White)
    participant WS as HF Space WS Server (In-Memory)
    participant Opponent as Player 2 (Black)

    Host->>WS: C2S: CREATE_ROOM { timeControl: "10+0" }
    WS->>WS: Generate code (PAWN-892134), set in-memory Map
    WS-->>Host: S2C: ROOM_CREATED { roomId: "PAWN-892134", assignedColor: "W" }
    
    Note over Host: Displays room code PAWN-892134

    Opponent->>WS: C2S: JOIN_ROOM { roomCode: "PAWN-892134" }
    WS->>WS: Assign opponent to Black, status = ACTIVE
    WS-->>Host: S2C: PLAYER_JOINED { opponentName: "KnightRider" }
    WS-->>Opponent: S2C: ROOM_JOINED { assignedColor: "B" }
    WS-->>Host: S2C: MATCH_STARTED { initialFen: "...", turn: "W" }
    WS-->>Opponent: S2C: MATCH_STARTED { initialFen: "...", turn: "W" }
```

---

### B. In-Game 3-Point Move Exchange Loop

```mermaid
sequenceDiagram
    autonumber
    participant W as White Player (Origin Client)
    participant WS as HF Space WS Server (Master Server)
    participant B as Black Player (Destination Client)

    W->>W: Point 1: Pre-Check local legalMoves & render
    W->>WS: C2S: MAKE_MOVE { from: "e2", to: "e4", san: "e4", fen: "..." }
    WS->>WS: Point 2: Server Master Check (Verify turn & FEN)
    WS-->>B: S2C: MOVE_RELAYED { from: "e2", to: "e4", san: "e4", fen: "...", nextTurn: "B" }
    WS-->>W: S2C: MOVE_CONFIRMED { nextTurn: "B" }
    
    B->>B: Point 3: Post-Check (Validate local FEN vs payload.fen)
    Note over B: Black board animates e2->e4 & starts Black clock
```

---

### C. Game Over & Firebase Match Archiving

```mermaid
sequenceDiagram
    autonumber
    participant Winner as Winning Player
    participant WS as HF Space WS Server
    participant Loser as Losing Player
    participant FS as Firebase Firestore (Archive Only)

    Winner->>WS: C2S: MAKE_MOVE { san: "Qxf7#", fen: "..." }
    WS->>WS: Master Server detects CHECKMATE
    WS->>WS: Mark room status = COMPLETED
    WS-->>Winner: S2C: MATCH_ENDED { winner: "W", reason: "checkmate", pgn: "..." }
    WS-->>Loser: S2C: MATCH_ENDED { winner: "W", reason: "checkmate", pgn: "..." }
    
    WS->>FS: 1x Secure Write via Admin SDK (/archives/PAWN-892134)
    WS->>WS: Purge room from in-memory Map after 60s
```

---

## 7. Disconnect & Reconnect Handling

```mermaid
sequenceDiagram
    autonumber
    participant P1 as Player 1 (White)
    participant WS as HF Space WS Server
    participant P2 as Player 2 (Black)

    Note over P2: Network Connection Drops
    WS->>WS: Detect TCP socket termination for Black
    WS->>WS: Start 30-second Grace Timer
    WS-->>P1: S2C: OPPONENT_DISCONNECTED { gracePeriodSeconds: 30 }

    alt Reconnected within 30 seconds
        P2->>WS: C2S: RECONNECT { playerToken: "token_black_xyz" }
        WS->>WS: Cancel Grace Timer & attach socket
        WS-->>P2: S2C: RECONNECT_SUCCESS { currentFen: "...", turn: "B" }
        WS-->>P1: S2C: OPPONENT_RECONNECTED {}
    else Grace Period Expires
        WS->>WS: Declare White Winner by Abandonment
        WS-->>P1: S2C: MATCH_ENDED { winner: "W", reason: "abandonment" }
    end
```

---

## 8. In-Memory Data Structure (`server.js`)

```javascript
// In-Memory active rooms Map on Hugging Face Space
const activeRooms = new Map();

class GameRoom {
  constructor(roomId, timeControl) {
    this.roomId = roomId; // e.g. "PAWN-892134"
    this.timeControl = timeControl;
    this.status = "LOBBY"; // LOBBY, ACTIVE, COMPLETED
    this.fen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
    this.currentTurn = "W";
    this.whitePlayer = null; // { id, name, socket, token, timeLeftMs }
    this.blackPlayer = null; // { id, name, socket, token, timeLeftMs }
    this.moveHistory = [];
    this.disconnectTimer = null;
  }
}
```
