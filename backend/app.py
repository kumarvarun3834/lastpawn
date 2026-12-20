import os
import secrets
import threading
import time
from flask import Flask, g, jsonify, request
from flask_cors import CORS
from flask_socketio import SocketIO, emit, join_room
from engine import calculate_bot_move, analyze_pgn, STOCKFISH_PATH
from firebase_admin_service import (
    get_firebase_status,
    init_firebase,
    is_anonymous_claims,
    is_firebase_enabled,
    record_match_and_update_stats,
    require_admin,
    require_auth,
    verify_id_token,
)
from rooms import ROOM_MANAGER

API_VERSION = "1.1.0"

app = Flask(__name__)
_env_secret = os.environ.get('SECRET_KEY')
if _env_secret:
    app.config['SECRET_KEY'] = _env_secret
else:
    app.config['SECRET_KEY'] = secrets.token_hex(32)
    print("[Last Pawn Backend] Warning: SECRET_KEY not set; using ephemeral random secret.")

CORS(app, resources={r"/*": {"origins": "*"}})

socketio = SocketIO(
    app,
    cors_allowed_origins="*",
    async_mode="threading",
    ping_timeout=30,
    ping_interval=10,
)

# Attempt eager Firebase Admin SDK initialization (non-fatal if credentials not set)
init_firebase()


def _get_client_ip() -> str:
    forwarded_for = request.headers.get('X-Forwarded-For', '')
    if forwarded_for:
        return forwarded_for.split(',')[0].strip()
    return request.remote_addr or 'unknown'


def _build_health_payload() -> dict:
    return {
        "status": "UP",
        "name": "Last Pawn Real-Time Backend API",
        "version": API_VERSION,
        "engine": "Stockfish UCI (Python-Chess)",
        "stockfishAvailable": os.path.exists(STOCKFISH_PATH),
        "activeRooms": len(ROOM_MANAGER.rooms),
        "firebase": get_firebase_status(),
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "endpoints": {
            "health": "/health",
            "botMove": "POST /api/v1/bot/move",
            "analyze": "POST /api/v1/analyze",
            "recordMatch": "POST /api/v1/matches/record",
            "adminStatus": "GET /api/v1/admin/status",
        }
    }


def _resolve_verified_uid(data: dict) -> str:
    """Returns verified non-anonymous Firebase UID if a valid idToken is supplied."""
    token = data.get('idToken')
    if not isinstance(token, str) or not token.strip():
        return ""
    claims = verify_id_token(token)
    if not claims or is_anonymous_claims(claims):
        return ""
    return str(claims.get('uid') or "")


def _persist_room_match_async(room, winner_code: str, reason: str, final_fen: str) -> None:
    """Persists completed PvP matches in the background when Firebase Admin SDK is ready."""
    if room.persisted or not is_firebase_enabled():
        return
    white_uid = room.host_uid or ""
    black_uid = room.guest_uid or ""
    if not white_uid and not black_uid:
        return

    room.persisted = True
    winner = "white" if winner_code == "W" else ("black" if winner_code == "B" else "draw")
    pgn = room.to_pgn()
    moves = [{"san": san} for san in room.moves_history]
    white_name = room.host_name
    black_name = room.guest_name or "Black Player"
    time_control = room.time_control
    match_id = room.room_id

    def _job():
        try:
            record_match_and_update_stats(
                white_uid=white_uid,
                black_uid=black_uid,
                white_player_name=white_name,
                black_player_name=black_name,
                winner=winner,
                reason=reason,
                time_control=time_control,
                final_fen=final_fen,
                pgn=pgn,
                moves=moves,
                match_id=match_id,
                update_stats=True,
            )
        except Exception as exc:
            print(f"[FirebaseAdmin] Failed to persist room match ({type(exc).__name__}).")

    threading.Thread(target=_job, daemon=True).start()


# -------------------------------------------------------------------
# REST API Endpoints
# -------------------------------------------------------------------

@app.route('/', methods=['GET'])
def index():
    return jsonify(_build_health_payload())


@app.route('/health', methods=['GET'])
def health():
    return jsonify(_build_health_payload())


@app.route('/api/v1/bot/move', methods=['POST'])
def bot_move_endpoint():
    data = request.get_json(silent=True) or {}
    if not isinstance(data, dict):
        return jsonify({"error": "INVALID_JSON", "message": "Request body must be a JSON object."}), 400

    fen = data.get('fen')
    difficulty = data.get('difficulty', 'medium')
    bot_id = data.get('botId') or data.get('bot_id')
    time_limit_ms = data.get('timeLimitMs', 800)

    if not fen:
        return jsonify({"error": "MISSING_FEN", "message": "Parameter 'fen' is required."}), 400

    result = calculate_bot_move(fen=fen, difficulty=difficulty, bot_id=bot_id, time_limit_ms=time_limit_ms)
    if "error" in result:
        return jsonify(result), 400

    return jsonify(result)


