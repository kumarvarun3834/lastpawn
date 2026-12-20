import os
import secrets
import time
from flask import Flask, request, jsonify
from flask_cors import CORS
from flask_socketio import SocketIO, emit, join_room
from engine import calculate_bot_move, analyze_pgn, STOCKFISH_PATH
from rooms import ROOM_MANAGER

API_VERSION = "1.0.0"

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
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "endpoints": {
            "health": "/health",
            "botMove": "POST /api/v1/bot/move",
            "analyze": "POST /api/v1/analyze"
        }
    }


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

    room = ROOM_MANAGER.create_room(request.sid, host_name, time_control)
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

    if not isinstance(room_code, str) or not room_code.strip():
        emit('ERROR', {'code': 'INVALID_ROOM_CODE', 'message': 'Parameter roomCode is required.'})
        return

    room = ROOM_MANAGER.get_room(room_code.strip())
    if not room:
        emit('ERROR', {'code': 'ROOM_NOT_FOUND', 'message': f"Room '{room_code}' does not exist."})
        return

    success = room.join_guest(request.sid, guest_name)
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
        socketio.emit('MATCH_ENDED', {
            'action': 'MATCH_ENDED',
            'roomId': room.room_id,
            'winner': res['winner'],
            'reason': 'checkmate' if res['isCheckmate'] else 'draw',
            'finalFen': res['fen']
        }, to=room.room_id)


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


@socketio.on('PING')
def handle_ping(data):
    timestamp = data.get('timestamp') if isinstance(data, dict) else None
    emit('PONG', {'timestamp': timestamp})


if __name__ == '__main__':
    port = int(os.environ.get('PORT', 7860))
    print(f"[Last Pawn Backend] Starting Flask-SocketIO server on port {port}...")
    socketio.run(app, host='0.0.0.0', port=port, debug=False)
