# Infrastructure & Deployment

## 1. PvP Data Layer (Firebase)
Used primarily for Online Multiplayer matchmaking and move synchronization.
- **Service**: Cloud Firestore.
- **Reasoning**: Easy real-time snapshot listeners for turn-based state updates.
- **Limits**: We must stay within the 50K read/20K write daily free tier for the MVP. We will achieve this by writing only once per turn rather than continuously syncing timer milliseconds.

## 2. Bot Engine Hosting (AWS)
Based on the hackathon deployment plan ([`chess_bot_design.md`](../chats/chess_bot_design.md)):
- **Role**: Remote computation environment for the C++ neural chess engine.
- **Temporary Setup**:
  - AWS EC2 instance (e.g., `t3.medium` or GPU instance if required for NN).
  - Target Region: `ap-south-1` (or geographically appropriate).
  - Web Server API wrapper (Node.js/Python) to accept HTTP/WS requests from the Flutter client and interface with the C++ UCI engine.
- **Storage**: Private AWS S3 bucket for storing compiled engine artifacts and trained model weights.

## 3. Cost Optimization
- **Goal**: ₹0 out-of-pocket for temporary hackathon deployment.
- **Strategy**: Leverage AWS Free Tier limits and terminate instances immediately post-event or when idle.
