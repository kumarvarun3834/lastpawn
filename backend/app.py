import os
import secrets
import time

from flask import Flask, g, jsonify
from flask_cors import CORS

from engine import STOCKFISH_PATH
from engine_routes import engine_bp
from firebase_admin_service import get_firebase_status, init_firebase, require_admin
from matchmaking_routes import matchmaking_bp
from pvp_sockets import register_socket_handlers
from realtime_hub import MATCHMAKING, PRESENCE, RATE_LIMITER
from rooms import ROOM_MANAGER
from runtime import (
    API_VERSION,
    build_health_payload,
    socketio,
    start_background_sweeper,
)
from social_routes import social_bp

app = Flask(__name__)
_env_secret = os.environ.get("SECRET_KEY")
if _env_secret:
    app.config["SECRET_KEY"] = _env_secret
else:
    app.config["SECRET_KEY"] = secrets.token_hex(32)
    print("[Last Pawn Backend] Warning: SECRET_KEY not set; using ephemeral random secret.")

CORS(app, resources={r"/*": {"origins": "*"}})
socketio.init_app(app)

# Attempt eager Firebase Admin SDK initialization (non-fatal if credentials not set)
init_firebase()

app.register_blueprint(engine_bp)
app.register_blueprint(matchmaking_bp)
app.register_blueprint(social_bp)
register_socket_handlers(socketio)
start_background_sweeper()


@app.route("/", methods=["GET"])
def index():
    return jsonify(build_health_payload())


@app.route("/health", methods=["GET"])
def health():
    return jsonify(build_health_payload())


@app.route("/api/v1/admin/status", methods=["GET"])
@require_admin(permission="backends.read")
def admin_status_endpoint():
    """Admin-protected status endpoint verifying Firebase ID token + admin/{uid} permissions."""
    pres_stats = PRESENCE.stats()
    return jsonify(
        {
            "status": "UP",
            "version": API_VERSION,
            "adminUid": g.firebase_user["uid"],
            "stockfishAvailable": os.path.exists(STOCKFISH_PATH),
            "activeRooms": len(ROOM_MANAGER.rooms),
            "queueSize": MATCHMAKING.size(),
            "onlineUsers": pres_stats["onlineUsers"],
            "searchingUsers": pres_stats["searchingUsers"],
            "inGameUsers": pres_stats["inGameUsers"],
            "firebase": get_firebase_status(),
            "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        }
    )


__all__ = [
    "API_VERSION",
    "MATCHMAKING",
    "PRESENCE",
    "RATE_LIMITER",
    "ROOM_MANAGER",
    "app",
    "socketio",
]

if __name__ == "__main__":
    port = int(os.environ.get("PORT", 7860))
    print(f"[Last Pawn Backend] Starting Flask-SocketIO server on port {port}...")
    socketio.run(app, host="0.0.0.0", port=port, debug=False)
