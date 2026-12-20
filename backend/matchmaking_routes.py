from flask import Blueprint, g, jsonify, request

from firebase_admin_service import (
    count_pending_social,
    get_public_player_summary,
    require_auth,
)
from realtime_hub import MATCHMAKING, PRESENCE
from rooms import ROOM_MANAGER
from runtime import QR_ROOM_TTL_SECONDS, create_matched_room, now_ms, socketio

matchmaking_bp = Blueprint("matchmaking", __name__)


@matchmaking_bp.route("/api/v1/presence/ping", methods=["POST"])
@require_auth(allow_anonymous=False)
def presence_ping_endpoint():
    """Active user connection webhook sent every ~25-30s."""
    data = request.get_json(silent=True) or {}
    uid = g.firebase_user["uid"]
    status = str(data.get("status") or "online").lower()
    room_id = data.get("roomId")

    active_room = ROOM_MANAGER.find_active_room_for_uid(uid)
    if active_room:
        status = "in_game"
        room_id = active_room.room_id

    snapshot = PRESENCE.ping(
        uid=uid,
        name=str(data.get("name") or "")[:80],
        username=str(data.get("username") or "")[:120],
        avatar_url=str(data.get("avatarUrl") or "")[:500],
        elo=data.get("elo") if isinstance(data.get("elo"), (int, float)) else None,
        rank=str(data.get("rank") or "")[:30],
        status=status,
        room_id=room_id if isinstance(room_id, str) else None,
    )

    pending_room_id = MATCHMAKING.peek_pending_match(uid)
    pending_match = None
    if pending_room_id:
        room = ROOM_MANAGER.get_room(pending_room_id)
        if room:
            pending_match = {
                "roomId": room.room_id,
                "assignedColor": room.get_color_for_uid(uid),
                "playerToken": room.host_token if room.host_uid == uid else room.guest_token,
                "room": room.to_dict(),
            }

    social_counts = count_pending_social(uid)
    stats = PRESENCE.stats()

    return jsonify(
        {
            "status": "OK",
            "presence": snapshot,
            "serverTimeMs": now_ms(),
            "onlineUsers": stats["onlineUsers"],
            "searchingUsers": stats["searchingUsers"],
            "pendingRequests": social_counts["pendingRequests"],
            "pendingInvites": social_counts["pendingInvites"],
            "pendingMatch": pending_match,
        }
    )


@matchmaking_bp.route("/api/v1/presence/offline", methods=["POST"])
@require_auth(allow_anonymous=False)
def presence_offline_endpoint():
    uid = g.firebase_user["uid"]
    MATCHMAKING.cancel(uid)
    PRESENCE.mark_offline(uid)
    return jsonify({"status": "OFFLINE", "uid": uid})


@matchmaking_bp.route("/api/v1/presence/batch", methods=["POST"])
@require_auth(allow_anonymous=False)
def presence_batch_endpoint():
    data = request.get_json(silent=True) or {}
    uids = data.get("uids") if isinstance(data.get("uids"), list) else []
    clean_uids = [str(u) for u in uids[:100] if isinstance(u, str) and u.strip()]
    return jsonify(
        {
            "statuses": PRESENCE.get_statuses(clean_uids),
            "serverTimeMs": now_ms(),
        }
    )


