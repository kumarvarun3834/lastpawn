# Bot Engine Architecture

*Note: The Bot Engine will be integrated in Phase 3, after the PvP system is fully operational.*

## Overview
The bot is a custom-built Neural Chess Engine (C++) designed to evaluate positions and search for optimal moves without relying on traditional hardcoded heuristics alone.

## 1. Engine Components
- **Search Algorithm**: Minimax with Alpha-Beta pruning or Monte Carlo Tree Search (MCTS).
- **Evaluation Function**: Neural Network replacing traditional piece-square tables. Evaluates a given FEN state and returns an advantage score.
- **Protocol**: The engine will communicate using the Universal Chess Interface (UCI) protocol, standardizing interactions between the AWS backend and the engine executable.

## 2. Neural Network
- **Architecture**: A dense or convolutional neural network trained on millions of high-level chess positions.
- **Input**: Encoded board state (e.g., bitboards).
- **Output**: Value (Win/Draw/Loss probability) and Policy (move probabilities).

## 3. API Integration (Flutter <-> Engine)
Since mobile devices lack the consistent computational power for deep engine searches, the engine will run in the cloud.
- **Request**: Flutter app sends `GET/POST` request to an AWS endpoint containing:
  - Current `FEN`
  - `Time left` / `Depth requirement`
- **Processing**: AWS Server feeds the FEN to the C++ UCI Engine, awaits the calculated response.
- **Response**: Returns the best move (e.g., `e2e4`).
- **Execution**: Flutter app animates the bot's move and updates the local state.
