# Last Pawn System Architecture

## Overview
Last Pawn is a modern, cross-platform chess application built with Flutter. It features both a fully functional Player-vs-Player (PvP) mode (Local & Online) and an advanced custom neural chess engine (Bot mode).

## Tech Stack
- **Frontend / Mobile Client**: Flutter (Dart)
- **Backend / Real-time Sync (PvP)**: PocketBase (Hugging Face Spaces) / Firebase Firestore Archive
- **Chess Bot Engine**: Custom Neural Engine (C++)
- **Bot Infrastructure**: AWS (EC2/S3 for Hackathon / Production deployment)

## High-Level Architecture Diagram
```mermaid
graph TD
    Client[Flutter Client - Last Pawn App]
    
    subgraph UI Layer
        UI_Board[Chess Board Widget]
        UI_Dash[Dashboard & Matchmaking]
        UI_Anal[Post-game Analysis]
    end
    
    subgraph Game State Layer
        State_FEN[FEN Board State]
        State_Val[Legal Move Validator]
        State_Timer[Match Timers]
    end
    
    subgraph Network Layer
        Net_Firebase[Firebase SDK - PvP Sync]
        Net_AWS[REST/WS API - Bot Move Request]
    end
    
    subgraph Cloud Infrastructure
        Firebase[(Firestore DB / Realtime)]
        AWS[AWS EC2 Instance - C++ Engine]
    end

    Client --> UI_Board
    Client --> UI_Dash
    UI_Board <--> State_FEN
    State_FEN <--> State_Val
    UI_Board <--> State_Timer
    
    State_FEN --> Net_Firebase
    State_FEN --> Net_AWS
    
    Net_Firebase <--> Firebase
    Net_AWS <--> AWS
```

## Core Modules
1. **PvP System**: Handles local pass-and-play and online matchmaking (See `PVP_SYSTEM.md`).
2. **Bot Engine**: A neural network-based evaluator with a search tree, hosted remotely (See `BOT_ENGINE.md`).
3. **UI/UX**: Premium thematic design with ivory, gold, and dark tones (See `UI_UX_DESIGN.md`).
