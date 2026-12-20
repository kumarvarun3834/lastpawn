from flask import Blueprint, g, jsonify, request

from firebase_admin_service import (
    create_match_invite_doc,
    get_match_invite_doc,
    get_public_player_summary,
    is_blocked,
    remove_mutual_friend,
    require_auth,
    respond_friend_request,
    search_players,
    send_friend_request,
    update_match_invite_status,
)
from realtime_hub import PRESENCE, RATE_LIMITER, compute_short_id
from rooms import ROOM_MANAGER
from runtime import (
    INVITE_TTL_SECONDS,
    emit_match_bundle,
    now_ms,
    socketio,
    user_channel,
)

social_bp = Blueprint("social", __name__)


@social_bp.route("/api/v1/players/search", methods=["GET"])
@require_auth(allow_anonymous=False)
def search_players_endpoint():
    caller_uid = g.firebase_user["uid"]
    q = str(request.args.get("q") or "").strip()[:120]
    try:
        limit = int(request.args.get("limit") or 20)
    except ValueError:
        limit = 20

    results = search_players(
        query_text=q,
        caller_uid=caller_uid,
        limit=limit,
        presence_getter=PRESENCE.get_statuses,
    )
    return jsonify({"query": q, "results": results, "count": len(results)})


@social_bp.route("/api/v1/friends/request", methods=["POST"])
@require_auth(allow_anonymous=False)
def friend_request_endpoint():
    caller_uid = g.firebase_user["uid"]
    if not RATE_LIMITER.allow(f"fr:{caller_uid}", max_requests=10, window_seconds=60):
        return jsonify({"error": "RATE_LIMITED", "message": "Too many friend requests. Try again shortly."}), 429

    data = request.get_json(silent=True) or {}
    to_uid = str(data.get("toUid") or "").strip()
    source = str(data.get("source") or "search").strip()

    res = send_friend_request(from_uid=caller_uid, to_uid=to_uid, source=source)
    if "error" in res:
        code = 404 if res["error"] == "PLAYER_NOT_FOUND" else 400
        return jsonify(res), code

    if res.get("status") == "PENDING":
        socketio.emit(
            "FRIEND_REQUEST_RECEIVED",
            {
                "requestId": res["requestId"],
                "fromUid": caller_uid,
                "fromName": res.get("fromName", "Player"),
                "source": source,
            },
            to=user_channel(to_uid),
        )
    elif res.get("status") == "ACCEPTED":
        socketio.emit(
            "FRIEND_REQUEST_UPDATED",
            {"requestId": res["requestId"], "status": "accepted", "byUid": caller_uid},
            to=user_channel(to_uid),
        )

    return jsonify(res), 201


@social_bp.route("/api/v1/friends/respond", methods=["POST"])
@require_auth(allow_anonymous=False)
def friend_respond_endpoint():
    caller_uid = g.firebase_user["uid"]
    data = request.get_json(silent=True) or {}
    request_id = str(data.get("requestId") or "").strip()
    action = str(data.get("action") or "").strip().lower()

    res = respond_friend_request(caller_uid=caller_uid, request_id=request_id, action=action)
    if "error" in res:
        status = 403 if res["error"] == "FORBIDDEN" else (404 if res["error"] == "NOT_FOUND" else 400)
        return jsonify(res), status

    other_uid = res["fromUid"] if caller_uid == res["toUid"] else res["toUid"]
    socketio.emit(
        "FRIEND_REQUEST_UPDATED",
        {
            "requestId": request_id,
            "status": res["status"].lower(),
            "byUid": caller_uid,
            "byName": res.get("toName") or res.get("fromName") or "Player",
        },
        to=user_channel(other_uid),
    )
    return jsonify(res)


@social_bp.route("/api/v1/friends/<friend_uid>", methods=["DELETE"])
@require_auth(allow_anonymous=False)
def friend_remove_endpoint(friend_uid: str):
    caller_uid = g.firebase_user["uid"]
    res = remove_mutual_friend(caller_uid, str(friend_uid).strip())
    if "error" in res:
        return jsonify(res), 400
    return jsonify(res)


