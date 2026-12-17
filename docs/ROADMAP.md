# 🗺️ Last Pawn Development Roadmap

---

## 🎯 Phase 1: Core Foundation & Local PvP (COMPLETED)
- [x] Create project documentation and architectural specifications.
- [x] Create `SCREENS.md` detailing all 10 application screens & navigation flow.
- [x] Create `WEBSOCKET_PVP_WORKFLOW.md` for real-time WebSocket protocol & event frames.
- [x] Clean up Flutter boilerplate in `lib/main.dart`.
- [x] Implement core theme tokens (Ivory, Gold, Dark Canvas) in `lib/core/theme/`.
- [x] Build pure Dart Chess Logic module in `lib/core/engine/`.
- [x] Build modular UI screens & widgets in `lib/screens/`.
- [x] Develop interactive `ChessBoardWidget` with tap-to-move & legal move dots.
- [x] Build Local Pass & Play game loop (alternating turns, board auto-flip).
- [x] Add dual player countdown clocks with 10-min default.
- [x] Implement captured pieces tally and SAN move history strip.

---

## 🌐 Phase 2: Online Multiplayer PvP (Next Target)
- [ ] Implement `WebSocketClient` service in Flutter (`lib/core/network/`).
- [ ] Build HF Space WebSocket Server in `hf-space/` (`server.js`).
- [ ] Create Online PvP Room Lobby UI (Create Room & Join via 6-digit Code `PAWN-892134`).
- [ ] Implement live move exchange sequence and server turn validation.
- [ ] Add player disconnect grace period (30s countdown timer) & reconnection.
- [ ] Implement single Firebase Firestore write on match completion (`/archives/{matchId}`).

---

## 🤖 Phase 3: Bot Engine Integration
- [ ] Package C++ Neural Engine with UCI REST/WebSocket wrapper in `hf-space/`.
- [ ] Deploy microservice container to Hugging Face Spaces.
- [ ] Implement `BotApiClient` in Flutter.
- [ ] Build "Play vs Bot" difficulty selector (Novice, Intermediate, Grandmaster).
- [ ] Connect bot move engine to board UI.

---

## 🚀 Phase 4: Polish & Production Release
- [ ] Add wooden piece movement sounds and haptic feedback.
- [ ] Build post-match game analysis board.
- [ ] Perform UI responsiveness testing across phones, tablets, and web.
- [ ] Write unit tests for chess move generator and widget integration tests.
- [ ] Final release build & deployment.
