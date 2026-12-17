# 🗺️ Last Pawn Development Roadmap

---

## 🎯 Phase 1: Core Foundation & Local PvP (Current Phase)
- [x] Create project documentation and architectural specifications.
- [ ] Clean up Flutter boilerplate in `lib/main.dart`.
- [ ] Implement core theme tokens (Ivory, Gold, Dark Canvas) in `lib/core/theme/`.
- [ ] Build pure Dart Chess Logic module (FEN parsing, move generation, rules).
- [ ] Develop interactive `ChessBoardWidget` with drag-and-drop & tap interaction.
- [ ] Build Local Pass & Play game loop (alternating turns, board auto-flip).
- [ ] Add dual player countdown clocks with time increment support.
- [ ] Implement captured pieces tally and move history panel.

---

## 🌐 Phase 2: Online Multiplayer PvP
- [ ] Configure Firebase project and FlutterFire integration.
- [ ] Build Firestore `/matches/{matchId}` repository for real-time document streaming.
- [ ] Create Matchmaking Lobby UI (Create Room & Join via 6-digit Code).
- [ ] Implement seat assignment (White vs. Black orientation).
- [ ] Add reconnection logic and disconnect grace periods.

---

## 🤖 Phase 3: Bot Engine Integration
- [ ] Package C++ Neural Engine with UCI REST/WebSocket wrapper.
- [ ] Deploy microservice container to Hugging Face Spaces / AWS.
- [ ] Implement `BotApiClient` in Flutter.
- [ ] Build "Play vs Bot" difficulty selector (Easy, Medium, Grandmaster).
- [ ] Connect bot move engine to board UI.

---

## 🚀 Phase 4: Polish & Production Release
- [ ] Add wooden piece movement sounds and haptic feedback.
- [ ] Build post-match game analysis board.
- [ ] Perform UI responsiveness testing across phones, tablets, and web.
- [ ] Write unit tests for chess move generator and widget integration tests.
- [ ] Final release build & deployment.
