# 🗺️ Last Pawn Development Roadmap

This document outlines the phased development roadmap for **Last Pawn** as it evolves into a premier **Grandmaster Chess Platform**.

---

## 🎯 Phase 1: Core Foundation & Local Gameplay (COMPLETED)
- [x] Create project documentation and architectural specifications (`SCREENS.md`, `ARCHITECTURE.md`).
- [x] Create pure Dart Chess Engine in `lib/core/engine/` (move generation, FEN parser, check/checkmate rules).
- [x] Build core theme system (`AppColors` Gold, Ivory, Dark Canvas).
- [x] Implement interactive `ChessBoardWidget` with tap-to-move & legal target indicators.
- [x] Build Pass & Play (Local PvP) screen with board auto-flip, dual 10-min countdown timers, and SAN move history.

---

## 🚀 Phase 2: Python Flask Backend & Stockfish Integration (COMPLETED)
- [x] Configure Python Flask backend in Docker container hosted on Hugging Face Spaces (`https://tempo127-lastpawn.hf.space`).
- [x] Implement in-memory WebSocket room manager (`rooms.py`) for room code generation (`PAWN-XXXXXX`) and live move relays.
- [x] Integrate C++ Stockfish UCI engine (`engine.py`) for multi-level bot moves.
- [x] Implement post-game PGN Stockfish analysis endpoint with Centipawn Loss (CPL) and move classification (`BEST`, `BLUNDER`, etc.).
- [x] Build Flutter `ChessApiService` (HTTP REST) and `PvPSocketService` (Socket.IO WebSockets).
- [x] Build `OnlinePvPScreen` with room creation/joining and real-time move sync.
- [x] Build `BotScreen` with Stockfish difficulty selector (`EASY`, `MEDIUM`, `HARD`, `GM`).

---

## 📱 Phase 3: Platform Architecture & P0/P1 Core Screens (CURRENT TARGET)

### **P0: MVP Platform Core**
- [ ] Implement **4-Tab Bottom Navigation Bar Shell** (`Play`, `Learn`, `Stats`, `Profile`).
- [ ] Build **Player Profile Screen** (`lib/screens/profile/profile_screen.dart`): Avatar, username, Player ID, Elo rating, rank badge.
- [ ] Build **Match History List Screen** (`lib/screens/stats/match_history_screen.dart`): Chronological game records with win/loss badges and Elo deltas.
- [ ] Build **Settings Screen** (`lib/screens/settings/settings_screen.dart`): Theme selector (Gold/Ivory, Wood, Dark), piece sets, sound/haptic toggles.

### **P1: Match Review & Competitiveness**
- [ ] Build **Interactive Match Replay Screen** (`lib/screens/stats/match_replay_screen.dart`): Move stepper controls (`<<`, `<`, `>`, `>>`), advantage eval bar graph, and move quality badges.
- [ ] Build **Performance Analytics Screen**: Elo rating line graph, win/loss pie chart, White vs Black win percentages.
- [ ] Build **Global & Friends Leaderboards Screen**: Top 100 players list ranked by Elo and win streaks.

---

## 🧩 Phase 4: Training & Feature Expansion (FUTURE)

### **P2: Tactics & Improvement**
- [ ] Build **Daily Tactical Puzzles Screen**: Solve mate-in-1/2/3 and tactical combinations with daily streak tracking.
- [ ] Build **Opening Explorer Screen**: Interactive opening database with move statistics and Stockfish practice mode.

### **P3: Academy & Community**
- [ ] Build **Chess Academy Screen**: Interactive lessons from fundamentals to endgame mastery.
- [ ] Add **Friends & Match Rematch**: Challenge online friends and send direct match invitations.
