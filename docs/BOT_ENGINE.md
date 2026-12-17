# 🤖 Neural Bot Engine Architecture

*Note: The Bot Engine will be integrated in Phase 3 following the complete implementation of the PvP system.*

---

## 1. Engine Architecture Overview

The **Last Pawn Bot Engine** is a high-performance C++ chess engine powered by a neural evaluation network and a tree-search algorithm.

```mermaid
flowchart LR
    A[Flutter App] -->|HTTP POST /api/v1/move| B[Microservice Endpoint]
    B -->|UCI Protocol: position fen ... / go| C[C++ UCI Neural Engine]
    C -->|Minimax / MCTS + Neural Eval| C
    C -->|UCI Response: bestmove e2e4| B
    B -->|JSON Response: { bestMove: 'e2e4' }| A
```

---

## 2. Core Engine Components

### A. Universal Chess Interface (UCI) Protocol
The engine strictly implements standard UCI protocol commands:
- `uci`: Initializes engine identity and options.
- `isready`: Verifies engine readiness.
- `position fen <fen_string>`: Sets the internal board position.
- `go depth <d> movetime <ms>`: Triggers move calculation.
- `bestmove <move>`: Emits the chosen best move in Long Algebraic Notation (LAN).

### B. Neural Evaluator
Instead of legacy hand-crafted evaluation tables, the engine uses a trained Neural Network to score positions based on piece coordination, king safety, pawn structure, and spatial dominance.

### C. Search Optimization
- Alpha-Beta Pruning with Transposition Tables.
- Move Ordering (Principal Variation Move, Killer Moves, MVV-LVA).
- Quiescence Search to prevent tactical horizon effects.

---

## 3. Remote Microservice API

Because mobile hardware is constrained when running deep tree searches, the engine is packaged inside a lightweight C++ wrapper microservice (hosted on Hugging Face Spaces or AWS EC2).

### API Specification

#### Request: `POST /api/v1/move`
```json
{
  "fen": "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1",
  "difficulty": "medium",
  "timeLimitMs": 1000
}
```

#### Response: `200 OK`
```json
{
  "bestMove": "e7e5",
  "evaluation": "+0.15",
  "depth": 14,
  "nodesSearched": 452000
}
```
