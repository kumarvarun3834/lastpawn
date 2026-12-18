# LastPawn Local SQLite Storage Architecture (`sql_storage.md`)

This document defines the local in-app SQLite database architecture implemented via `sqflite` for offline data storage, match caching, and local game history management in **LastPawn**.

---

## 1. Database Overview

* **Database File Name:** `lastpawn_local.db`
* **Library:** `sqflite` & `path`
* **Access Pattern:** Singleton (`DatabaseHelper`) ensuring thread-safe, single-instance connection management across the app lifecycle.

---

## 2. Database Schema & Tables

### 2.1 `local_matches` Table
Stores offline match history, pass-and-play games, and local bot matches played on the device.

* **SQL Definition:**
```sql
CREATE TABLE local_matches (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  opponent TEXT NOT NULL,
  result TEXT NOT NULL,
  pgn TEXT NOT NULL,
  timeControl TEXT NOT NULL,
  date TEXT NOT NULL
);
```

#### Field Specifications

| Column Name | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | `INTEGER` | `PRIMARY KEY AUTOINCREMENT` | Auto-incrementing primary key identifier |
| `opponent` | `TEXT` | `NOT NULL` | Name of opponent or AI bot level |
| `result` | `TEXT` | `NOT NULL` | Outcome (`VICTORY`, `DEFEAT`, `DRAW`) |
| `pgn` | `TEXT` | `NOT NULL` | Portable Game Notation (PGN) record of moves |
| `timeControl` | `TEXT` | `NOT NULL` | Time control format (e.g. `"10+0 Local"`, `"VS Bot"`) |
| `date` | `TEXT` | `NOT NULL` | Human-readable date string (e.g. `"Today, 14:20"`) |

---

## 3. `DatabaseHelper` Service API (`lib/core/services/database_helper.dart`)

```dart
class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  // Returns active singleton database connection
  Future<Database> get database async;

  // Inserts a local match record
  Future<int> insertLocalMatch({
    required String opponent,
    required String result,
    required String pgn,
    required String timeControl,
    required String date,
  });

  // Retrieves all local matches ordered by most recent first
  Future<List<Map<String, dynamic>>> getLocalMatches();

  // Clears all stored local matches
  Future<void> clearLocalMatches();
}
```

---

## 4. Data Storage & Retrieval Workflow

```
[Local Match Concludes] ──► DatabaseHelper.insertLocalMatch(...)
                                    │
                                    ▼
                         [SQLite: lastpawn_local.db]
                         Table: local_matches
                                    │
                                    ▼
[Match History UI]  ◄─── DatabaseHelper.getLocalMatches()
```