@social_bp.route("/api/v1/invites/send", methods=["POST"])
@require_auth(allow_anonymous=False)
def invite_send_endpoint():
    caller_uid = g.firebase_user["uid"]
    data = request.get_json(silent=True) or {}
    to_uid = str(data.get("toUid") or "").strip()
    time_control = str(data.get("timeControl") or "10+0").strip()[:20]
    is_rated = bool(data.get("isRated", False))
    sid = data.get("socketId") if isinstance(data.get("socketId"), str) else (PRESENCE.get_sid(caller_uid) or "")

    if not to_uid or to_uid == caller_uid:
        return jsonify({"error": "INVALID_TARGET", "message": "Invalid opponent UID."}), 400
    if is_blocked(to_uid, caller_uid) or is_blocked(caller_uid, to_uid):
        return jsonify({"error": "BLOCKED", "message": "Cannot invite this player."}), 403
    if not RATE_LIMITER.allow(f"inv:{caller_uid}:{to_uid}", max_requests=2, window_seconds=60):
        return jsonify({"error": "RATE_LIMITED", "message": "Please wait before inviting again."}), 429

    sender = get_public_player_summary(caller_uid) or {"name": "Player", "elo": 0}
    target = get_public_player_summary(to_uid)
    if not target:
        return jsonify({"error": "PLAYER_NOT_FOUND", "message": "Player not found."}), 404

    room = ROOM_MANAGER.create_room(
        host_sid=sid,
        host_name=sender["name"],
        time_control=time_control,
        host_uid=caller_uid,
        host_elo=int(sender.get("elo") or 0),
        is_rated=is_rated,
        mode="invite",
        qr_ttl_seconds=INVITE_TTL_SECONDS + 30,
    )
    if sid:
        try:
            socketio.server.enter_room(sid, room.room_id)
        except Exception:
            pass

    invite = create_match_invite_doc(
        from_uid=caller_uid,
        from_name=sender["name"],
        to_uid=to_uid,
        to_name=target["name"],
        time_control=time_control,
        is_rated=is_rated,
        room_id=room.room_id,
        ttl_seconds=INVITE_TTL_SECONDS,
    )
    if not invite:
        ROOM_MANAGER.remove_room(room.room_id)
        return jsonify({"error": "FIREBASE_UNAVAILABLE", "message": "Database unavailable."}), 503

    socketio.emit(
        "MATCH_INVITE_RECEIVED",
        {
            "inviteId": invite["inviteId"],
            "roomId": room.room_id,
            "fromUid": caller_uid,
            "fromName": sender["name"],
            "fromShortId": compute_short_id(caller_uid),
            "timeControl": time_control,
            "isRated": is_rated,
            "expiresAtMs": invite["expiresAtMs"],
        },
        to=user_channel(to_uid),
    )

    return (
        jsonify(
            {
                "status": "INVITED",
                "inviteId": invite["inviteId"],
                "roomId": room.room_id,
                "playerToken": room.host_token,
                "expiresAtMs": invite["expiresAtMs"],
            }
        ),
        201,
    )


@social_bp.route("/api/v1/invites/respond", methods=["POST"])
@require_auth(allow_anonymous=False)
def invite_respond_endpoint():
    caller_uid = g.firebase_user["uid"]
    data = request.get_json(silent=True) or {}
    invite_id = str(data.get("inviteId") or "").strip()
    action = str(data.get("action") or "").strip().lower()
    sid = data.get("socketId") if isinstance(data.get("socketId"), str) else (PRESENCE.get_sid(caller_uid) or "")

    if action not in ("accept", "decline", "cancel"):
        return jsonify({"error": "INVALID_ACTION", "message": "action must be accept, decline, or cancel."}), 400

    invite = get_match_invite_doc(invite_id)
    if not invite:
        return jsonify({"error": "NOT_FOUND", "message": "Invite not found."}), 404
    if invite.get("status") != "pending":
        return jsonify({"error": "NOT_PENDING", "message": "Invite is no longer active."}), 400

    from_uid = str(invite.get("fromUid") or "")
    to_uid = str(invite.get("toUid") or "")
    room_id = str(invite.get("roomId") or "")

    if action == "cancel":
        if caller_uid != from_uid:
            return jsonify({"error": "FORBIDDEN", "message": "Only sender can cancel."}), 403
        update_match_invite_status(invite_id, "cancelled", target_uid=to_uid)
        ROOM_MANAGER.remove_room(room_id)
        socketio.emit("MATCH_INVITE_CANCELLED", {"inviteId": invite_id, "roomId": room_id}, to=user_channel(to_uid))
        return jsonify({"status": "CANCELLED", "inviteId": invite_id})

    if caller_uid != to_uid:
        return jsonify({"error": "FORBIDDEN", "message": "Only recipient can respond."}), 403

    if int(invite.get("expiresAtMs") or 0) <= now_ms():
        update_match_invite_status(invite_id, "expired", target_uid=to_uid)
        ROOM_MANAGER.remove_room(room_id)
        return jsonify({"error": "INVITE_EXPIRED", "message": "Invite has expired."}), 410

    if action == "decline":
        update_match_invite_status(invite_id, "declined", target_uid=to_uid)
        ROOM_MANAGER.remove_room(room_id)
        socketio.emit(
            "MATCH_INVITE_CANCELLED",
            {"inviteId": invite_id, "roomId": room_id, "reason": "declined"},
            to=user_channel(from_uid),
        )
        return jsonify({"status": "DECLINED", "inviteId": invite_id})

    # Accept: seat recipient and run unified CSPRNG color roll.
    room = ROOM_MANAGER.get_room(room_id)
    if not room or room.status != "LOBBY":
        update_match_invite_status(invite_id, "expired", target_uid=to_uid)
        return jsonify({"error": "ROOM_UNAVAILABLE", "message": "Match room expired."}), 410

    guest_info = get_public_player_summary(caller_uid) or {"name": "Player 2", "elo": 0}
    if not room.join_guest(
        guest_sid=sid,
        guest_name=guest_info["name"],
        guest_uid=caller_uid,
        guest_elo=int(guest_info.get("elo") or 0),
        randomize_colors=True,
    ):
        return jsonify({"error": "JOIN_FAILED", "message": "Could not join match room."}), 409

    fresh_host_sid = PRESENCE.get_sid(from_uid)
    if fresh_host_sid and not room.host_sid:
        room.update_sid_for_seat("host", fresh_host_sid)

    for s in (room.host_sid, room.guest_sid):
        if s:
            try:
                socketio.server.enter_room(s, room.room_id)
            except Exception:
                pass

    update_match_invite_status(invite_id, "accepted", target_uid=to_uid)
    emit_match_bundle(room)

    return jsonify(
        {
            "status": "ACCEPTED",
            "roomId": room.room_id,
            "assignedColor": room.get_color_for_uid(caller_uid),
            "playerToken": room.guest_token,
            "roll": room.roll_payload,
            "room": room.to_dict(),
        }
    )