@matchmaking_bp.route("/api/v1/matchmaking/ping", methods=["POST"])
@require_auth(allow_anonymous=False)
def matchmaking_ping_endpoint():
    """Searching webhook: enters queue, refreshes heartbeat, and matches atomically."""
    data = request.get_json(silent=True) or {}
    uid = g.firebase_user["uid"]
    time_control = str(data.get("timeControl") or "10+0").strip()[:20]
    is_rated = bool(data.get("isRated", True))
    sid = data.get("socketId") if isinstance(data.get("socketId"), str) else PRESENCE.get_sid(uid)

    summary = get_public_player_summary(uid) or {}
    name = str(data.get("displayName") or summary.get("name") or "Player")[:80]
    elo = int(summary.get("elo", data.get("elo") or 0) or 0)

    PRESENCE.ping(
        uid=uid,
        name=name,
        username=summary.get("username") or "",
        elo=elo,
        rank=summary.get("rank") or "UNRANKED",
        status="searching",
        sid=sid,
    )

    state, pair, existing_room_id = MATCHMAKING.enqueue_and_try_match(
        uid=uid,
        sid=sid,
        name=name,
        elo=elo,
        time_control=time_control,
        is_rated=is_rated,
    )

    if state == "ALREADY_MATCHED" and existing_room_id:
        room = ROOM_MANAGER.get_room(existing_room_id)
        if room:
            return jsonify(
                {
                    "status": "MATCH_FOUND",
                    "roomId": room.room_id,
                    "assignedColor": room.get_color_for_uid(uid),
                    "playerToken": room.host_token if room.host_uid == uid else room.guest_token,
                    "room": room.to_dict(),
                    "roll": room.roll_payload,
                    "serverTimeMs": now_ms(),
                }
            )
        MATCHMAKING.pop_pending_match(uid)

    if state == "MATCHED" and pair:
        entry_a, entry_b = pair
        room = create_matched_room(entry_a, entry_b, mode="random")
        return jsonify(
            {
                "status": "MATCH_FOUND",
                "roomId": room.room_id,
                "assignedColor": room.get_color_for_uid(uid),
                "playerToken": room.host_token if room.host_uid == uid else room.guest_token,
                "room": room.to_dict(),
                "roll": room.roll_payload,
                "serverTimeMs": now_ms(),
            }
        )

    return (
        jsonify(
            {
                "status": "SEARCHING",
                "queueSize": MATCHMAKING.size(),
                "timeControl": time_control,
                "serverTimeMs": now_ms(),
            }
        ),
        202,
    )


@matchmaking_bp.route("/api/v1/matchmaking/cancel", methods=["POST"])
@require_auth(allow_anonymous=False)
def matchmaking_cancel_endpoint():
    uid = g.firebase_user["uid"]
    removed = MATCHMAKING.cancel(uid)
    PRESENCE.ping(uid=uid, status="online")
    return jsonify({"status": "CANCELLED", "wasQueued": removed})


@matchmaking_bp.route("/api/v1/pvp/qr-room", methods=["POST"])
@require_auth(allow_anonymous=False)
def create_qr_room_endpoint():
    """Creates a short-lived (2m) QR lobby room with single-use join token."""
    data = request.get_json(silent=True) or {}
    uid = g.firebase_user["uid"]
    time_control = str(data.get("timeControl") or "10+0").strip()[:20]
    is_rated = bool(data.get("isRated", False))
    sid = data.get("socketId") if isinstance(data.get("socketId"), str) else (PRESENCE.get_sid(uid) or "")

    summary = get_public_player_summary(uid) or {}
    name = str(data.get("displayName") or summary.get("name") or "Player")[:80]
    elo = int(summary.get("elo", 0) or 0)

    room = ROOM_MANAGER.create_room(
        host_sid=sid,
        host_name=name,
        time_control=time_control,
        host_uid=uid,
        host_elo=elo,
        is_rated=is_rated,
        mode="qr",
        qr_ttl_seconds=QR_ROOM_TTL_SECONDS,
    )
    if sid:
        try:
            socketio.server.enter_room(sid, room.room_id)
        except Exception:
            pass

    join_url = f"https://lastpawn.web.app/join/{room.room_id}?t={room.qr_join_token}"
    return (
        jsonify(
            {
                "status": "CREATED",
                "roomId": room.room_id,
                "joinToken": room.qr_join_token,
                "joinUrl": join_url,
                "playerToken": room.host_token,
                "expiresAtMs": int((room.qr_expires_at or 0) * 1000),
                "room": room.to_dict(),
            }
        ),
        201,
    )
