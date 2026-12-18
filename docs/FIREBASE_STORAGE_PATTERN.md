# LastPawn Firebase Data Storage Pattern & Architecture

This document defines the **Cloud Firestore** database schema, field ownership breakdown (User-Managed vs Backend-Managed), Security Rules, and index specifications for **LastPawn**.

---

## 1. Field Ownership & Management Breakdown

To ensure security, data integrity, and prevent score tampering:
* **Firebase Auth Managed:** `uid` (Automatically generated upon authentication).
* **User-Managed Fields (Editable by User):** `name`, `username`, `bio`, `avatarUrl`.
* **Backend-Managed Stats (Read-Only for Client User):** `elo`, `rank`, `totalMatches`, `wins`, `losses`, `winRate`, `createdAt`, `updatedAt`.
* **Match History Storage:** Normalized reference storage (`users/{uid}/matches/{matchId}` stores ONLY a reference pointer; full summary and moves are stored in `matches/{matchId}`).

---

## 2. Detailed Collection Schemas

### 2.1 User Profiles Collection (`users/{uid}`)
Primary document containing player identity, user handle, Elo rating, rank tier, and career statistics.

* **Path:** `/users/{uid}`
* **Document ID:** Firebase Auth User ID (`uid`)

#### Schema Definition (JSON Sample)
```json
{
  "uid": "abc123xyz_user_id",
  "name": "John Doe",
  "username": "player_abc123",
  "bio": "Chess enthusiast climbing the ranks",
  "avatarUrl": "https://example.com/avatar.jpg",
  "elo": 1200,
  "rank": "UNRANKED",
  "totalMatches": 0,
  "wins": 0,
  "losses": 0,
  "winRate": "0.0%",
  "createdAt": "2025-02-23T12:00:00Z",
  "updatedAt": "2025-02-23T15:30:00Z"
}
```

#### Field Specifications

| Field Name | Category | Type | Description |
| :--- | :--- | :--- | :--- |
| `uid` | **Firebase Auth** | `String` | Firebase Auth UUID |
| `name` | **User Managed** | `String` | Display Name (Editable by User) |
| `username` | **User Managed** | `String` | Unique Handle / Handle (Editable by User, e.g. `player_abc123`) |
| `bio` | **User Managed** | `String` | Personal bio (Editable by User) |
| `avatarUrl` | **User Managed** | `String` | Profile photo / avatar URL (Editable by User) |
| `elo` | **Backend Managed** | `Number (int)` | Player's Elo rating (Clamped 400 - 3500) |
| `rank` | **Backend Managed** | `String` | Rank Tier (`UNRANKED`, `SILVER I`, `GOLD II`, `DIAMOND`, `MASTER`, `GRANDMASTER`) |
| `totalMatches` | **Backend Managed** | `Number (int)` | Total completed games |
| `wins` | **Backend Managed** | `Number (int)` | Total victories |
| `losses` | **Backend Managed** | `Number (int)` | Total defeats |
| `winRate` | **Backend Managed** | `String` | Calculated win percentage string (e.g. `"0.0%"`) |
| `createdAt` | **Backend Managed** | `Timestamp` | Profile creation server timestamp |
| `updatedAt` | **Backend Managed** | `Timestamp` | Last profile update server timestamp |

---

### 2.2 User Match History Sub-Collection (`users/{uid}/matches/{matchId}`)
Contains ONLY reference pointers to global match documents in `/matches/{matchId}` (NO DUPLICATE DATA).

* **Path:** `/users/{uid}/matches/{matchId}`
* **Document ID:** `matchId` (Matches global `matches/{matchId}`)

#### Schema Definition (JSON Sample)
```json
{
  "matchId": "match_9012",
  "matchRef": "/matches/match_9012",
  "timestamp": "2025-02-23T14:20:00Z"
}
```

---

### 2.3 Global Match Collection (`matches/{matchId}`)
Global collection storing complete match result summaries and player move history.

* **Path:** `/matches/{matchId}`
* **Document ID:** Auto-generated Firestore ID

#### Match Summary Schema Definition (JSON Sample)
```json
{
  "matchId": "match_9012",
  "whiteUid": "abc123xyz_user_id",
  "blackUid": "def456uvw_user_id",
  "whitePlayer": "Player 1",
  "blackPlayer": "Player 2",
  "winner": "white",
  "reason": "checkmate",
  "timeControl": "10+0",
  "finalFen": "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1",
  "pgn": "1. e4 e5 2. Nf3 Nc6",
  "totalMoves": 4,
  "timestamp": "2025-02-23T14:20:00Z"
}
```

#### Moves Sub-Collection (`matches/{matchId}/moves/{moveNumber}`)
* **Path:** `/matches/{matchId}/moves/{moveNumber}`

```json
{
  "moveNumber": 1,
  "playerUid": "abc123xyz_user_id",
  "san": "e4",
  "uci": "e2e4",
  "fen": "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1",
  "timestamp": "2025-02-23T14:20:05Z"
}
```

---

## 3. Production Security Rules (`firestore.rules`)

Enforces that authenticated users can modify **only** their own user-managed fields (`name`, `username`, `bio`, `avatarUrl`) and cannot alter their `elo`, `wins`, `losses`, or `totalMatches` directly.

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Helper function to check if request updates ONLY user-managed fields
    function onlyUpdatingUserFields() {
      return request.resource.data.diff(resource.data).affectedKeys()
        .hasOnly(['name', 'username', 'bio', 'avatarUrl', 'updatedAt']);
    }

    // User Profile Rules
    match /users/{userId} {
      allow read: if true; // Public profiles and leaderboard reading
      allow create: if request.auth != null && request.auth.uid == userId;
      allow update: if request.auth != null 
                    && request.auth.uid == userId 
                    && onlyUpdatingUserFields();
      allow delete: if false;

      // User Match History Sub-collection Rules (Reference pointers)
      match /matches/{matchId} {
        allow read: if request.auth != null && request.auth.uid == userId;
        allow create: if false; // Reference records created by backend server/helper
        allow update, delete: if false;
      }
    }

    // Global Matches Rules
    match /matches/{matchId} {
      allow read: if true;
      allow create: if false; // Server backend managed
      allow update, delete: if false;

      // Moves Sub-collection Rules
      match /moves/{moveNumber} {
        allow read: if true;
        allow create, update, delete: if false; // Server backend managed
      }
    }
  }
}
```

---

## 4. Required Firestore Indexes

1. **Username Availability Index:**
   - Collection: `users`
   - Fields: `username` (ASCENDING)
   - Scope: Collection

2. **Leaderboard Index:**
   - Collection: `users`
   - Fields: `elo` (DESCENDING), `updatedAt` (DESCENDING)
   - Scope: Collection

3. **User Match History Timeline Index:**
   - Sub-collection: `matches`
   - Fields: `timestamp` (DESCENDING)
   - Scope: Collection Group
