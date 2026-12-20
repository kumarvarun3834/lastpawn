import os
import threading
import time
from typing import Any, Dict, Optional

from flask import request
from flask_socketio import SocketIO

from engine import STOCKFISH_PATH
from firebase_admin_service import (
    get_firebase_status,
    is_anonymous_claims,
    is_firebase_enabled,
    record_match_and_update_stats,
    verify_id_token,
)
from realtime_hub import MATCHMAKING, PRESENCE
from rooms import ROOM_MANAGER

API_VERSION = "1.2.0"
DISCONNECT_GRACE_SECONDS = 30
QR_ROOM_TTL_SECONDS = 120
INVITE_TTL_SECONDS = 60

# Shared Socket.IO server instance; bound to Flask app in app.py.
socketio = SocketIO(
    cors_allowed_origins="*",
    async_mode="threading",
    ping_timeout=30,
    ping_interval=10,
)


def user_channel(uid: str) -> str:
    return f"user:{uid}"


def now_ms() -> int:
    return int(time.time() * 1000)


def get_client_ip() -> str:
    forwarded_for = request.headers.get("X-Forwarded-For", "")
    if forwarded_for:
        return forwarded_for.split(",")[0].strip()
    return request.remote_addr or "unknown"


def build_health_payload() -> dict:
    pres_stats = PRESENCE.stats()
    return {
        "status": "UP",
        "name": "Last Pawn Real-Time Backend API",
        "version": API_VERSION,
        "engine": "Stockfish UCI (Python-Chess)",
        "stockfishAvailable": os.path.exists(STOCKFISH_PATH),
        "activeRooms": len(ROOM_MANAGER.rooms),
        "queueSize": MATCHMAKING.size(),
        "onlineUsers": pres_stats["onlineUsers"],
        "searchingUsers": pres_stats["searchingUsers"],
        "inGameUsers": pres_stats["inGameUsers"],
        "firebase": get_firebase_status(),
        "serverTimeMs": now_ms(),
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "endpoints": {
            "health": "/health",
            "botMove": "POST /api/v1/bot/move",
            "analyze": "POST /api/v1/analyze",
            "recordMatch": "POST /api/v1/matches/record",
            "presencePing": "POST /api/v1/presence/ping",
            "presenceOffline": "POST /api/v1/presence/offline",
            "matchmakingPing": "POST /api/v1/matchmaking/ping",
            "matchmakingCancel": "POST /api/v1/matchmaking/cancel",
            "qrRoom": "POST /api/v1/pvp/qr-room",
            "searchPlayers": "GET /api/v1/players/search",
            "friendRequest": "POST /api/v1/friends/request",
            "friendRespond": "POST /api/v1/friends/respond",
            "inviteSend": "POST /api/v1/invites/send",
            "inviteRespond": "POST /api/v1/invites/respond",
            "adminStatus": "GET /api/v1/admin/status",
        },
    }


def resolve_verified_user(data: dict) -> Dict[str, Any]:
    """Returns {uid, claims} for a verified non-anonymous Firebase ID token, else empty dict."""
    token = data.get("idToken") if isinstance(data, dict) else None
    if not isinstance(token, str) or not token.strip():
        return {}
    claims = verify_id_token(token)
    if not claims or is_anonymous_claims(claims):
        return {}
    uid = str(claims.get("uid") or "")
    if not uid:
        return {}
    return {"uid": uid, "claims": claims}


def resolve_verified_uid(data: dict) -> str:
    return resolve_verified_user(data).get("uid", "")


def persist_room_match_async(room, winner_code: Optional[str], reason: str, final_fen: str) -> None:
    """Persists completed PvP matches using the true assigned White/Black seats."""
    if room.persisted or not is_firebase_enabled():
        return
    white_uid = room.white_uid or ""
    black_uid = room.black_uid or ""
    if not white_uid and not black_uid:
        return

    room.persisted = True
    winner = "white" if winner_code == "W" else ("black" if winner_code == "B" else "draw")
    pgn = room.to_pgn()
    moves = [{"san": san} for san in room.moves_history]
    white_name = room.white_name
    black_name = room.black_name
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
                update_stats=room.is_rated,
            )
        except Exception as exc:
            print(f"[FirebaseAdmin] Failed to persist room match ({type(exc).__name__}).")

    threading.Thread(target=_job, daemon=True).start()


