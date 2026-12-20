import secrets

from flask import request
from flask_socketio import emit, join_room

from firebase_admin_service import get_public_player_summary
from realtime_hub import MATCHMAKING, PRESENCE, compute_short_id
from rooms import ROOM_MANAGER
from runtime import (
    DISCONNECT_GRACE_SECONDS,
    QR_ROOM_TTL_SECONDS,
    emit_match_bundle,
    now_ms,
    persist_room_match_async,
    resolve_verified_uid,
    resolve_verified_user,
    schedule_disconnect_forfeit,
    user_channel,
)


def register_socket_handlers(socketio) -> None:
    """Registers all real-time PvP and social Socket.IO event handlers."""

    @socketio.on("connect")
    def handle_connect():
        emit(
            "CONNECTED",
            {
                "message": "Connected to Last Pawn WebSocket Server",
                "sid": request.sid,
                "serverTimeMs": now_ms(),
            },
        )

    @socketio.on("AUTH_IDENTIFY")
    def handle_auth_identify(data):
        user = resolve_verified_user(data if isinstance(data, dict) else {})
        if not user:
            emit("ERROR", {"code": "INVALID_AUTH_TOKEN", "message": "Valid Firebase token required."})
            return
        uid = user["uid"]
        join_room(user_channel(uid))
        summary = get_public_player_summary(uid) or {}
        snap = PRESENCE.bind_socket(
            uid=uid,
            sid=request.sid,
            name=summary.get("name") or str((data or {}).get("displayName") or "Player"),
            elo=summary.get("elo"),
        )
        emit("AUTH_IDENTIFIED", {"uid": uid, "shortId": compute_short_id(uid), "presence": snap})

    @socketio.on("disconnect")
    def handle_disconnect():
        uid = PRESENCE.unbind_socket(request.sid)
        if uid:
            MATCHMAKING.cancel(uid)
        affected = ROOM_MANAGER.handle_disconnect(request.sid)
        for room_id, notify_opponent in affected:
            if notify_opponent:
                room = ROOM_MANAGER.get_room(room_id)
                if room:
                    role = "host" if "host" in room.disconnected_sids else "guest"
                    schedule_disconnect_forfeit(room, role)
                emit(
                    "OPPONENT_DISCONNECTED",
                    {"roomId": room_id, "gracePeriodSeconds": DISCONNECT_GRACE_SECONDS},
                    to=room_id,
                )

    @socketio.on("CREATE_ROOM")
    def handle_create_room(data):
        data = data if isinstance(data, dict) else {}
        host_name = str(data.get("displayName") or "Player 1")[:80]
        time_control = str(data.get("timeControl") or "10+0")[:20]
        is_rated = bool(data.get("isRated", False))
        mode = "qr" if data.get("mode") == "qr" else "room"
        host_uid = resolve_verified_uid(data) or None
        host_elo = 0
        if host_uid:
            join_room(user_channel(host_uid))
            summary = get_public_player_summary(host_uid) or {}
            host_elo = int(summary.get("elo") or 0)
            PRESENCE.bind_socket(uid=host_uid, sid=request.sid, name=host_name, elo=host_elo)

        room = ROOM_MANAGER.create_room(
            request.sid,
            host_name,
            time_control,
            host_uid=host_uid,
            host_elo=host_elo,
            is_rated=is_rated,
            mode=mode,
            qr_ttl_seconds=QR_ROOM_TTL_SECONDS if mode == "qr" else None,
        )
        join_room(room.room_id)

        payload = {
            "action": "ROOM_CREATED",
            "roomId": room.room_id,
            "assignedColor": "PENDING",
            "playerToken": room.host_token,
            "room": room.to_dict(),
        }
        if room.qr_join_token:
            payload["joinToken"] = room.qr_join_token
            payload["joinUrl"] = f"https://lastpawn.web.app/join/{room.room_id}?t={room.qr_join_token}"
        emit("ROOM_CREATED", payload)

    def _perform_room_join(data: dict, require_qr_token: bool = False):
        data = data if isinstance(data, dict) else {}
        room_code = data.get("roomCode") or data.get("roomId")
        guest_name = str(data.get("displayName") or "Player 2")[:80]
        join_token = data.get("joinToken") or data.get("t")
        guest_uid = resolve_verified_uid(data) or None
        guest_elo = 0

        if guest_uid:
            join_room(user_channel(guest_uid))
            summary = get_public_player_summary(guest_uid) or {}
            guest_elo = int(summary.get("elo") or 0)
            PRESENCE.bind_socket(uid=guest_uid, sid=request.sid, name=guest_name, elo=guest_elo)

        if not isinstance(room_code, str) or not room_code.strip():
            emit("ERROR", {"code": "INVALID_ROOM_CODE", "message": "Parameter roomCode is required."})
            return

        room = ROOM_MANAGER.get_room(room_code.strip())
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": f"Room '{room_code}' does not exist or expired."})
            return

        if room.is_qr_expired():
            ROOM_MANAGER.remove_room(room.room_id)
            emit("ERROR", {"code": "ROOM_EXPIRED", "message": "This QR match link has expired."})
            return

        if (require_qr_token or room.mode == "qr") and room.qr_join_token:
            if not isinstance(join_token, str) or not secrets.compare_digest(join_token.strip(), room.qr_join_token):
                emit("ERROR", {"code": "INVALID_JOIN_TOKEN", "message": "Invalid or expired QR join token."})
                return

        success = room.join_guest(
            request.sid,
            guest_name,
            guest_uid=guest_uid,
            guest_elo=guest_elo,
            randomize_colors=True,
        )
        if not success:
            emit("ERROR", {"code": "ROOM_FULL", "message": f"Room '{room_code}' is already full or inactive."})
            return

        join_room(room.room_id)
        if room.host_sid:
            try:
                socketio.server.enter_room(room.host_sid, room.room_id)
            except Exception:
                pass

        my_color = room.get_color_for_sid(request.sid)
        opponent_name = room.black_name if my_color == "W" else room.white_name

        emit(
            "ROOM_JOINED",
            {
                "action": "ROOM_JOINED",
                "roomId": room.room_id,
                "assignedColor": my_color,
                "playerToken": room.guest_token,
                "opponentName": opponent_name,
                "roll": room.roll_payload,
            },
        )

        emit_match_bundle(room)

    @socketio.on("JOIN_ROOM")
    def handle_join_room(data):
        _perform_room_join(data, require_qr_token=False)

    @socketio.on("JOIN_QR_ROOM")
    def handle_join_qr_room(data):
        _perform_room_join(data, require_qr_token=True)

    @socketio.on("ATTACH_ROOM")
    def handle_attach_room(data):
        """Attaches a client socket to a matched room (used after HTTP matchmaking/invite accept)."""
        data = data if isinstance(data, dict) else {}
        room_id = str(data.get("roomId") or "").strip()
        player_token = str(data.get("playerToken") or "").strip()
        room = ROOM_MANAGER.get_room(room_id)
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": "Room not found."})
            return
        if player_token == room.host_token:
            room.update_sid_for_seat("host", request.sid)
        elif player_token == room.guest_token:
            room.update_sid_for_seat("guest", request.sid)
        else:
            emit("ERROR", {"code": "INVALID_PLAYER_TOKEN", "message": "Invalid room token."})
            return
        join_room(room.room_id)
        emit(
            "ROOM_ATTACHED",
            {
                "roomId": room.room_id,
                "assignedColor": room.get_color_for_sid(request.sid),
                "room": room.to_dict(),
                "roll": room.roll_payload,
            },
        )

    @socketio.on("RECONNECT")
    def handle_reconnect(data):
        data = data if isinstance(data, dict) else {}
        room_id = str(data.get("roomId") or "").strip()
        player_token = str(data.get("playerToken") or "").strip()
        room = ROOM_MANAGER.get_room(room_id)
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": "Room not found."})
            return
        res = room.reconnect_player(player_token, request.sid)
        if not res:
            emit("ERROR", {"code": "RECONNECT_FAILED", "message": "Invalid player token."})
            return
        join_room(room.room_id)
        emit("RECONNECT_SUCCESS", res)
        emit("OPPONENT_RECONNECTED", {"roomId": room.room_id}, to=room.room_id, include_self=False)

    @socketio.on("RESYNC_STATE")
    def handle_resync_state(data):
        data = data if isinstance(data, dict) else {}
        room = ROOM_MANAGER.get_room(data.get("roomId"))
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": "Room not found."})
            return
        emit("STATE_RESYNCED", room.to_dict())

    @socketio.on("MAKE_MOVE")
    def handle_make_move(data):
        data = data if isinstance(data, dict) else {}
        room_id = data.get("roomId")
        move_str = data.get("san") or data.get("uci")
        is_premove = bool(data.get("isPremove"))

        room = ROOM_MANAGER.get_room(room_id)
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": "Room not found."})
            return

        res = room.make_move(request.sid, move_str, is_premove=is_premove)
        if "error" in res:
            if res["error"] == "TIME_EXPIRED" and "timeoutResult" in res:
                tr = res["timeoutResult"]
                socketio.emit(
                    "MATCH_ENDED",
                    {
                        "action": "MATCH_ENDED",
                        "roomId": room.room_id,
                        "winner": tr["winner"],
                        "reason": tr["reason"],
                        "finalFen": tr["finalFen"],
                    },
                    to=room.room_id,
                )
                persist_room_match_async(room, tr["winner"], tr["reason"], tr["finalFen"])
                return
            emit("INVALID_MOVE", res)
            return

        socketio.emit(
            "MOVE_RELAYED",
            {
                "action": "MOVE_RELAYED",
                "roomId": room.room_id,
                "san": res["san"],
                "uci": res["uci"],
                "fen": res["fen"],
                "nextTurn": res["nextTurn"],
                "isCheckmate": res["isCheckmate"],
                "isDraw": res["isDraw"],
                "winner": res["winner"],
                "whiteTimeMs": res["whiteTimeMs"],
                "blackTimeMs": res["blackTimeMs"],
                "serverTimeMs": res["serverTimeMs"],
            },
            to=room.room_id,
        )

        if res["isCheckmate"] or res["isDraw"]:
            reason = res["reason"] or ("checkmate" if res["isCheckmate"] else "draw")
            socketio.emit(
                "MATCH_ENDED",
                {
                    "action": "MATCH_ENDED",
                    "roomId": room.room_id,
                    "winner": res["winner"],
                    "reason": reason,
                    "finalFen": res["fen"],
                },
                to=room.room_id,
            )
            persist_room_match_async(room, res["winner"], reason, res["fen"])

    @socketio.on("CLAIM_TIMEOUT")
    def handle_claim_timeout(data):
        data = data if isinstance(data, dict) else {}
        room = ROOM_MANAGER.get_room(data.get("roomId"))
        if not room:
            return
        tr = room.check_timeout()
        if tr:
            socketio.emit(
                "MATCH_ENDED",
                {
                    "action": "MATCH_ENDED",
                    "roomId": room.room_id,
                    "winner": tr["winner"],
                    "reason": tr["reason"],
                    "finalFen": tr["finalFen"],
                },
                to=room.room_id,
            )
            persist_room_match_async(room, tr["winner"], tr["reason"], tr["finalFen"])

    @socketio.on("OFFER_DRAW")
    def handle_offer_draw(data):
        data = data if isinstance(data, dict) else {}
        room = ROOM_MANAGER.get_room(data.get("roomId"))
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": "Room not found."})
            return
        res = room.offer_draw(request.sid)
        if "error" in res:
            emit("ERROR", {"code": res["error"], "message": res["message"]})
            return
        emit("DRAW_OFFERED", {"roomId": room.room_id, "offeredBy": res["offeredBy"]}, to=room.room_id, include_self=False)

    @socketio.on("RESPOND_DRAW")
    def handle_respond_draw(data):
        data = data if isinstance(data, dict) else {}
        room = ROOM_MANAGER.get_room(data.get("roomId"))
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": "Room not found."})
            return
        accepted = bool(data.get("accepted", False))
        res = room.respond_draw(request.sid, accepted)
        if "error" in res:
            emit("ERROR", {"code": res["error"], "message": res["message"]})
            return
        if res["status"] == "ACCEPTED":
            socketio.emit(
                "MATCH_ENDED",
                {
                    "action": "MATCH_ENDED",
                    "roomId": room.room_id,
                    "winner": None,
                    "reason": "draw_agreement",
                    "finalFen": res["finalFen"],
                },
                to=room.room_id,
            )
            persist_room_match_async(room, None, "draw_agreement", res["finalFen"])
        else:
            emit("DRAW_DECLINED", {"roomId": room.room_id}, to=room.room_id, include_self=False)

    @socketio.on("REMATCH_OFFER")
    def handle_rematch_offer(data):
        data = data if isinstance(data, dict) else {}
        room = ROOM_MANAGER.get_room(data.get("roomId"))
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": "Room not found."})
            return
        res = room.offer_rematch(request.sid)
        if "error" in res:
            emit("ERROR", {"code": res["error"], "message": res["message"]})
            return
        emit("REMATCH_OFFERED", {"roomId": room.room_id, "offeredBy": res["offeredBy"]}, to=room.room_id, include_self=False)

    @socketio.on("REMATCH_ACCEPT")
    def handle_rematch_accept(data):
        data = data if isinstance(data, dict) else {}
        room = ROOM_MANAGER.get_room(data.get("roomId"))
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": "Room not found."})
            return
        res = room.accept_rematch(request.sid)
        if "error" in res:
            emit("ERROR", {"code": res["error"], "message": res["message"]})
            return
        emit_match_bundle(room)

    @socketio.on("RESIGN")
    def handle_resign(data):
        data = data if isinstance(data, dict) else {}
        room = ROOM_MANAGER.get_room(data.get("roomId"))
        if not room:
            emit("ERROR", {"code": "ROOM_NOT_FOUND", "message": "Room not found."})
            return

        res = room.resign(request.sid)
        if "error" in res:
            emit("ERROR", {"code": res["error"], "message": res["message"]})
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

    @socketio.on("PING")
    def handle_ping(data):
        timestamp = data.get("timestamp") if isinstance(data, dict) else None
        uid = PRESENCE.get_uid_for_sid(request.sid)
        if uid:
            PRESENCE.ping(uid=uid, status="online")
        emit("PONG", {"timestamp": timestamp, "serverTimeMs": now_ms()})
