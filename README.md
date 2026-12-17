# ♟️ Last Pawn

**Last Pawn** is a high-performance, cross-platform chess application built with **Flutter**. Designed with a premium aesthetic (Ivory, Gold & Dark Theme), it features a local and online **Player-vs-Player (PvP)** system, complete move validation, clock management, and integration with a custom **C++ Neural Chess Engine**.

---

## 🌟 Features Overview

- ⚔️ **Player vs Player (PvP) Modes**:
  - **Local Pass & Play**: Play head-to-head on a single device with alternating turns and customizable clocks.
  - **Online Real-Time Multiplayer**: Join or create rooms using 6-digit codes; powered by Hugging Face Space WebSockets (in-memory, sub-10ms latency) and single-write Firebase Firestore match archiving.
- 🤖 **Neural Bot Mode** *(In Development)*:
  - Play against a custom C++ Neural Chess Engine hosted remotely (Hugging Face / AWS EC2) using the UCI protocol.
- 🎨 **Premium UI/UX**:
  - Gold & Ivory theme on a deep dark canvas.
  - Drag-and-drop & tap-to-move board interaction.
  - Legal move indicators, check warning glow, and captured pieces tally.
- ⏱️ **Chess Clocks & Rules**:
  - Bullet, Blitz, Rapid, and Classical time controls with increment options.
  - Full rule enforcement: En Passant, Castling, Pawn Promotion, Checkmate, Stalemate, 50-move rule, and 3-fold repetition.

---

## 🛠️ Technology Stack

| Layer | Technology / Tools |
| --- | --- |
| **Frontend Framework** | [Flutter](https://flutter.dev) (Dart 3.x) |
| **UI Components & Theme** | Material Design 3 + Custom Gold/Ivory styling |
| **Real-time Live Engine (PvP)** | Hugging Face Space WebSockets (In-Memory) |
| **Match Archiving** | [Firebase Cloud Firestore](https://firebase.google.com/docs/firestore) |
| **Engine Backend (Bot)** | Custom C++ Neural Engine (Minimax/MCTS + Neural Evaluator) |
| **Microservice Hosting** | Hugging Face Spaces / AWS EC2 |
| **State Management** | Flutter Riverpod / ValueNotifier State Pattern |

---

## 📁 Project & Documentation Structure

```text
lastpawn/
├── android/                 # Android native project configuration
├── docs/                    # Complete architectural & design specifications
│   ├── ARCHITECTURE.md      # System layout, data flows, clean architecture layers
│   ├── PVP_SYSTEM.md        # Local & Online PvP specifications
│   ├── WEBSOCKET_PVP_WORKFLOW.md # Real-time WebSocket protocol & event envelope specs
│   ├── SCREENS.md           # Catalogue of all 10 application screens & wireframes
│   ├── BOT_ENGINE.md        # C++ Neural engine integration, UCI protocol, API specs
│   ├── UI_UX_DESIGN.md      # Theme guidelines, colors (Gold/Ivory), layout wireframes
│   ├── INFRASTRUCTURE.md    # Firebase & AWS zero-cost hosting setup
│   ├── LEGAL_AND_COMPLIANCE.md # Hackathon rules, IP ownership, license attribution
│   ├── ROADMAP.md           # Development milestone checklist
│   └── chats/               # Archived design & chat transcripts
├── lib/                     # Flutter Dart source code
│   └── main.dart            # Application entry point
├── test/                    # Unit and widget test suite
├── web/                     # Web deployment assets
└── pubspec.yaml             # Dependencies and project metadata
```

---

## 📖 Complete Documentation Index

For detailed engineering specifications, refer to the documentation in [`docs/`](./docs/):

- 🏗️ **[Architecture Overview](./docs/ARCHITECTURE.md)**: Overall system layer design & data flow.
- ⚔️ **[PvP System Specification](./docs/PVP_SYSTEM.md)**: Detailed Pass & Play and Cloud Multiplayer mechanics.
- ⚡ **[WebSocket PvP Workflow Specification](./docs/WEBSOCKET_PVP_WORKFLOW.md)**: Complete WebSocket message envelope, C2S/S2C action catalog, and sequence diagrams.
- 📱 **[Screen Catalogue Specification](./docs/SCREENS.md)**: All 10 application screens, navigation flows, and UI wireframes.
- 🤖 **[Bot Engine Architecture](./docs/BOT_ENGINE.md)**: C++ Neural Evaluator & UCI protocol integration.
- 🎨 **[UI/UX Design System](./docs/UI_UX_DESIGN.md)**: Color palette, typography, and component guidelines.
- ☁️ **[Infrastructure & Deployment](./docs/INFRASTRUCTURE.md)**: Firebase & AWS quotas and setup guides.
- ⚖️ **[Legal & Compliance](./docs/LEGAL_AND_COMPLIANCE.md)**: IP ownership rights and license declarations.
- 🗺️ **[Project Roadmap](./docs/ROADMAP.md)**: Current build phases and task tracking.
- 💬 **[Migrated Design Chats](./docs/chats/README.md)**: Historical design logs and ChatGPT share transcripts.

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`^3.14.2` or later)
- Android Studio / VS Code with Flutter extensions
- Android Emulator / Physical Device / Web Browser

### Running the Project

1. **Clone the repository**:
   ```bash
   git clone <repository-url>
   cd lastpawn
   ```

2. **Fetch dependencies**:
   ```bash
   flutter pub get
   ```

3. **Run the app**:
   ```bash
   flutter run
   ```

---

## 📜 License & IP Notice

All original code, designs, and neural network weights created for **Last Pawn** are owned by the project authors. See [docs/LEGAL_AND_COMPLIANCE.md](./docs/LEGAL_AND_COMPLIANCE.md) for full license details.