def emit_match_bundle(room) -> None:
    """Broadcasts MATCH_FOUND, unified CSPRNG SIDE_ROLL, and MATCH_STARTED."""
    roll = room.roll_payload or {}
    state = room.to_dict()

    found_payload = {
        "action": "MATCH_FOUND",
        "roomId": room.room_id,
        "mode": room.mode,
        "timeControl": room.time_control,
        "isRated": room.is_rated,
        "isUntimed": room.is_untimed,
        "initialTimeMs": room.initial_time_ms,
        "incrementMs": room.increment_ms,
        "whiteUid": room.white_uid or "",
        "whiteName": room.white_name,
        "whiteElo": room.white_elo,
        "blackUid": room.black_uid or "",
        "blackName": room.black_name,
        "blackElo": room.black_elo,
        "serverTimeMs": now_ms(),
        "room": state,
    }

    roll_payload = {
        "action": "SIDE_ROLL",
        **roll,
    }

    started_payload = {
        "action": "MATCH_STARTED",
        "roomId": room.room_id,
        "initialFen": room.board.fen(),
        "currentTurn": "W",
        "whitePlayer": room.white_name,
        "blackPlayer": room.black_name,
        "whiteUid": room.white_uid or "",
        "blackUid": room.black_uid or "",
        "whiteElo": room.white_elo,
        "blackElo": room.black_elo,
        "timeControl": room.time_control,
        "isUntimed": room.is_untimed,
        "whiteTimeMs": room.white_time_ms,
        "blackTimeMs": room.black_time_ms,
        "incrementMs": room.increment_ms,
        "roll": roll,
        "serverTimeMs": now_ms(),
    }

    if room.host_sid:
        socketio.emit(
            "PLAYER_TOKEN",
            {
                "roomId": room.room_id,
                "playerToken": room.host_token,
                "assignedColor": room.get_color_for_sid(room.host_sid),
            },
            to=room.host_sid,
        )
    if room.guest_sid:
        socketio.emit(
            "PLAYER_TOKEN",
            {
                "roomId": room.room_id,
                "playerToken": room.guest_token,
                "assignedColor": room.get_color_for_sid(room.guest_sid),
            },
            to=room.guest_sid,
        )

    socketio.emit("MATCH_FOUND", found_payload, to=room.room_id)
    socketio.emit("SIDE_ROLL", roll_payload, to=room.room_id)
    socketio.emit("MATCH_STARTED", started_payload, to=room.room_id)

    # Mirror MATCH_FOUND to personal channels in case one player hasn't joined the Socket.IO room yet.
    for uid, token, color in (
        (room.host_uid, room.host_token, room.get_color_for_uid(room.host_uid or "")),
        (room.guest_uid, room.guest_token, room.get_color_for_uid(room.guest_uid or "")),
    ):
        if uid:
            socketio.emit(
                "MATCH_FOUND",
                {**found_payload, "playerToken": token, "assignedColor": color},
                to=user_channel(uid),
            )
            PRESENCE.ping(
                uid=uid,
                status="in_game",
                room_id=room.room_id,
            )


def schedule_disconnect_forfeit(room, role: str) -> None:
    def _on_expire():
        res = room.forfeit_disconnected_role(role)
        if not res:
            return
        socketio.emit(
            "MATCH_ENDED",
            {
                "action": "MATCH_ENDED",
                "roomId": room.room_id,
                "winner": res["winner"],
                "reason": res["reason"],
                "finalFen": res["finalFen"],
            },
            to=room.room_id,
        )
        persist_room_match_async(room, res["winner"], res["reason"], res["finalFen"])

    timer = threading.Timer(DISCONNECT_GRACE_SECONDS, _on_expire)
    timer.daemon = True
    with room.lock:
        old = room.disconnect_timers.pop(role, None)
        if old:
            old.cancel()
        room.disconnect_timers[role] = timer
    timer.start()


def create_matched_room(entry_a: Dict[str, Any], entry_b: Dict[str, Any], mode: str = "random"):
    room = ROOM_MANAGER.create_room(
        host_sid=entry_a.get("sid") or "",
        host_name=entry_a.get("name") or "Player 1",
        time_control=entry_a.get("timeControl") or "10+0",
        host_uid=entry_a.get("uid"),
        host_elo=int(entry_a.get("elo") or 0),
        is_rated=bool(entry_a.get("isRated", True)),
        mode=mode,
    )
    room.join_guest(
        guest_sid=entry_b.get("sid") or "",
        guest_name=entry_b.get("name") or "Player 2",
        guest_uid=entry_b.get("uid"),
        guest_elo=int(entry_b.get("elo") or 0),
        randomize_colors=True,
    )
    for sid in (room.host_sid, room.guest_sid):
        if sid:
            try:
                socketio.server.enter_room(sid, room.room_id)
            except Exception:
                pass
    MATCHMAKING.record_match(entry_a.get("uid") or "", entry_b.get("uid") or "", room.room_id)
    emit_match_bundle(room)
    return room


def start_background_sweeper() -> None:
    # ponytail: single-process gthread sweeper; move to external cron/Redis TTL if scaling beyond 1 worker.
    def _loop():
        while True:
            time.sleep(60)
            try:
                ROOM_MANAGER.cleanup_stale_rooms()
                PRESENCE.prune_stale()
                MATCHMAKING.prune()
            except Exception:
                pass

    threading.Thread(target=_loop, daemon=True).start()
