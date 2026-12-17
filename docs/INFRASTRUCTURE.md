# ☁️ Infrastructure & Deployment

This document outlines the cloud deployment architecture and zero-cost strategy for **Last Pawn**.

---

## 1. Hybrid Hosting Architecture

```mermaid
graph LR
    FlutterApp[Flutter Client App] <-->|Real-Time WS (Live Moves & Bot)| HFSpace[Hugging Face Space - Node.js/C++ WS Microservice]
    FlutterApp -->|Single Write on Game Over| Firestore[(Firebase Firestore Archive)]
```

---

## 2. Real-time Microservice (Hugging Face Space)

- **Role**: Manages active match rooms in-memory (`Map<RoomId, RoomState>`), relays live WebSocket moves, and runs the C++ UCI Neural Bot engine.
- **Cost**: 100% Free CPU Tier with 16GB RAM.
- **Latency**: Sub-10ms move broadcasting with zero database dependency.

---

## 3. Firebase Firestore (Archive Only)

- **Role**: Stores completed match summaries (PGN, moves, winner, duration).
- **Cost Efficiency**: 
  - **0 Writes** during gameplay.
  - **1 Write** per completed match.
  - Stays well below 1% of the 20,000 daily free write allowance even with thousands of active players!