@app.route('/api/v1/analyze', methods=['POST'])
def analyze_endpoint():
    data = request.get_json(silent=True) or {}
    if not isinstance(data, dict):
        return jsonify({"error": "INVALID_JSON", "message": "Request body must be a JSON object."}), 400

    pgn = data.get('pgn')
    user_id = data.get('userId') or _get_client_ip()
    depth = data.get('depth', 12)

    if not pgn:
        return jsonify({"error": "MISSING_PGN", "message": "Parameter 'pgn' is required."}), 400

    result = analyze_pgn(pgn, user_id=user_id, depth=depth)
    if "error" in result:
        if result["error"] == "QUOTA_EXCEEDED":
            return jsonify(result), 429
        return jsonify(result), 400

    return jsonify(result)


@app.route('/api/v1/matches/record', methods=['POST'])
@require_auth(allow_anonymous=False)
def record_match_endpoint():
    """Persists a completed match and updates isolated stats/{uid} via Admin SDK."""
    data = request.get_json(silent=True) or {}
    if not isinstance(data, dict):
        return jsonify({"error": "INVALID_JSON", "message": "Request body must be a JSON object."}), 400

    caller_uid = g.firebase_user['uid']
    player_color = str(data.get('playerColor') or 'white').lower()
    if player_color not in ('white', 'black'):
        return jsonify({"error": "INVALID_COLOR", "message": "playerColor must be 'white' or 'black'."}), 400

    winner = str(data.get('winner') or '').lower()
    if winner not in ('white', 'black', 'draw'):
        return jsonify({"error": "INVALID_WINNER", "message": "winner must be 'white', 'black', or 'draw'."}), 400

    reason = str(data.get('reason') or 'checkmate').strip()[:40]
    time_control = str(data.get('timeControl') or '10+0').strip()[:20]
    final_fen = str(data.get('finalFen') or '').strip()[:120]
    pgn = str(data.get('pgn') or '').strip()[:8000]
    moves = data.get('moves') if isinstance(data.get('moves'), list) else []
    opponent_name = str(data.get('opponentName') or 'Bot').strip()[:80]
    player_name = str(data.get('playerName') or 'Player').strip()[:80]
    opponent_elo = data.get('opponentElo')
    if opponent_elo is not None:
        try:
            opponent_elo = max(0, min(3500, int(opponent_elo)))
        except (TypeError, ValueError):
            opponent_elo = None

    white_uid = caller_uid if player_color == 'white' else ''
    black_uid = caller_uid if player_color == 'black' else ''
    white_name = player_name if player_color == 'white' else opponent_name
    black_name = player_name if player_color == 'black' else opponent_name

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
            update_stats=bool(data.get('updateStats', True)),
            opponent_elo=opponent_elo,
        )
    except Exception as exc:
        print(f"[FirebaseAdmin] record_match_endpoint error ({type(exc).__name__}).")
        return jsonify({"error": "PERSISTENCE_FAILED", "message": "Failed to record match."}), 500

    return jsonify({"status": "SUCCESS", **(saved or {})}), 201


@app.route('/api/v1/admin/status', methods=['GET'])
@require_admin(permission='backends.read')
def admin_status_endpoint():
    """Admin-protected status endpoint verifying Firebase ID token + admin/{uid} permissions."""
    return jsonify({
        "status": "UP",
        "version": API_VERSION,
        "adminUid": g.firebase_user['uid'],
        "stockfishAvailable": os.path.exists(STOCKFISH_PATH),
        "activeRooms": len(ROOM_MANAGER.rooms),
        "firebase": get_firebase_status(),
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    })


# -------------------------------------------------------------------
# WebSocket Real-Time PvP Events
# -------------------------------------------------------------------

@socketio.on('connect')
def handle_connect():
    emit('CONNECTED', {'message': 'Connected to Last Pawn WebSocket Server', 'sid': request.sid})


@socketio.on('disconnect')
def handle_disconnect():
    affected = ROOM_MANAGER.handle_disconnect(request.sid)
    for room_id, notify_opponent in affected:
        if notify_opponent:
            emit('OPPONENT_DISCONNECTED', {'roomId': room_id, 'gracePeriodSeconds': 30}, to=room_id)


