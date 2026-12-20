# LastPawn Bot Personalities & Stockfish Engine Specification (`botpersonalities.md`)

This document defines the bot personalities, Elo rating limits, Stockfish UCI search parameters, thinking delay ranges, and tactical playstyles in **LastPawn**.

---

## 1. Bot Personalities Matrix

| Personality | Difficulty Key | Target Elo | Depth | Thinking Delay | Stockfish UCI Config | Playstyle & Characteristics |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Novice** | `"easy"` | **800 Elo** | 4 | `0.6s - 1.0s` | `UCI_LimitStrength: true`, `UCI_Elo: 800` | Casual and forgiving. Focuses on basic piece development with occasional tactical oversights. |
| **Intermediate** | `"medium"` | **1400 Elo** | 8 | `0.8s - 1.3s` | `UCI_LimitStrength: true`, `UCI_Elo: 1400` | Balanced and solid. Follows classic opening principles, punishes major blunders, and plays steady positions. |
| **Expert** | `"hard"` | **2000 Elo** | 14 | `1.0s - 1.6s` | `UCI_LimitStrength: true`, `UCI_Elo: 2000` | Aggressive and tactical. Calculates deep combinations, coordinates pieces relentlessly, and exploits minor inaccuracies. |
| **Grandmaster** | `"grandmaster"` | **2800+ Elo** | 20 | `1.2s - 2.0s` | `UCI_LimitStrength: false` (Full Engine) | Unforgiving engine master. Plays optimal Stockfish UCI lines with perfect endgame conversion and zero blunders. |

---

## 2. Engine API Request & Response Specification

### Request (`POST /api/v1/bot/move`)
```json
{
  "fen": "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1",
  "difficulty": "medium",
  "timeLimitMs": 800
}
```

### Response `200 OK`
```json
{
  "bestMove": "e7e6",
  "san": "e6",
  "fen": "rnbqkbnr/pppp1ppp/4p3/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2",
  "isCheckmate": false,
  "isDraw": false
}
```

---

## 3. Implementation Details (`backend/engine.py`)

1. **Elo Skill Level Limiting:**
   Stockfish UCI engine parameters `UCI_LimitStrength` and `UCI_Elo` are configured dynamically per request to ensure the bot matches the selected personality rating.

2. **Human-like Thinking Delays:**
   A randomized delay between `0.6s` and `1.3s` is applied to eliminate instant robotic moves and simulate real human thought process.

3. **Tactical Fallback System:**
   If the engine is initializing or running in a fallback environment without Stockfish, the engine selects randomized legal moves (prioritizing captures and checks) to guarantee non-repetitive play.
