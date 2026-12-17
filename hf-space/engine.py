import os
import shutil
import time
import chess
import chess.engine
import chess.pgn
import io
from typing import Dict, Any, List, Optional

# Path to Stockfish executable
STOCKFISH_PATH = shutil.which("stockfish") or "/usr/bin/stockfish"

# Simple in-memory daily rate limiting for game analysis
# Structure: { user_id: { "date": "YYYY-MM-DD", "count": int } }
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


def get_engine_instance() -> Optional[chess.engine.SimpleEngine]:
    """Attempts to spawn a UCI Stockfish engine instance."""
    if os.path.exists(STOCKFISH_PATH) or shutil.which("stockfish"):
        try:
            return chess.engine.SimpleEngine.popen_uci(STOCKFISH_PATH)
        except Exception as e:
            print(f"[Engine] Warning: Failed to spawn Stockfish process: {e}")
            return None
    print(f"[Engine] Notice: Stockfish binary not found at '{STOCKFISH_PATH}'. Operating in fallback mode.")
    return None


def calculate_bot_move(fen: str, difficulty: str = "medium", time_limit_ms: int = 500) -> Dict[str, Any]:
    """
    Calculates the best move for a given FEN position based on difficulty.
    Difficulty levels: easy, medium, hard, grandmaster
    """
    board = chess.Board(fen)
    if board.is_game_over():
        return {"error": "Game is already over"}

    engine = get_engine_instance()
    if engine:
        try:
            # Map difficulty to Stockfish search parameters
            depth_map = {"easy": 3, "medium": 8, "hard": 14, "grandmaster": 20}
            depth = depth_map.get(difficulty.lower(), 8)
            time_limit = time_limit_ms / 1000.0

            result = engine.play(board, chess.engine.Limit(time=time_limit, depth=depth))
            engine.quit()

            best_move = result.move
            san_move = board.san(best_move)
            board.push(best_move)

            return {
                "bestMove": best_move.uci(),
                "san": san_move,
                "fen": board.fen(),
                "isCheckmate": board.is_checkmate(),
                "isDraw": board.is_game_over() and not board.is_checkmate(),
            }
        except Exception as e:
            print(f"[Engine] Error during bot search: {e}")
            if engine:
                engine.quit()

    # Fallback if engine is unavailable: pick legal move
    legal_moves = list(board.legal_moves)
    if not legal_moves:
        return {"error": "No legal moves available"}

    fallback_move = legal_moves[0]
    san_move = board.san(fallback_move)
    board.push(fallback_move)

    return {
        "bestMove": fallback_move.uci(),
        "san": san_move,
        "fen": board.fen(),
        "isCheckmate": board.is_checkmate(),
        "isDraw": board.is_game_over() and not board.is_checkmate(),
    }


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


def analyze_pgn(pgn_text: str, user_id: Optional[str] = None, depth: int = 12) -> Dict[str, Any]:
    """
    Performs full post-match analysis on a PGN string.
    Calculates eval graph, centipawn losses, and move classifications.
    """
    if user_id and not check_and_increment_quota(user_id):
        return {
            "error": "QUOTA_EXCEEDED",
            "message": f"Daily analysis limit of {MAX_FREE_DAILY_ANALYSES} games reached."
        }

    pgn_io = io.StringIO(pgn_text)
    game = chess.pgn.read_game(pgn_io)
    if not game:
        return {"error": "INVALID_PGN", "message": "Failed to parse provided PGN string."}

    engine = get_engine_instance()
    board = game.board()

    moves_analysis: List[Dict[str, Any]] = []
    eval_graph: List[float] = [0.0]

    white_cpl_list: List[float] = []
    black_cpl_list: List[float] = []
    classifications_summary = {
        "BEST": 0, "EXCELLENT": 0, "GOOD": 0,
        "INACCURACY": 0, "MISTAKE": 0, "BLUNDER": 0
    }

    current_eval = 0.0

    for ply, move in enumerate(game.mainline_moves()):
        turn_is_white = (board.turn == chess.WHITE)
        san_str = board.san(move)

        if engine:
            try:
                # Pre-move top recommendation
                info_before = engine.analyse(board, chess.engine.Limit(depth=depth))
                score_before = info_before["score"].white()
                eval_before = score_before.score(mate_score=10000) / 100.0 if score_before else 0.0

                board.push(move)

                # Post-move evaluation
                info_after = engine.analyse(board, chess.engine.Limit(depth=depth))
                score_after = info_after["score"].white()
                current_eval = score_after.score(mate_score=10000) / 100.0 if score_after else 0.0

                # Compute Centipawn Loss (CPL)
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
            "classification": classification
        })

    if engine:
        engine.quit()

    avg_white_cpl = sum(white_cpl_list) / len(white_cpl_list) if white_cpl_list else 0.0
    avg_black_cpl = sum(black_cpl_list) / len(black_cpl_list) if black_cpl_list else 0.0

    # Calculate overall accuracy formula: 100 - (avg_cpl / 2) capped at 0..100
    white_accuracy = max(0.0, min(100.0, 100.0 - (avg_white_cpl / 2.0)))
    black_accuracy = max(0.0, min(100.0, 100.0 - (avg_black_cpl / 2.0)))

    return {
        "status": "SUCCESS",
        "accuracy": {
            "white": round(white_accuracy, 1),
            "black": round(black_accuracy, 1)
        },
        "averageCentipawnLoss": {
            "white": round(avg_white_cpl, 1),
            "black": round(avg_black_cpl, 1)
        },
        "summary": classifications_summary,
        "evalGraph": eval_graph,
        "moves": moves_analysis
    }
