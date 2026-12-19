import io
import os
import shutil
import time
from typing import Any, Dict, List, Optional

import chess
import chess.engine
import chess.pgn
from personality_engine import select_personality_move

# Path to Stockfish executable
STOCKFISH_PATH = shutil.which("stockfish") or "/usr/bin/stockfish"


def get_engine_instance() -> Optional[chess.engine.SimpleEngine]:
    """Attempts to spawn a UCI Stockfish engine instance."""
    possible_paths = [
        shutil.which("stockfish"),
        "/usr/bin/stockfish",
        "/usr/games/stockfish",
        "C:\\Program Files\\Stockfish\\stockfish.exe",
        "C:\\stockfish\\stockfish.exe",
        "stockfish.exe",
    ]
    for path in possible_paths:
        if path and os.path.exists(path):
            try:
                return chess.engine.SimpleEngine.popen_uci(path)
            except Exception as e:
                print(f"[Engine] Notice: Failed to spawn Stockfish at '{path}': {e}")
    return None


ANALYSIS_USAGE: Dict[str, Dict[str, Any]] = {}
MAX_FREE_DAILY_ANALYSES = 3


def check_and_increment_quota(user_id: str) -> bool:
    """Returns True if user has remaining analysis quota for today, False otherwise."""
    today = time.strftime("%Y-%m-%d")
    user_record = ANALYSIS_USAGE.get(user_id)

    if not user_record or user_record.get("date") != today:
        ANALYSIS_USAGE[user_id] = {"date": today, "count": 1}
        return True

    if user_record["count"] >= MAX_FREE_DAILY_ANALYSES:
        return False

    user_record["count"] += 1
    return True


def calculate_bot_move(
    fen: str,
    difficulty: str = "medium",
    bot_id: Optional[str] = None,
    time_limit_ms: int = 800,
) -> Dict[str, Any]:
    """
    Calculates a strategic move for a given FEN position using the PaceNaut-style personality engine.
    """
    board = chess.Board(fen)
    if board.is_game_over():
        return {"error": "Game is already over"}

    engine = get_engine_instance()
    resolved_bot_id = bot_id or difficulty
    return select_personality_move(
        board, bot_id=resolved_bot_id, engine=engine, time_limit_ms=time_limit_ms
    )


def classify_move(cp_loss: float) -> str:
    """Classifies a move based on Centipawn Loss (CPL)."""
    if cp_loss <= 15:
        return "BEST"
    elif cp_loss <= 35:
        return "EXCELLENT"
    elif cp_loss <= 75:
        return "GOOD"
    elif cp_loss <= 150:
        return "INACCURACY"
    elif cp_loss <= 300:
        return "MISTAKE"
    else:
        return "BLUNDER"


def analyze_pgn(
    pgn_text: str, user_id: Optional[str] = None, depth: int = 12
) -> Dict[str, Any]:
    """
    Performs full post-match analysis on a PGN string.
    Calculates eval graph, centipawn losses, and move classifications.
    """
    if user_id and not check_and_increment_quota(user_id):
        return {
            "error": "QUOTA_EXCEEDED",
            "message": f"Daily analysis limit of {MAX_FREE_DAILY_ANALYSES} games reached.",
        }

    pgn_io = io.StringIO(pgn_text)
    game = chess.pgn.read_game(pgn_io)
    if not game:
        return {
            "error": "INVALID_PGN",
            "message": "Failed to parse provided PGN string.",
        }

    engine = get_engine_instance()
    board = game.board()

    moves_analysis: List[Dict[str, Any]] = []
    eval_graph: List[float] = [0.0]

    white_cpl_list: List[float] = []
    black_cpl_list: List[float] = []
    classifications_summary = {
        "BEST": 0,
        "EXCELLENT": 0,
        "GOOD": 0,
        "INACCURACY": 0,
        "MISTAKE": 0,
        "BLUNDER": 0,
    }

    current_eval = 0.0

    for ply, move in enumerate(game.mainline_moves()):
        turn_is_white = board.turn == chess.WHITE
        san_str = board.san(move)

        if engine:
            try:
                info_before = engine.analyse(
                    board, chess.engine.Limit(depth=depth)
                )
                score_before = info_before["score"].white()
                eval_before = (
                    score_before.score(mate_score=10000) / 100.0
                    if score_before
                    else 0.0
                )

                board.push(move)

                info_after = engine.analyse(
                    board, chess.engine.Limit(depth=depth)
                )
                score_after = info_after["score"].white()
                current_eval = (
                    score_after.score(mate_score=10000) / 100.0
                    if score_after
                    else 0.0
                )

                if turn_is_white:
                    cp_loss = max(0.0, (eval_before - current_eval) * 100)
                    white_cpl_list.append(cp_loss)
                else:
                    cp_loss = max(0.0, (current_eval - eval_before) * 100)
                    black_cpl_list.append(cp_loss)

                classification = classify_move(cp_loss)
                classifications_summary[classification] += 1

            except Exception as e:
                print(f"[Analysis] Engine error on ply {ply}: {e}")
                board.push(move)
                classification = "GOOD"
                cp_loss = 0.0
        else:
            board.push(move)
            classification = "GOOD"
            cp_loss = 0.0

        eval_graph.append(current_eval)
        moves_analysis.append({
            "ply": ply + 1,
            "turn": "W" if turn_is_white else "B",
            "san": san_str,
            "eval": current_eval,
            "cpLoss": round(cp_loss, 1),
            "classification": classification,
        })

    if engine:
        engine.quit()

    avg_white_cpl = (
        sum(white_cpl_list) / len(white_cpl_list) if white_cpl_list else 0.0
    )
    avg_black_cpl = (
        sum(black_cpl_list) / len(black_cpl_list) if black_cpl_list else 0.0
    )

    white_accuracy = max(0.0, min(100.0, 100.0 - (avg_white_cpl / 2.0)))
    black_accuracy = max(0.0, min(100.0, 100.0 - (avg_black_cpl / 2.0)))

    return {
        "status": "SUCCESS",
        "accuracy": {
            "white": round(white_accuracy, 1),
            "black": round(black_accuracy, 1),
        },
        "averageCentipawnLoss": {
            "white": round(avg_white_cpl, 1),
            "black": round(avg_black_cpl, 1),
        },
        "summary": classifications_summary,
        "evalGraph": eval_graph,
        "moves": moves_analysis,
    }
