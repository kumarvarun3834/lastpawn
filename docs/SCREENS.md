# 📱 Last Pawn - Application Screens & Platform Architecture Specification

This document details the complete screen catalogue, navigation structure, and UI specs for **Last Pawn** — expanding it from a basic chessboard UI into a full **Grandmaster Chess Platform**.

---

## 🗺️ 4-Tab Bottom Navigation Architecture

Last Pawn utilizes a 4-tab bottom navigation bar for clean, organized access across all gameplay, training, analytics, and identity features:

```mermaid
flowchart TD
    AppRoot["LastPawn App Root Shell"] --> BottomNav["4-Tab Navigation Bar"]
    
    subgraph Tab1 ["Tab 1: Play"]
        Dashboard["Dashboard Hub"]
        LocalPvP["Pass & Play (Local)"]
        OnlinePvP["Online Multiplayer (WS)"]
        BotMatch["Play vs Stockfish AI"]
    end

    subgraph Tab2 ["Tab 2: Learn & Train"]
        PuzzlesHub["Daily Tactics & Puzzles"]
        Openings["Opening Explorer"]
        Academy["Chess Academy Tutorials"]
    end

    subgraph Tab3 ["Tab 3: Stats & Replay"]
        MatchHistory["Match History List"]
        MatchReplay["Interactive Replay & Stockfish Analysis"]
        StatsOverview["Performance Analytics & Elo Graph"]
    end

    subgraph Tab4 ["Tab 4: Profile & Settings"]
        PlayerProfile["Player Profile & Achievements"]
        Leaderboard["Global & Friends Leaderboard"]
        SettingsScreen["Settings & Customization"]
        LegalAbout["About & Legal Docs"]
    end

    BottomNav --> Tab1
    BottomNav --> Tab2
    BottomNav --> Tab3
    BottomNav --> Tab4
```

---

## 📺 Detailed Screen Specifications

### 🎮 TAB 1: PLAY

#### 1. Main Dashboard (`lib/screens/dashboard/dashboard_screen.dart`)
- **Purpose**: Central match launcher and mode selector.
- **UI Components**:
  - Hero Brand Header: Glowing Gold Knight Emblem with subtitle *Grandmaster Real-time Chess Platform*.
  - **Game Mode Cards**:
    1. ⚔️ **Pass & Play (Local PvP)**: Offline 1v1 on shared device screen.
    2. 🌐 **Online Multiplayer**: Real-time 1v1 via 6-digit room code (`PAWN-XXXXXX`).
    3. 🤖 **Play vs Stockfish Bot**: Challenge Stockfish Neural Engine (Easy to GM).

#### 2. Local Pass & Play PvP (`lib/screens/pvp/local/local_pvp_screen.dart`)
- **Purpose**: Offline 1v1 match on a single device screen.
- **UI Components**:
  - Dual Player Header Widgets (Names, Timers, Captured Pieces).
  - Interactive 8x8 Chess Board Widget with valid target dots and check glow.
  - Auto-flip board toggle & game reset actions.
  - SAN Move History Strip.

#### 3. Online Multiplayer Lobby & Game (`lib/screens/pvp/online/online_pvp_screen.dart`)
- **Purpose**: Live online PvP over WebSocket connection.
- **UI Components**:
  - **Lobby View**: Display name input, "Create Room Code", copy code action, 6-digit join code input.
  - **Game View**: Real-time 3-point move verification, turn indicator, forfeit/resign action, checkmate dialog.

#### 4. Play vs Stockfish Bot (`lib/screens/bot/bot_screen.dart`)
- **Purpose**: Single-player match against Python Flask + Stockfish UCI backend.
- **UI Components**:
  - Difficulty Selector Dropdown: `EASY (800)`, `MEDIUM (1400)`, `HARD (2000)`, `GM (2800+)`.
  - Stockfish thinking spinner overlay while backend calculates move.

---

### 🧩 TAB 2: LEARN & TRAIN

#### 5. Daily Tactical Puzzles Screen (`lib/screens/learn/puzzles_screen.dart`)
- **Purpose**: Sharpen tactical vision through daily puzzle challenges.
- **UI Components**:
  - Daily Streak & Puzzle Rating counter.
  - Puzzle Categories: Mate in 1/2/3, Pins, Forks, Skewers.
  - "Hint" and "Retry" buttons.

#### 6. Opening Explorer Screen (`lib/screens/learn/opening_explorer_screen.dart`)
- **Purpose**: Study and practice popular opening trees.
- **UI Components**:
  - Interactive opening tree (Ruy Lopez, Sicilian Defense, Italian Game, French Defense).
  - White vs Black win rate percentage statistics per move.
  - "Practice vs Stockfish" action button from any position.

#### 7. Chess Academy Screen (`lib/screens/learn/academy_screen.dart`)
- **Purpose**: Guided interactive lessons for beginners to advanced players.
- **UI Components**:
  - Lesson Progress Track: Fundamentals -> Tactics -> Endgame Mastery.
  - Interactive board prompts ("Move Knight to fork Queen & Rook").

---

### 📊 TAB 3: STATS & REPLAY

#### 8. Match History List (`lib/screens/stats/match_history_screen.dart`)
- **Purpose**: Chronological record of completed games.
- **UI Components**:
  - Filter chips: All, Online, Bot, Local.
  - Match Cards: Opponent name, Outcome Badge (Win/Loss/Draw), Rating Delta (`+12 Elo`), Time Control, Date.
  - "View & Analyze" button on each card.

#### 9. Interactive Match Replay & Analysis (`lib/screens/stats/match_replay_screen.dart`)
- **Purpose**: Revisit completed matches move-by-move with Stockfish analysis.
- **UI Components**:
  - Step-forward / Step-backward navigation controls (`<<`, `<`, `>`, `>>`).
  - Advantage Eval Bar Graph (White vs Black score across turn numbers).
  - Centipawn Loss (CPL) and Move Quality Badges (`Brilliant !!`, `Best ★`, `Inaccuracy ?!`, `Blunder ??`).
  - Copy PGN / FEN buttons.

#### 10. Performance Analytics Screen (`lib/screens/stats/stats_overview_screen.dart`)
- **Purpose**: Detailed performance graphs and stats.
- **UI Components**:
  - Elo Rating Progression Line Chart.
  - Win/Loss/Draw donut chart.
  - White vs Black win percentage breakdown.

---

### 👤 TAB 4: PROFILE & SETTINGS

#### 11. Player Profile Screen (`lib/screens/profile/profile_screen.dart`)
- **Purpose**: Identity and user progression.
- **UI Components**:
  - Player Avatar, Display Name, Player ID (`#PAWN-9921`).
  - Current Elo, Highest Elo, Global Rank badge.
  - Unlockable Achievement Badges (e.g., *Checkmate Master*, *First Victory*, *100 Games Played*).

#### 12. Global & Friends Leaderboards (`lib/screens/profile/leaderboard_screen.dart`)
- **Purpose**: Competitive social rankings.
- **UI Components**:
  - Tabs: Global Top 100, Friends, Weekly Win Streak.
  - Ranked list with player avatars, ratings, and rank badges (Gold, Silver, Bronze).

#### 13. Settings Screen (`lib/screens/settings/settings_screen.dart`)
- **Purpose**: Customize app preferences.
- **UI Components**:
  - Board Theme Selector: Gold/Ivory, Classic Wood, Midnight Dark, Neon.
  - Piece Set Selector: Staunton, Modern Vector, Retro.
  - Audio & Haptics Toggles.
  - Account Sign-in / Guest Upgrade button.
