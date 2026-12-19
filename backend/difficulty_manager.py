"""
LastPawn Difficulty Manager.
Controls Stockfish depth limits, Elo rating limits, thinking delays, and blunder rates based on Elo (10 to 2800+).
"""

import random


def get_engine_depth(elo: int) -> int:
    """Returns Stockfish search depth based on Elo rating."""
    if elo <= 100:
        return 1
    elif elo <= 400:
        return 2
    elif elo <= 800:
        return 4
    elif elo <= 1200:
        return 6
    elif elo <= 1600:
        return 8
    elif elo <= 2000:
        return 12
    elif elo <= 2400:
        return 16
    else:
        return 20


def get_thinking_delay(elo: int) -> float:
    """Returns a realistic human-like thinking delay in seconds."""
    if elo <= 400:
        return random.uniform(0.4, 0.8)
    elif elo <= 1200:
        return random.uniform(0.6, 1.1)
    elif elo <= 2000:
        return random.uniform(0.8, 1.4)
    else:
        return random.uniform(1.0, 1.8)


def get_blunder_rate(elo: int) -> float:
    """Returns probability of making an intentional blunder for beginner Elo levels."""
    if elo <= 50:
        return 0.85
    elif elo <= 200:
        return 0.65
    elif elo <= 400:
        return 0.45
    elif elo <= 750:
        return 0.25
    elif elo <= 1100:
        return 0.12
    elif elo <= 1500:
        return 0.05
    else:
        return 0.0


def configure_engine_elo(engine, elo: int):
    """Configures Stockfish UCI_LimitStrength and UCI_Elo options if supported."""
    if elo < 2800:
        try:
            target_uci_elo = max(1350, min(2850, elo))
            engine.configure({
                "UCI_LimitStrength": True,
                "UCI_Elo": target_uci_elo
            })
        except Exception as e:
            print(f"[DifficultyManager] Notice: Could not set UCI_Elo: {e}")
