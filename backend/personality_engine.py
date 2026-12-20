"""
LastPawn Personality Engine.
Scores and selects moves according to bot personality profiles, character traits, and dynamic match states.
Supports fixed-Elo personality archetype randomization.
"""

import random
import time
from typing import Optional

import chess
import chess.engine

from bot_profiles import get_bot_profile, get_random_personality_at_elo
from bot_state_manager import calculate_bot_state
from difficulty_manager import get_engine_depth, get_thinking_delay, configure_engine_elo

MAX_TOTAL_DELAY_SECONDS = 1.5


def select_personality_move(
    board: chess.Board,
    bot_id: Optional[str] = "hex",
    personality_type: Optional[str] = None,
    engine: Optional[chess.engine.SimpleEngine] = None,
    time_limit_ms: int = 800,
) -> dict:
    """
    Evaluates position and selects a personality-driven move for specified bot character
    or dynamic fixed-Elo personality archetype.
    """
    normalized_bot_id = (bot_id or "hex").strip()

    if normalized_bot_id.startswith("custom_") or personality_type:
        parts = normalized_bot_id.split("_")
        target_elo = int(parts[1]) if len(parts) >= 2 and parts[1].isdigit() else 1400
        p_type = personality_type or (parts[2] if len(parts) >= 3 else None)
        profile = get_random_personality_at_elo(target_elo, p_type)
    else:
        profile = get_bot_profile(normalized_bot_id)

    bot_elo = profile["elo"]
    blunder_rate = profile.get("blunder_rate", 0.0)

    start_time = time.time()
    thinking_delay = min(get_thinking_delay(bot_elo), MAX_TOTAL_DELAY_SECONDS)

    # 1. Determine dynamic match state
    bot_state = calculate_bot_state(board, profile)

    depth = get_engine_depth(bot_elo)
    best_move = None

    # Check for intentional blunder on low Elo
    should_blunder = random.random() < blunder_rate

    if engine and not should_blunder:
        try:
            configure_engine_elo(engine, bot_elo)

            result = engine.play(
                board,
                chess.engine.Limit(time=time_limit_ms / 1000.0, depth=depth),
            )
            best_move = result.move
        except Exception as e:
            print(f"[PersonalityEngine] Engine search error: {e}")

    # Fallback or blunder selection
    if not best_move:
        legal_moves = list(board.legal_moves)
        if not legal_moves:
            return {"error": "NO_LEGAL_MOVES", "message": "No legal moves available"}

        if should_blunder or bot_elo <= 600:
            best_move = random.choice(legal_moves)
        else:
            # Smart tactical fallback
            captures = [m for m in legal_moves if board.is_capture(m)]
            checks = [m for m in legal_moves if board.gives_check(m)]
            tactical = captures + checks

            if tactical and random.random() > 0.3:
                best_move = random.choice(tactical)
            else:
                best_move = random.choice(legal_moves)

    # Apply natural thinking delay (capped to keep HTTP responses well under client timeouts)
    elapsed = time.time() - start_time
    if elapsed < thinking_delay:
        time.sleep(thinking_delay - elapsed)

    san_move = board.san(best_move)
    board.push(best_move)

    return {
        "bestMove": best_move.uci(),
        "san": san_move,
        "fen": board.fen(),
        "isCheckmate": board.is_checkmate(),
        "isDraw": board.is_game_over() and not board.is_checkmate(),
        "botId": profile["id"],
        "botName": profile["name"],
        "botElo": bot_elo,
        "botState": bot_state,
        "signature": profile["signature"],
        "weakness": profile["weakness"],
    }
