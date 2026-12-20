from flask import Blueprint, g, jsonify, request

from engine import analyze_pgn, calculate_bot_move
from firebase_admin_service import record_match_and_update_stats, require_auth
from runtime import get_client_ip

engine_bp = Blueprint("engine", __name__)


@engine_bp.route("/api/v1/bot/move", methods=["POST"])
def bot_move_endpoint():
    data = request.get_json(silent=True) or {}
    if not isinstance(data, dict):
        return jsonify({"error": "INVALID_JSON", "message": "Request body must be a JSON object."}), 400

    fen = data.get("fen")
    difficulty = data.get("difficulty", "medium")
    bot_id = data.get("botId") or data.get("bot_id")
    time_limit_ms = data.get("timeLimitMs", 800)

    if not fen:
        return jsonify({"error": "MISSING_FEN", "message": "Parameter 'fen' is required."}), 400

    result = calculate_bot_move(fen=fen, difficulty=difficulty, bot_id=bot_id, time_limit_ms=time_limit_ms)
    if "error" in result:
        return jsonify(result), 400

    return jsonify(result)


@engine_bp.route("/api/v1/analyze", methods=["POST"])
def analyze_endpoint():
    data = request.get_json(silent=True) or {}
    if not isinstance(data, dict):
        return jsonify({"error": "INVALID_JSON", "message": "Request body must be a JSON object."}), 400

    pgn = data.get("pgn")
    user_id = data.get("userId") or get_client_ip()
    depth = data.get("depth", 12)

    if not pgn:
        return jsonify({"error": "MISSING_PGN", "message": "Parameter 'pgn' is required."}), 400

    result = analyze_pgn(pgn, user_id=user_id, depth=depth)
    if "error" in result:
        if result["error"] == "QUOTA_EXCEEDED":
            return jsonify(result), 429
        return jsonify(result), 400

    return jsonify(result)


@engine_bp.route("/api/v1/matches/record", methods=["POST"])
@require_auth(allow_anonymous=False)
def record_match_endpoint():
    """Persists a completed match and updates isolated stats/{uid} via Admin SDK."""
    data = request.get_json(silent=True) or {}
    if not isinstance(data, dict):
        return jsonify({"error": "INVALID_JSON", "message": "Request body must be a JSON object."}), 400

    caller_uid = g.firebase_user["uid"]
    player_color = str(data.get("playerColor") or "white").lower()
    if player_color not in ("white", "black"):
        return jsonify({"error": "INVALID_COLOR", "message": "playerColor must be 'white' or 'black'."}), 400

    winner = str(data.get("winner") or "").lower()
    if winner not in ("white", "black", "draw"):
        return jsonify({"error": "INVALID_WINNER", "message": "winner must be 'white', 'black', or 'draw'."}), 400

    reason = str(data.get("reason") or "checkmate").strip()[:40]
    time_control = str(data.get("timeControl") or "10+0").strip()[:20]
    final_fen = str(data.get("finalFen") or "").strip()[:120]
    pgn = str(data.get("pgn") or "").strip()[:8000]
    moves = data.get("moves") if isinstance(data.get("moves"), list) else []
    opponent_name = str(data.get("opponentName") or "Bot").strip()[:80]
    player_name = str(data.get("playerName") or "Player").strip()[:80]
    opponent_elo = data.get("opponentElo")
    if opponent_elo is not None:
        try:
            opponent_elo = max(0, min(3500, int(opponent_elo)))
        except (TypeError, ValueError):
            opponent_elo = None

    white_uid = caller_uid if player_color == "white" else ""
    black_uid = caller_uid if player_color == "black" else ""
    white_name = player_name if player_color == "white" else opponent_name
    black_name = player_name if player_color == "black" else opponent_name

    try:
        saved = record_match_and_update_stats(
            white_uid=white_uid,
            black_uid=black_uid,
            white_player_name=white_name,
            black_player_name=black_name,
            winner=winner,
            reason=reason,
            time_control=time_control,
            final_fen=final_fen,
            pgn=pgn,
            moves=moves[:500],
            update_stats=bool(data.get("updateStats", True)),
            opponent_elo=opponent_elo,
        )
    except Exception as exc:
        print(f"[FirebaseAdmin] record_match_endpoint error ({type(exc).__name__}).")
        return jsonify({"error": "PERSISTENCE_FAILED", "message": "Failed to record match."}), 500

    return jsonify({"status": "SUCCESS", **(saved or {})}), 201
