# 📱 Last Pawn - Application Screens Specification

This document lists all the screens, views, and dialog modals required for the **Last Pawn** chess application, detailing their UI elements, state requirements, and layout structure.

---

## 🗺️ Screen Navigation Flow

```mermaid
flowchart TD
    Splash[01. Splash Screen] --> Home[02. Dashboard / Home]
    
    Home --> LocalPvP[03. Local Pass & Play PvP Screen]
    Home --> OnlineLobby[04. Online PvP Lobby]
    Home --> BotSetup[06. Bot Difficulty Setup]
    Home --> Settings[09. Settings Modal]
    
    OnlineLobby --> OnlinePvP[05. Online PvP Game Screen]
    BotSetup --> BotGame[07. Bot Game Screen]
    
    LocalPvP --> GameOver[10. Game Over Modal]
    OnlinePvP --> GameOver
    BotGame --> GameOver
    
    GameOver --> Analysis[08. Post-Match Analysis]
    GameOver --> Home
```

---

## 📺 Detailed Screen Catalogue

### 1. Splash & Onboarding Screen (`lib/features/splash/splash_screen.dart`)
- **Purpose**: Initial app launch branding and initialization of assets/services.
- **UI Components**:
  - Centered glowing Gold Knight Logo on Deep Dark Canvas (`#0A0F1A`).
  - Subtle fade-in animation & loading spinner.
  - Title: *Last Pawn* with subtitle *Grandmaster Chess Platform*.
- **Navigation**: Transitions automatically to the Dashboard after initialization.

---

### 2. Main Dashboard & Mode Selection (`lib/features/dashboard/dashboard_screen.dart`)
- **Purpose**: Primary landing hub allowing players to select their desired play mode.
- **UI Components**:
  - Top Navigation Bar: App Title, User Profile Avatar, Quick Settings Icon.
  - **Featured Mode Cards**:
    1. ⚔️ **Local Pass & Play**: Play head-to-head on the same device.
    2. 🌐 **Online Multiplayer**: Real-time 1v1 play via room code or matchmaking.
    3. 🤖 **Play vs Bot**: Play against custom Neural Chess Engine.
  - Recent Games Summary & Daily Chess Puzzle card.

---

### 3. Local Pass & Play PvP Screen (`lib/features/pvp/local/local_pvp_screen.dart`)
- **Purpose**: Full-screen interactive chessboard for 2-player local matches on one device.
- **UI Components**:
  - **Top Player Header**: Opponent Name, Captured Pieces Tally (Ivory), Countdown Clock, Turn Indicator.
  - **Central Chess Board**: 8x8 interactive board with smooth piece drag/tap animations, legal move indicators (gold dots), last move highlight, and king check warning glow.
  - **Bottom Player Header**: Active Player Name, Captured Pieces Tally (Black/Gold), Countdown Clock.
  - **Move History Drawer / SAN Log**: Live algebraic notation list (`1. e4 e5 2. Nf3 Nc6`).
  - **Bottom Control Bar**: Resign, Offer Draw, Flip Board, Sound Toggle, Pause/Restart.

---

### 4. Online PvP Room Lobby (`lib/features/pvp/online/lobby/online_lobby_screen.dart`)
- **Purpose**: Matchmaking screen to create a new room or join an existing game using a code.
- **UI Components**:
  - Tab 1: **Create Match** (Select time control: Blitz `3|2`, Rapid `10|0`, Custom; generate 6-digit room code `PAWN-892134`).
  - Tab 2: **Join Match** (Digit entry keypad for room code, "Join Match" button).
  - Share Link / QR Code generator for quick invites.
  - Waiting Spinner with "Share Invite Code" button.

---

### 5. Online PvP Game Screen (`lib/features/pvp/online/game/online_game_screen.dart`)
- **Purpose**: Real-time synchronized game screen powered by Cloud Firestore.
- **UI Components**:
  - Automatic board orientation based on assigned seat (White at bottom / Black at bottom).
  - Connection status indicator (Green dot for online, Amber for reconnecting).
  - Synchronized server-backed player timers.
  - In-game quick emojis & chat drawer.

---

### 6. Play vs Bot Difficulty Setup (`lib/features/bot/setup/bot_setup_screen.dart`)
- **Purpose**: Configure bot game settings before starting a match against the C++ Neural Engine.
- **UI Components**:
  - **Difficulty Slider**: Novice (ELO 800), Intermediate (ELO 1500), Advanced (ELO 2000), Grandmaster (ELO 2800+).
  - **Color Selection**: Play as White, Black, or Random.
  - **Time Control Selector**: Unlimited, 5 min, 10 min.

---

### 7. Bot Game Screen (`lib/features/bot/game/bot_game_screen.dart`)
- **Purpose**: Interactive game screen against the Neural AI Engine.
- **UI Components**:
  - Engine evaluation bar (Gold/Dark side bar showing current centipawn / mate advantage).
  - Engine thinking indicator ("Bot is calculating depth 16...").
  - "Take Back Move" and "Hint" action buttons.

---

### 8. Post-Match Analysis & Replay (`lib/features/analysis/analysis_screen.dart`)
- **Purpose**: Review completed games move-by-move.
- **UI Components**:
  - Move slider / Stepper controls (`<<`, `<`, `>`, `>>`).
  - FEN exporter and PGN copy button.
  - Accuracy graphs and blunder detection highlights.

---

### 9. Settings & Preferences Modal (`lib/features/settings/settings_modal.dart`)
- **Purpose**: Customize app preferences.
- **UI Components**:
  - Board Theme Picker (Classic Wood, Gold/Ivory, Midnight Dark, Neon).
  - Piece Set Selector (Standard Staunton, Neo, Vector).
  - Sound & Haptics Toggles.
  - Auto-flip board toggle for local PvP.

---

### 10. Game Over & Rematch Dialog (`lib/features/shared/dialogs/game_over_dialog.dart`)
- **Purpose**: Modal overlay displayed upon game finish.
- **UI Components**:
  - Result Title: *Checkmate!*, *Stalemate*, *Time Out*, *Resignation*.
  - Winner Trophy / Announcement in Gold.
  - Match Stats (Total Moves, Duration).
  - Buttons: **Rematch**, **Analyze Game**, **Back to Dashboard**.
