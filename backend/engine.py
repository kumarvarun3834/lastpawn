import io
import os
import shutil
import time
from typing import Any, Dict, List, Optional

import chess
import chess.engine
import chess.pgn
from personality_engine import select_personality_move

def find_stockfish_path() -> Optional[str]:
    """Resolves the Stockfish UCI binary across Linux (incl. /usr/games) and Windows."""
    possible_paths = [
        shutil.which("stockfish"),
        "/usr/games/stockfish",
        "/usr/bin/stockfish",
        "C:\\Program Files\\Stockfish\\stockfish.exe",
        "C:\\stockfish\\stockfish.exe",
        "stockfish.exe",
    ]
    for path in possible_paths:
        if path and os.path.exists(path):
            return path
    return None


# Path to Stockfish executable
STOCKFISH_PATH = find_stockfish_path() or "/usr/games/stockfish"

MIN_TIME_LIMIT_MS = 50
MAX_TIME_LIMIT_MS = 3000
MIN_ANALYSIS_DEPTH = 1
MAX_ANALYSIS_DEPTH = 18


def get_engine_instance() -> Optional[chess.engine.SimpleEngine]:
    """Attempts to spawn a UCI Stockfish engine instance."""
    path = find_stockfish_path()
    if path:
        try:
            return chess.engine.SimpleEngine.popen_uci(path)
        except Exception as e:
            print(f"[Engine] Notice: Failed to spawn Stockfish at '{path}': {e}")
    return None


def _safe_quit_engine(engine: Optional[chess.engine.SimpleEngine]) -> None:
    if engine is not None:
        try:
            engine.quit()
        except Exception:
            pass


def _clamp_int(value: Any, default: int, minimum: int, maximum: int) -> int:
    try:
        parsed = int(value)
    except (TypeError, ValueError):
        return default
    return max(minimum, min(maximum, parsed))


ANALYSIS_USAGE: Dict[str, Dict[str, Any]] = {}
MAX_FREE_DAILY_ANALYSES = 3


def _prune_old_quota_records(today: str) -> None:
    for key in [k for k, v in ANALYSIS_USAGE.items() if v.get("date") != today]:
        ANALYSIS_USAGE.pop(key, None)


def check_and_increment_quota(user_id: str) -> bool:
    """Returns True if user has remaining analysis quota for today, False otherwise."""
    today = time.strftime("%Y-%m-%d")
    _prune_old_quota_records(today)

    user_record = ANALYSIS_USAGE.get(user_id)
    if not user_record:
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
    Always cleans up the Stockfish subprocess before returning.
    """
    if not isinstance(fen, str) or not fen.strip():
        return {"error": "INVALID_FEN", "message": "Parameter 'fen' must be a non-empty string."}

    try:
        board = chess.Board(fen.strip())
    except ValueError as e:
        return {"error": "INVALID_FEN", "message": f"Invalid FEN string: {e}"}

    if board.is_game_over():
        return {"error": "GAME_OVER", "message": "Game is already over."}

    clamped_time_ms = _clamp_int(time_limit_ms, 800, MIN_TIME_LIMIT_MS, MAX_TIME_LIMIT_MS)
    resolved_bot_id = (bot_id or difficulty or "medium").strip()

    engine = get_engine_instance()
    try:
        return select_personality_move(
            board,
            bot_id=resolved_bot_id,
            engine=engine,
            time_limit_ms=clamped_time_ms,
        )
    finally:
        _safe_quit_engine(engine)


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


def _evaluate_position(engine: chess.engine.SimpleEngine, board: chess.Board, depth: int) -> float:
    info = engine.analyse(board, chess.engine.Limit(depth=depth))
    score = info.get("score")
    if not score:
        return 0.0
    white_score = score.white().score(mate_score=10000)
    return (white_score / 100.0) if white_score is not None else 0.0


def analyze_pgn(
    pgn_text: str, user_id: Optional[str] = None, depth: int = 12
) -> Dict[str, Any]:
    """
    Performs full post-match analysis on a PGN string using single-pass evaluation reuse.
    Calculates eval graph, centipawn losses, and move classifications.
    """
    if not isinstance(pgn_text, str) or not pgn_text.strip():
        return {
            "error": "INVALID_PGN",
            "message": "Failed to parse provided PGN string.",
        }

    pgn_io = io.StringIO(pgn_text)
    game = chess.pgn.read_game(pgn_io)
    if not game or not any(True for _ in game.mainline_moves()):
        return {
            "error": "INVALID_PGN",
            "message": "Failed to parse provided PGN string or PGN contains no moves.",
        }

    # Only consume daily quota once the PGN is verified valid
    if user_id and not check_and_increment_quota(user_id):
        return {
            "error": "QUOTA_EXCEEDED",
            "message": f"Daily analysis limit of {MAX_FREE_DAILY_ANALYSES} games reached.",
        }

    clamped_depth = _clamp_int(depth, 12, MIN_ANALYSIS_DEPTH, MAX_ANALYSIS_DEPTH)

    engine = get_engine_instance()
    board = game.board()

    moves_analysis: List[Dict[str, Any]] = []
    eval_graph: List[float] = []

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

    try:
        if engine:
            try:
                current_eval = _evaluate_position(engine, board, clamped_depth)
            except Exception as e:
                print(f"[Analysis] Engine error on initial position: {e}")
                current_eval = 0.0
        else:
            current_eval = 0.0

        eval_graph.append(current_eval)

        for ply, move in enumerate(game.mainline_moves()):
            turn_is_white = board.turn == chess.WHITE
            san_str = board.san(move)
            eval_before = current_eval

            board.push(move)

            if engine:
                try:
                    current_eval = _evaluate_position(engine, board, clamped_depth)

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
                    classification = "GOOD"
                    cp_loss = 0.0
            else:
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
    finally:
        _safe_quit_engine(engine)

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
