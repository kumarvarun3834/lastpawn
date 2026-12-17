# ☁️ Infrastructure & Deployment

This document outlines the cloud deployment architecture, security model, and zero-cost strategy for **Last Pawn**.

---

## 1. Hybrid Hosting Architecture

```mermaid
graph LR
    FlutterApp["Flutter Client App"] <-->|Real-Time WS| HFSpace["Hugging Face Space - Node.js/C++ WS Microservice"]
    HFSpace -->|1x Secure Write on Game Over| Firestore[("Firebase Firestore Archive")]
```

---

## 2. Real-time Microservice (Hugging Face Space)

- **Role**: Manages active match rooms in-memory (`Map<RoomId, RoomState>`), relays live WebSocket moves, and runs the C++ UCI Neural Bot engine.
- **Cost**: 100% Free CPU Tier with 16GB RAM.
- **Latency**: Sub-10ms move broadcasting with zero database dependency.
- **Security**: Holds the Firebase Service Account Secret Key and writes match archives securely.

---

## 3. Firebase Firestore (Archive & Auto-Deletion Strategy)

### Security & Anti-Spoofing
- **Server-Only Writes**: Match archives are written directly by the Hugging Face WebSocket server using the Firebase Admin SDK.
- **Client Security Rules**: Clients are granted `read-only` access to match archives. Clients cannot create, modify, or delete match records, preventing fake win claims or database write spam.

### 20,000 Matches/Day Zero-Cost Strategy
1. **0 Writes During Gameplay**: All move exchanges are in-memory.
2. **1 Write Per Completed Match**: 20,000 daily free Firestore writes = **20,000 completed matches per day**.
3. **Automatic TTL (Time-To-Live) Deletion**:
   - Each archive document includes `expireAt = timestamp + 24 hours`.
   - Firestore's built-in TTL policy deletes expired documents automatically without consuming write quotas or exceeding 1 GB storage limits.
4. **Device PGN Storage**: The Flutter app caches completed game PGNs in local storage (`SharedPreferences` / Hive / SQLite) so users can view match history offline anytime.