@socketio.on('CREATE_ROOM')
def handle_create_room(data):
    data = data if isinstance(data, dict) else {}
    host_name = str(data.get('displayName') or 'Player 1')
    time_control = str(data.get('timeControl') or '10+0')
    host_uid = _resolve_verified_uid(data) or None

    room = ROOM_MANAGER.create_room(
        request.sid,
        host_name,
        time_control,
        host_uid=host_uid,
    )
    join_room(room.room_id)

    emit('ROOM_CREATED', {
        'action': 'ROOM_CREATED',
        'roomId': room.room_id,
        'assignedColor': 'W',
        'room': room.to_dict()
    })


@socketio.on('JOIN_ROOM')
def handle_join_room(data):
    data = data if isinstance(data, dict) else {}
    room_code = data.get('roomCode') or data.get('roomId')
    guest_name = str(data.get('displayName') or 'Player 2')
    guest_uid = _resolve_verified_uid(data) or None

    if not isinstance(room_code, str) or not room_code.strip():
        emit('ERROR', {'code': 'INVALID_ROOM_CODE', 'message': 'Parameter roomCode is required.'})
        return

    room = ROOM_MANAGER.get_room(room_code.strip())
    if not room:
        emit('ERROR', {'code': 'ROOM_NOT_FOUND', 'message': f"Room '{room_code}' does not exist."})
        return

    success = room.join_guest(request.sid, guest_name, guest_uid=guest_uid)
    if not success:
        emit('ERROR', {'code': 'ROOM_FULL', 'message': f"Room '{room_code}' is already full or inactive."})
        return

    join_room(room.room_id)

    # Notify guest
    emit('ROOM_JOINED', {
        'action': 'ROOM_JOINED',
        'roomId': room.room_id,
        'assignedColor': 'B',
        'opponentName': room.host_name
    })

    # Broadcast Match Started to both players
    socketio.emit('MATCH_STARTED', {
        'action': 'MATCH_STARTED',
        'roomId': room.room_id,
        'initialFen': room.board.fen(),
        'currentTurn': 'W',
        'whitePlayer': room.host_name,
        'blackPlayer': room.guest_name
    }, to=room.room_id)


@socketio.on('MAKE_MOVE')
def handle_make_move(data):
    data = data if isinstance(data, dict) else {}
    room_id = data.get('roomId')
    move_str = data.get('san') or data.get('uci')

    room = ROOM_MANAGER.get_room(room_id)
    if not room:
        emit('ERROR', {'code': 'ROOM_NOT_FOUND', 'message': 'Room not found.'})
        return

    res = room.make_move(request.sid, move_str)
    if "error" in res:
        emit('INVALID_MOVE', res)
        return

    # Relay move to both players in room
    socketio.emit('MOVE_RELAYED', {
        'action': 'MOVE_RELAYED',
        'roomId': room.room_id,
        'san': res['san'],
        'uci': res['uci'],
        'fen': res['fen'],
        'nextTurn': res['nextTurn'],
        'isCheckmate': res['isCheckmate'],
        'isDraw': res['isDraw'],
        'winner': res['winner']
    }, to=room.room_id)

    if res['isCheckmate'] or res['isDraw']:
        reason = 'checkmate' if res['isCheckmate'] else 'draw'
        socketio.emit('MATCH_ENDED', {
            'action': 'MATCH_ENDED',
            'roomId': room.room_id,
            'winner': res['winner'],
            'reason': reason,
            'finalFen': res['fen']
        }, to=room.room_id)
        _persist_room_match_async(room, res['winner'], reason, res['fen'])


@socketio.on('RESIGN')
def handle_resign(data):
    data = data if isinstance(data, dict) else {}
    room_id = data.get('roomId')

    room = ROOM_MANAGER.get_room(room_id)
    if not room:
        emit('ERROR', {'code': 'ROOM_NOT_FOUND', 'message': 'Room not found.'})
        return

    res = room.resign(request.sid)
    if "error" in res:
        emit('ERROR', {'code': res['error'], 'message': res['message']})
        return

    socketio.emit('MATCH_ENDED', {
        'action': 'MATCH_ENDED',
        'roomId': room.room_id,
        'winner': res['winner'],
        'reason': res['reason'],
        'finalFen': res['finalFen']
    }, to=room.room_id)
    _persist_room_match_async(room, res['winner'], res['reason'], res['finalFen'])


@socketio.on('PING')
def handle_ping(data):
    timestamp = data.get('timestamp') if isinstance(data, dict) else None
    emit('PONG', {'timestamp': timestamp})


if __name__ == '__main__':
    port = int(os.environ.get('PORT', 7860))
    print(f"[Last Pawn Backend] Starting Flask-SocketIO server on port {port}...")
    socketio.run(app, host='0.0.0.0', port=port, debug=False)
