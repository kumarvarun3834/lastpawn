# Project Roadmap

The development of Last Pawn is divided into three distinct phases, prioritizing the PvP system before integrating the AI.

## Phase 1: Core Foundation & Local PvP (Current Phase)
- [ ] Initialize Flutter project and clear boilerplate.
- [ ] Implement UI/UX brand guidelines (Ivory, Gold, Premium Dark theme).
- [ ] Integrate core chess logic (FEN parsing, move generation, validation).
- [ ] Build the interactive Chess Board UI (Squares, Pieces, Drag & Drop).
- [ ] Implement Local Pass & Play state management (Turns, Capture History, Game Over detection).
- [ ] Add Match Timers (Clocks).

## Phase 2: Online Multiplayer PvP
- [ ] Set up Firebase project and configure Firestore.
- [ ] Create Database schema for Rooms/Matches.
- [ ] Build Matchmaking UI (Create Room, Join via Code).
- [ ] Implement real-time listeners for FEN updates across devices.
- [ ] Handle disconnections and timeouts.

## Phase 3: Bot Engine Integration
- [ ] Finalize C++ Neural Engine compilation.
- [ ] Set up AWS EC2 instance and S3 buckets.
- [ ] Build the API wrapper on AWS to communicate with the UCI engine.
- [ ] Add "Play vs Bot" mode in the Flutter app.
- [ ] Connect Flutter app to the AWS API endpoint.

## Phase 4: Polish & Hackathon Submission
- [ ] Final UI/UX polish (Animations, Sounds, Splash screen).
- [ ] Code cleanup and documentation review.
- [ ] Ensure compliance with IP rules (Licenses file).
- [ ] Deploy and test AWS infrastructure end-to-end.
