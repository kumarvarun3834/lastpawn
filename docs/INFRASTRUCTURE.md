# ☁️ Infrastructure & Deployment

This document outlines the cloud deployment architecture and zero-cost strategy for **Last Pawn**.

---

## 1. Hosting Architecture Summary

```mermaid
graph LR
    FlutterApp[Flutter App] -->|Real-time FEN Sync| Firestore[(Firebase Firestore)]
    FlutterApp -->|Bot Engine Queries| Microservice[Hugging Face Spaces / AWS EC2]
```

---

## 2. Firebase Cloud Firestore (PvP Backend)

### Quota Management & Free Tier Targets
Firebase Cloud Firestore offers a daily free allowance per project:
- **Document Reads**: 50,000 / day
- **Document Writes**: 20,000 / day
- **Storage**: 1 GiB

### Optimization Strategy
1. **Single-Doc Per Match**: Entire match state stored in `/matches/{matchId}` rather than subcollections per move.
2. **Turn-Based Delta Updates**: Firestore write is triggered *only* upon completing a verified legal move (1 write per turn).
3. **Timer Offloading**: Countdown timers run client-side; server timestamp is written only on turn change.

---

## 3. Engine Microservice Hosting (AWS / Hugging Face)

### Primary Hosting: Hugging Face Spaces (Zero-Cost Container)
- **Deployment**: Docker container running the compiled C++ UCI engine behind a FastAPI / Node.js wrapper.
- **Cost**: 100% Free CPU Tier with 16GB RAM, ideal for continuous bot evaluation.

### Secondary Option: AWS EC2 (Hackathon / Production)
- **Instance**: `t3.medium` or `c5.large` in `ap-south-1` region.
- **Storage**: Private S3 bucket for compiled binaries and neural network weights.
- **Auto-Shutdown**: Scripted lifecycle rules to turn off compute instances when idle to ensure zero out-of-pocket expenses.
