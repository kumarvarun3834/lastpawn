"""Firebase Admin SDK integration for Last Pawn backend.

Supports loading credentials securely from environment variables or a local
service-account JSON file outside version control (in priority order):
  1. FIREBASE_SERVICE_ACCOUNT_JSON   (raw JSON string; recommended for cloud hosts)
  2. FIREBASE_SERVICE_ACCOUNT_BASE64 (base64-encoded service-account JSON)
  3. FIREBASE_SERVICE_ACCOUNT_PATH   (path to local JSON file)
  4. GOOGLE_APPLICATION_CREDENTIALS  (standard Google ADC JSON file path)

Never log, expose, or commit credential contents.
"""

import base64
import json
import os
import threading
from functools import wraps
from typing import Any, Callable, Dict, List, Optional, Tuple

from flask import g, jsonify, request

try:
    import firebase_admin
    from firebase_admin import auth as fb_auth
    from firebase_admin import credentials as fb_credentials
    from firebase_admin import firestore as fb_firestore

    _SDK_INSTALLED = True
except ImportError:  # pragma: no cover - defensive fallback when SDK is absent
    firebase_admin = None
    fb_auth = None
    fb_credentials = None
    fb_firestore = None
    _SDK_INSTALLED = False

_init_lock = threading.Lock()
_initialized = False
_init_source: Optional[str] = None
_project_id: Optional[str] = None
_init_error: Optional[str] = None
_db_client = None

DEFAULT_ELO_MIN = 0
DEFAULT_ELO_MAX = 3500
MAX_RECENT_MATCHES = 10


def _normalize_cert_dict(data: Dict[str, Any]) -> Dict[str, Any]:
    """Fixes double-escaped newlines in private_key fields from env var UIs."""
    normalized = dict(data)
    private_key = normalized.get("private_key")
    if isinstance(private_key, str) and "\\n" in private_key:
        normalized["private_key"] = private_key.replace("\\n", "\n")
    return normalized


def _load_credential_from_env() -> Tuple[Optional[Any], Optional[str], Optional[str]]:
    """Returns (credential, project_id, source_label) without logging secrets."""
    raw_json = os.environ.get("FIREBASE_SERVICE_ACCOUNT_JSON", "").strip()
    if raw_json:
        cert_dict = _normalize_cert_dict(json.loads(raw_json))
        return (
            fb_credentials.Certificate(cert_dict),
            cert_dict.get("project_id"),
            "env:FIREBASE_SERVICE_ACCOUNT_JSON",
        )

    b64_json = os.environ.get("FIREBASE_SERVICE_ACCOUNT_BASE64", "").strip()
    if b64_json:
        decoded = base64.b64decode(b64_json).decode("utf-8")
        cert_dict = _normalize_cert_dict(json.loads(decoded))
        return (
            fb_credentials.Certificate(cert_dict),
            cert_dict.get("project_id"),
            "env:FIREBASE_SERVICE_ACCOUNT_BASE64",
        )

    explicit_path = os.environ.get("FIREBASE_SERVICE_ACCOUNT_PATH", "").strip()
    if explicit_path:
        if not os.path.isfile(explicit_path):
            raise FileNotFoundError(
                "FIREBASE_SERVICE_ACCOUNT_PATH does not point to a readable file."
            )
        with open(explicit_path, "r", encoding="utf-8") as fh:
            cert_dict = _normalize_cert_dict(json.load(fh))
        return (
            fb_credentials.Certificate(cert_dict),
            cert_dict.get("project_id"),
            "file:FIREBASE_SERVICE_ACCOUNT_PATH",
        )

    adc_path = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS", "").strip()
    if adc_path:
        if not os.path.isfile(adc_path):
            raise FileNotFoundError(
                "GOOGLE_APPLICATION_CREDENTIALS does not point to a readable file."
            )
        with open(adc_path, "r", encoding="utf-8") as fh:
            cert_dict = _normalize_cert_dict(json.load(fh))
        return (
            fb_credentials.Certificate(cert_dict),
            cert_dict.get("project_id"),
            "file:GOOGLE_APPLICATION_CREDENTIALS",
        )

    return None, None, None


def init_firebase(force: bool = False) -> bool:
    """Idempotently initializes Firebase Admin SDK. Returns True if ready."""
    global _initialized, _init_source, _project_id, _init_error, _db_client

    with _init_lock:
        if _initialized and not force:
            return _db_client is not None

        _initialized = True
        _init_error = None

        if not _SDK_INSTALLED:
            _init_error = "firebase-admin package is not installed"
            print(f"[FirebaseAdmin] {_init_error}; running in offline mode.")
            return False

        # Reuse default app if already initialized (e.g., in tests or hot reload)
        if firebase_admin._apps:
            app = firebase_admin.get_app()
            _project_id = getattr(app, "project_id", None)
            _init_source = _init_source or "existing-app"
            _db_client = fb_firestore.client(app=app)
            return True

        try:
            cred, project_id, source = _load_credential_from_env()
            if cred is None:
                _init_error = "No Firebase service account credentials configured"
                print(
                    "[FirebaseAdmin] Not configured (set FIREBASE_SERVICE_ACCOUNT_JSON, "
                    "FIREBASE_SERVICE_ACCOUNT_BASE64, or FIREBASE_SERVICE_ACCOUNT_PATH). "
                    "Running without Firestore/Auth integration."
                )
                return False

            env_project_id = os.environ.get("FIREBASE_PROJECT_ID", "").strip()
            resolved_project = env_project_id or project_id
            options = {"projectId": resolved_project} if resolved_project else None

            app = firebase_admin.initialize_app(cred, options=options)
            _db_client = fb_firestore.client(app=app)
            _project_id = resolved_project
            _init_source = source
            print(
                f"[FirebaseAdmin] Initialized successfully for project "
                f"'{_project_id or 'unknown'}' via {source}."
            )
            return True
        except Exception as exc:
            # Never log raw env values or key material; only log exception class/message.
            _init_error = f"{type(exc).__name__}"
            _db_client = None
            print(f"[FirebaseAdmin] Initialization failed ({type(exc).__name__}).")
            return False


def is_firebase_enabled() -> bool:
    if not _initialized:
        init_firebase()
    return _db_client is not None


def get_firestore_client():
    if not _initialized:
        init_firebase()
    return _db_client


def get_firebase_status() -> Dict[str, Any]:
    """Non-sensitive status summary safe for /health."""
    enabled = is_firebase_enabled()
    return {
        "enabled": enabled,
        "sdkInstalled": _SDK_INSTALLED,
        "projectId": _project_id if enabled else None,
        "credentialSource": _init_source if enabled else None,
    }


def extract_bearer_token(headers: Any) -> Optional[str]:
    auth_header = headers.get("Authorization", "") if headers else ""
    if not isinstance(auth_header, str):
        return None
    parts = auth_header.strip().split(" ", 1)
    if len(parts) == 2 and parts[0].lower() == "bearer" and parts[1].strip():
        return parts[1].strip()
    return None


def verify_id_token(id_token: Optional[str]) -> Optional[Dict[str, Any]]:
    """Verifies a Firebase Auth ID token. Returns decoded claims or None."""
    if not id_token or not isinstance(id_token, str):
        return None
    if not is_firebase_enabled():
        return None
    try:
        return fb_auth.verify_id_token(id_token.strip())
    except Exception:
        return None


def is_anonymous_claims(claims: Optional[Dict[str, Any]]) -> bool:
    if not claims:
        return True
    firebase_info = claims.get("firebase")
    if isinstance(firebase_info, dict):
        return firebase_info.get("sign_in_provider") == "anonymous"
    return False


def check_admin_permission(uid: str, permission: Optional[str] = None) -> Tuple[bool, str]:
    """Checks `admin/{uid}` for active status and optional permission key."""
    db = get_firestore_client()
    if db is None:
        return False, "FIREBASE_UNAVAILABLE"

    doc = db.collection("admin").document(uid).get()
    if not doc.exists:
        return False, "NOT_ADMIN"

    data = doc.to_dict() or {}
    if data.get("active", True) is not True:
        return False, "ADMIN_DEACTIVATED"

    if permission is not None:
        perms = data.get("permissions", [])
        if not isinstance(perms, list) or ("*" not in perms and permission not in perms):
            return False, "MISSING_PERMISSION"

    return True, "OK"


def require_auth(allow_anonymous: bool = False) -> Callable:
    """Flask decorator verifying Authorization: Bearer <Firebase ID Token>."""

    def decorator(func: Callable) -> Callable:
        @wraps(func)
        def wrapper(*args, **kwargs):
            if not is_firebase_enabled():
                return (
                    jsonify(
                        {
                            "error": "FIREBASE_NOT_CONFIGURED",
                            "message": "Firebase Admin SDK is not configured on this server.",
                        }
                    ),
                    503,
                )

            token = extract_bearer_token(request.headers)
            if not token:
                return (
                    jsonify(
                        {
                            "error": "MISSING_AUTH_TOKEN",
                            "message": "Authorization Bearer token is required.",
                        }
                    ),
                    401,
                )

            claims = verify_id_token(token)
            if not claims or not claims.get("uid"):
                return (
                    jsonify(
                        {
                            "error": "INVALID_AUTH_TOKEN",
                            "message": "Invalid or expired Firebase ID token.",
                        }
                    ),
                    401,
                )

            if not allow_anonymous and is_anonymous_claims(claims):
                return (
                    jsonify(
                        {
                            "error": "ANONYMOUS_NOT_ALLOWED",
                            "message": "Sign in with a non-anonymous account.",
                        }
                    ),
                    403,
                )

            g.firebase_user = claims
            return func(*args, **kwargs)

        return wrapper

    return decorator


def require_admin(permission: Optional[str] = None) -> Callable:
    """Flask decorator requiring an active admin in `admin/{uid}` with optional permission."""

    def decorator(func: Callable) -> Callable:
        @wraps(func)
        @require_auth(allow_anonymous=False)
        def wrapper(*args, **kwargs):
            uid = g.firebase_user["uid"]
            allowed, reason = check_admin_permission(uid, permission=permission)
            if not allowed:
                status_code = 503 if reason == "FIREBASE_UNAVAILABLE" else 403
                return (
                    jsonify(
                        {
                            "error": reason,
                            "message": f"Admin access denied ({reason}).",
                        }
                    ),
                    status_code,
                )
            return func(*args, **kwargs)

        return wrapper

    return decorator


def compute_rank_for_elo(elo: int) -> str:
    """Matches rank tiers defined in Flutter FirebaseHelper."""
    if elo >= 2400:
        return "GRANDMASTER"
    if elo >= 2000:
        return "MASTER"
    if elo >= 1600:
        return "DIAMOND"
    if elo >= 1400:
        return "GOLD II"
    if elo >= 1200:
        return "SILVER I"
    return "UNRANKED"


def _update_user_stats_tx(
    db,
    uid: str,
    is_win: bool,
    is_draw: bool,
    elo_delta: int,
) -> Optional[Dict[str, Any]]:
    stats_ref = db.collection("stats").document(uid)
    transaction = db.transaction()

    @fb_firestore.transactional
    def _apply(tx):
        snapshot = stats_ref.get(transaction=tx)
        data = snapshot.to_dict() if snapshot.exists else {}
        current_elo = int(data.get("elo", 0) or 0)
        current_matches = int(data.get("totalMatches", 0) or 0)
        current_wins = int(data.get("wins", 0) or 0)
        current_losses = int(data.get("losses", 0) or 0)

        new_elo = max(DEFAULT_ELO_MIN, min(DEFAULT_ELO_MAX, current_elo + elo_delta))
        new_matches = current_matches + 1
        new_wins = current_wins + (1 if is_win else 0)
        new_losses = current_losses + (1 if (not is_win and not is_draw) else 0)
        win_rate = f"{(new_wins / new_matches) * 100:.1f}%"
        new_rank = compute_rank_for_elo(new_elo)

        payload = {
            "uid": uid,
            "elo": new_elo,
            "rank": new_rank,
            "totalMatches": new_matches,
            "wins": new_wins,
            "losses": new_losses,
            "winRate": win_rate,
            "updatedAt": fb_firestore.SERVER_TIMESTAMP,
        }
        if snapshot.exists:
            tx.update(stats_ref, payload)
        else:
            tx.set(stats_ref, payload)

        return {
            "uid": uid,
            "elo": new_elo,
            "eloDelta": elo_delta,
            "rank": new_rank,
            "totalMatches": new_matches,
            "wins": new_wins,
            "losses": new_losses,
            "winRate": win_rate,
        }

    return _apply(transaction)


def compute_elo_delta(player_elo: int, opponent_elo: int, score: float, k_factor: int = 32) -> int:
    """Standard Elo update (score: 1.0 win, 0.5 draw, 0.0 loss)."""
    expected = 1.0 / (1.0 + 10.0 ** ((opponent_elo - player_elo) / 400.0))
    return round(k_factor * (score - expected))


def _delete_subcollection_docs(db, col_ref, batch_size: int = 400) -> int:
    """Deletes documents in a subcollection in batches and returns count deleted."""
    deleted = 0
    while True:
        docs = list(col_ref.limit(batch_size).stream())
        if not docs:
            break
        batch = db.batch()
        for doc in docs:
            batch.delete(doc.reference)
        batch.commit()
        deleted += len(docs)
        if len(docs) < batch_size:
            break
    return deleted


def prune_old_user_matches(db, uid: str, keep: int = MAX_RECENT_MATCHES) -> int:
    """Keeps only the newest `keep` match pointers for `uid` and auto-cleans older moves.

    The match summary document under `matches/{matchId}` is always preserved; only
    the user's pointer document under `users/{uid}/matches/{matchId}` and (when no
    other participant still keeps the match in their top `keep`) the heavy
    `matches/{matchId}/moves/*` subcollection documents are removed.
    """
    if not uid:
        return 0

    user_matches_ref = db.collection("users").document(uid).collection("matches")
    query = user_matches_ref.order_by(
        "timestamp", direction=fb_firestore.Query.DESCENDING
    ).offset(max(0, keep))
    older_docs = list(query.stream())

    pruned = 0
    for old_doc in older_docs:
        old_data = old_doc.to_dict() or {}
        old_match_id = str(old_data.get("matchId") or old_doc.id)

        old_doc.reference.delete()
        pruned += 1

        if not old_match_id:
            continue

        match_ref = db.collection("matches").document(old_match_id)
        match_snap = match_ref.get()
        if not match_snap.exists:
            continue

        match_data = match_snap.to_dict() or {}
        other_uids = {
            str(u)
            for u in (match_data.get("whiteUid"), match_data.get("blackUid"))
            if u and str(u) != uid
        }
        still_referenced = any(
            db.collection("users")
            .document(other_uid)
            .collection("matches")
            .document(old_match_id)
            .get()
            .exists
            for other_uid in other_uids
        )
        if not still_referenced:
            _delete_subcollection_docs(db, match_ref.collection("moves"))
            match_ref.update(
                {
                    "movesCleaned": True,
                    "movesCleanedAt": fb_firestore.SERVER_TIMESTAMP,
                }
            )

    return pruned


def record_match_and_update_stats(
    *,
    white_uid: str,
    black_uid: str,
    white_player_name: str,
    black_player_name: str,
    winner: str,  # 'white', 'black', 'draw'
    reason: str,
    time_control: str,
    final_fen: str,
    pgn: str,
    moves: List[Any],
    match_id: Optional[str] = None,
    update_stats: bool = True,
    opponent_elo: Optional[int] = None,
) -> Optional[Dict[str, Any]]:
    """Persists normalized match summary, moves subcollection, user pointers, and stats."""
    db = get_firestore_client()
    if db is None:
        return None

    clean_winner = winner if winner in ("white", "black", "draw") else "draw"
    match_ref = (
        db.collection("matches").document(match_id)
        if match_id
        else db.collection("matches").document()
    )
    resolved_match_id = match_ref.id

    summary = {
        "matchId": resolved_match_id,
        "whiteUid": white_uid,
        "blackUid": black_uid,
        "whitePlayer": white_player_name,
        "blackPlayer": black_player_name,
        "winner": clean_winner,
        "reason": reason,
        "timeControl": time_control,
        "finalFen": final_fen,
        "pgn": pgn,
        "totalMoves": len(moves),
        "movesCleaned": False,
        "timestamp": fb_firestore.SERVER_TIMESTAMP,
    }
    match_ref.set(summary)

    # Write moves subcollection in chunks of up to 400 (Firestore batch limit is 500)
    for start in range(0, len(moves), 400):
        batch = db.batch()
        for idx, mv in enumerate(moves[start : start + 400], start=start + 1):
            move_data = dict(mv) if isinstance(mv, dict) else {"san": str(mv)}
            move_data["moveNumber"] = idx
            move_data["timestamp"] = fb_firestore.SERVER_TIMESTAMP
            batch.set(match_ref.collection("moves").document(str(idx)), move_data)
        batch.commit()

    ref_data = {
        "matchId": resolved_match_id,
        "matchRef": match_ref,
        "timestamp": fb_firestore.SERVER_TIMESTAMP,
    }
    saved_uids = {u for u in (white_uid, black_uid) if u}
    for uid in saved_uids:
        db.collection("users").document(uid).collection("matches").document(
            resolved_match_id
        ).set(ref_data)

    pruned_matches = 0
    for uid in saved_uids:
        try:
            pruned_matches += prune_old_user_matches(db, uid, keep=MAX_RECENT_MATCHES)
        except Exception as exc:
            print(f"[FirebaseAdmin] prune_old_user_matches failed ({type(exc).__name__}).")

    stats_updates: Dict[str, Any] = {}
    if update_stats:
        white_elo = 0
        black_elo = 0
        if white_uid:
            w_doc = db.collection("stats").document(white_uid).get()
            white_elo = int((w_doc.to_dict() or {}).get("elo", 0) or 0) if w_doc.exists else 0
        elif opponent_elo is not None:
            white_elo = int(opponent_elo)

        if black_uid:
            b_doc = db.collection("stats").document(black_uid).get()
            black_elo = int((b_doc.to_dict() or {}).get("elo", 0) or 0) if b_doc.exists else 0
        elif opponent_elo is not None:
            black_elo = int(opponent_elo)

        if white_uid and black_uid and white_uid != black_uid:
            w_score = 1.0 if clean_winner == "white" else (0.5 if clean_winner == "draw" else 0.0)
            b_score = 1.0 - w_score
            w_delta = compute_elo_delta(white_elo, black_elo, w_score)
            b_delta = compute_elo_delta(black_elo, white_elo, b_score)

            stats_updates[white_uid] = _update_user_stats_tx(
                db, white_uid, clean_winner == "white", clean_winner == "draw", w_delta
            )
            stats_updates[black_uid] = _update_user_stats_tx(
                db, black_uid, clean_winner == "black", clean_winner == "draw", b_delta
            )
        elif white_uid:
            w_score = 1.0 if clean_winner == "white" else (0.5 if clean_winner == "draw" else 0.0)
            stats_updates[white_uid] = _update_user_stats_tx(
                db,
                white_uid,
                clean_winner == "white",
                clean_winner == "draw",
                compute_elo_delta(white_elo, black_elo, w_score),
            )
        elif black_uid:
            b_score = 1.0 if clean_winner == "black" else (0.5 if clean_winner == "draw" else 0.0)
            stats_updates[black_uid] = _update_user_stats_tx(
                db,
                black_uid,
                clean_winner == "black",
                clean_winner == "draw",
                compute_elo_delta(black_elo, white_elo, b_score),
            )

    return {
        "matchId": resolved_match_id,
        "statsUpdates": stats_updates,
        "prunedMatches": pruned_matches,
    }


# ---------------------------------------------------------------------------
# Social: Search, Connections (Friends), Requests, Notifications & Invites
# ---------------------------------------------------------------------------

def _pair_request_id(uid_a: str, uid_b: str) -> str:
    first, second = sorted((str(uid_a), str(uid_b)))
    return f"{first}__{second}"


def compute_short_id(uid: str) -> str:
    clean = "".join(ch for ch in str(uid or "") if ch.isalnum()).upper()
    return f"LP-{clean[:8]}" if clean else ""


def build_search_prefixes(name: str = "", username: str = "", uid: str = "") -> List[str]:
    prefixes: List[str] = []
    seen = set()

    def _add(token: str) -> None:
        t = token.strip().lower()
        for i in range(1, min(len(t), 12) + 1):
            p = t[:i]
            if p and p not in seen:
                seen.add(p)
                prefixes.append(p)

    for word in str(name or "").split():
        _add(word)
    _add(username or "")
    short = compute_short_id(uid).lower()
    if short:
        _add(short)
        _add(short.replace("lp-", ""))
    return prefixes[:36]


def create_notification(
    *,
    target_uid: str,
    notif_type: str,
    from_uid: str,
    from_name: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]] = None,
    actionable: bool = False,
    ttl_days: int = 7,
    notif_id: Optional[str] = None,
) -> Optional[Dict[str, Any]]:
    db = get_firestore_client()
    if db is None or not target_uid:
        return None
    from datetime import datetime, timedelta, timezone

    col = db.collection("notifications").document(target_uid).collection("items")
    doc_ref = col.document(notif_id) if notif_id else col.document()
    expire_at = datetime.now(timezone.utc) + timedelta(days=max(1, ttl_days))
    data = {
        "id": doc_ref.id,
        "type": notif_type,
        "fromUid": from_uid,
        "fromName": from_name,
        "title": title,
        "body": body,
        "payload": payload or {},
        "read": False,
        "actionable": bool(actionable),
        "status": "active",
        "createdAt": fb_firestore.SERVER_TIMESTAMP,
        "expireAt": expire_at,
    }
    doc_ref.set(data)
    return {**data, "createdAt": None, "expireAt": expire_at.isoformat()}


def _mark_notification_handled(target_uid: str, notif_id: str, new_status: str) -> None:
    db = get_firestore_client()
    if db is None or not target_uid or not notif_id:
        return
    try:
        db.collection("notifications").document(target_uid).collection("items").document(
            notif_id
        ).set({"status": new_status, "read": True}, merge=True)
    except Exception:
        pass


def get_public_player_summary(uid: str) -> Optional[Dict[str, Any]]:
    """Returns safe public player metadata (never email/PII)."""
    db = get_firestore_client()
    if db is None or not uid:
        return None
    user_snap = db.collection("users").document(uid).get()
    if not user_snap.exists:
        return None
    u = user_snap.to_dict() or {}
    stats_snap = db.collection("stats").document(uid).get()
    s = stats_snap.to_dict() if stats_snap.exists else {}
    return {
        "uid": uid,
        "shortId": u.get("shortId") or compute_short_id(uid),
        "name": u.get("name") or "Player",
        "username": u.get("username") or "",
        "avatarUrl": u.get("avatarUrl") or "",
        "elo": int((s or {}).get("elo", 0) or 0),
        "rank": (s or {}).get("rank") or "UNRANKED",
    }


def get_friend_uids(uid: str) -> List[str]:
    db = get_firestore_client()
    if db is None or not uid:
        return []
    docs = db.collection("connections").document(uid).collection("friends").stream()
    return [d.id for d in docs]


def is_blocked(owner_uid: str, target_uid: str) -> bool:
    db = get_firestore_client()
    if db is None or not owner_uid or not target_uid:
        return False
    return (
        db.collection("connections")
        .document(owner_uid)
        .collection("blocked")
        .document(target_uid)
        .get()
        .exists
    )


def search_players(
    *,
    query_text: str,
    caller_uid: str,
    limit: int = 20,
    presence_getter: Optional[Callable[[List[str]], Dict[str, Dict[str, Any]]]] = None,
) -> List[Dict[str, Any]]:
    """Searches players by exact UUID, shortId, username, or name (no PII)."""
    db = get_firestore_client()
    if db is None:
        return []

    raw = (query_text or "").strip()
    lower = raw.lower()
    upper = raw.upper()
    max_results = max(1, min(int(limit or 20), 40))

    users_col = db.collection("users")
    found: Dict[str, Dict[str, Any]] = {}

    def _collect(doc) -> None:
        if not doc or not doc.exists:
            return
        if doc.id == caller_uid:
            return
        if doc.id not in found:
            found[doc.id] = doc.to_dict() or {"uid": doc.id}

    if not raw:
        # Return a small sample of recently updated players
        for doc in users_col.limit(max_results + 1).stream():
            _collect(doc)
            if len(found) >= max_results:
                break
    else:
        # 1. Exact UID lookup
        if len(raw) >= 12 and " " not in raw:
            _collect(users_col.document(raw).get())

        # 2. Prefix match on indexed searchPrefixes (fast & zero extra service cost)
        prefix_token = lower.replace("lp-", "") if lower.startswith("lp-") else lower
        for token in (lower, prefix_token):
            if len(found) >= max_results:
                break
            if not token:
                continue
            try:
                for doc in (
                    users_col.where("searchPrefixes", "array_contains", token)
                    .limit(max_results)
                    .stream()
                ):
                    _collect(doc)
            except Exception:
                pass

        # 3. Fallback scan for legacy user docs created before searchPrefixes existed
        if len(found) < max_results:
            for doc in users_col.limit(120).stream():
                if doc.id == caller_uid or doc.id in found:
                    continue
                data = doc.to_dict() or {}
                name = str(data.get("name") or "").lower()
                username = str(data.get("username") or "").lower()
                sid = (data.get("shortId") or compute_short_id(doc.id)).upper()
                if (
                    lower in name
                    or lower in username
                    or lower in doc.id.lower()
                    or upper in sid
                    or lower in sid.replace("LP-", "").lower()
                ):
                    found[doc.id] = data
                    if len(found) >= max_results:
                        break

    if not found:
        return []

    # Load caller's current friends & pending requests for status badges
    friend_set = set(get_friend_uids(caller_uid))
    pending_map: Dict[str, str] = {}
    try:
        for req_doc in (
            db.collection("friend_requests")
            .where("fromUid", "==", caller_uid)
            .where("status", "==", "pending")
            .stream()
        ):
            d = req_doc.to_dict() or {}
            pending_map[str(d.get("toUid") or "")] = "outgoing"
        for req_doc in (
            db.collection("friend_requests")
            .where("toUid", "==", caller_uid)
            .where("status", "==", "pending")
            .stream()
        ):
            d = req_doc.to_dict() or {}
            pending_map[str(d.get("fromUid") or "")] = "incoming"
    except Exception:
        pass

    candidate_uids = list(found.keys())[:max_results]
    presence_map = presence_getter(candidate_uids) if presence_getter else {}

    results: List[Dict[str, Any]] = []
    for uid in candidate_uids:
        u = found[uid]
        stats_snap = db.collection("stats").document(uid).get()
        s = stats_snap.to_dict() if stats_snap.exists else {}
        pres = presence_map.get(uid, {})
        results.append(
            {
                "uid": uid,
                "shortId": u.get("shortId") or compute_short_id(uid),
                "name": u.get("name") or "Player",
                "username": u.get("username") or "",
                "avatarUrl": u.get("avatarUrl") or "",
                "elo": int((s or {}).get("elo", 0) or 0),
                "rank": (s or {}).get("rank") or "UNRANKED",
                "isFriend": uid in friend_set,
                "requestStatus": pending_map.get(uid, "none"),
                "presenceStatus": pres.get("status", "offline"),
                "lastSeenMs": pres.get("lastSeenMs"),
            }
        )
    return results


def send_friend_request(
    *,
    from_uid: str,
    to_uid: str,
    source: str = "search",
) -> Dict[str, Any]:
    db = get_firestore_client()
    if db is None:
        return {"error": "FIREBASE_UNAVAILABLE", "message": "Database unavailable."}
    if not to_uid or from_uid == to_uid:
        return {"error": "INVALID_TARGET", "message": "Cannot add yourself as a friend."}
    if is_blocked(to_uid, from_uid) or is_blocked(from_uid, to_uid):
        return {"error": "BLOCKED", "message": "Unable to send friend request."}

    # Check if already friends
    existing_friend = (
        db.collection("connections")
        .document(from_uid)
        .collection("friends")
        .document(to_uid)
        .get()
    )
    if existing_friend.exists:
        return {"error": "ALREADY_FRIENDS", "message": "You are already friends."}

    sender = get_public_player_summary(from_uid)
    recipient = get_public_player_summary(to_uid)
    if not sender:
        sender = {
            "uid": from_uid,
            "name": "Player",
            "username": "",
            "avatarUrl": "",
            "shortId": compute_short_id(from_uid),
        }
    if not recipient:
        return {"error": "PLAYER_NOT_FOUND", "message": "Player not found."}

    req_id = _pair_request_id(from_uid, to_uid)
    req_ref = db.collection("friend_requests").document(req_id)
    req_snap = req_ref.get()
    if req_snap.exists:
        existing = req_snap.to_dict() or {}
        if existing.get("status") == "pending":
            if existing.get("fromUid") == to_uid:
                # Auto-accept mutual request!
                return respond_friend_request(
                    caller_uid=from_uid, request_id=req_id, action="accept"
                )
            return {"error": "ALREADY_REQUESTED", "message": "Friend request already sent."}

    clean_source = source if source in ("search", "match", "qr") else "search"
    req_data = {
        "requestId": req_id,
        "fromUid": from_uid,
        "fromName": sender["name"],
        "fromUsername": sender["username"],
        "fromAvatarUrl": sender["avatarUrl"],
        "fromShortId": sender["shortId"],
        "toUid": to_uid,
        "toName": recipient["name"],
        "toUsername": recipient["username"],
        "toAvatarUrl": recipient["avatarUrl"],
        "toShortId": recipient["shortId"],
        "status": "pending",
        "source": clean_source,
        "createdAt": fb_firestore.SERVER_TIMESTAMP,
        "updatedAt": fb_firestore.SERVER_TIMESTAMP,
    }
    req_ref.set(req_data)

    notif = create_notification(
        target_uid=to_uid,
        notif_type="friend_request",
        from_uid=from_uid,
        from_name=sender["name"],
        title="Friend Request",
        body=f"{sender['name']} sent you a friend request",
        payload={"requestId": req_id, "source": clean_source},
        actionable=True,
        notif_id=f"fr_{req_id}",
    )

    return {
        "status": "PENDING",
        "requestId": req_id,
        "toUid": to_uid,
        "fromUid": from_uid,
        "fromName": sender["name"],
        "notification": notif,
    }


def respond_friend_request(
    *,
    caller_uid: str,
    request_id: str,
    action: str,  # 'accept' | 'reject' | 'cancel'
) -> Dict[str, Any]:
    db = get_firestore_client()
    if db is None:
        return {"error": "FIREBASE_UNAVAILABLE", "message": "Database unavailable."}
    if action not in ("accept", "reject", "cancel"):
        return {"error": "INVALID_ACTION", "message": "action must be accept, reject, or cancel."}

    req_ref = db.collection("friend_requests").document(request_id)
    req_snap = req_ref.get()
    if not req_snap.exists:
        return {"error": "NOT_FOUND", "message": "Friend request not found."}

    data = req_snap.to_dict() or {}
    from_uid = str(data.get("fromUid") or "")
    to_uid = str(data.get("toUid") or "")
    status = str(data.get("status") or "")

    if status != "pending":
        return {"error": "NOT_PENDING", "message": "Friend request is no longer pending."}

    if action == "cancel" and caller_uid != from_uid:
        return {"error": "FORBIDDEN", "message": "Only the sender can cancel this request."}
    if action in ("accept", "reject") and caller_uid != to_uid:
        return {"error": "FORBIDDEN", "message": "Only the recipient can respond to this request."}

    if action == "reject":
        req_ref.update({"status": "rejected", "updatedAt": fb_firestore.SERVER_TIMESTAMP})
        _mark_notification_handled(to_uid, f"fr_{request_id}", "handled")
        return {"status": "REJECTED", "requestId": request_id, "fromUid": from_uid, "toUid": to_uid}

    if action == "cancel":
        req_ref.update({"status": "cancelled", "updatedAt": fb_firestore.SERVER_TIMESTAMP})
        _mark_notification_handled(to_uid, f"fr_{request_id}", "expired")
        return {"status": "CANCELLED", "requestId": request_id, "fromUid": from_uid, "toUid": to_uid}

    # Atomic mutual friendship write under /connections/{uid}/friends/{friendUid}
    from_info = get_public_player_summary(from_uid) or {
        "name": data.get("fromName") or "Player",
        "username": data.get("fromUsername") or "",
        "avatarUrl": data.get("fromAvatarUrl") or "",
        "shortId": data.get("fromShortId") or compute_short_id(from_uid),
    }
    to_info = get_public_player_summary(to_uid) or {
        "name": data.get("toName") or "Player",
        "username": data.get("toUsername") or "",
        "avatarUrl": data.get("toAvatarUrl") or "",
        "shortId": data.get("toShortId") or compute_short_id(to_uid),
    }
    added_via = data.get("source") or "search"

    transaction = db.transaction()

    @fb_firestore.transactional
    def _accept_tx(tx):
        conn_from = db.collection("connections").document(from_uid)
        conn_to = db.collection("connections").document(to_uid)
        snap_from = conn_from.get(transaction=tx)
        snap_to = conn_to.get(transaction=tx)

        count_from = int((snap_from.to_dict() or {}).get("friendCount", 0) or 0) if snap_from.exists else 0
        count_to = int((snap_to.to_dict() or {}).get("friendCount", 0) or 0) if snap_to.exists else 0

        tx.set(
            conn_from.collection("friends").document(to_uid),
            {
                "friendUid": to_uid,
                "friendShortId": to_info["shortId"],
                "friendName": to_info["name"],
                "friendUsername": to_info["username"],
                "friendAvatarUrl": to_info["avatarUrl"],
                "addedAt": fb_firestore.SERVER_TIMESTAMP,
                "addedVia": added_via,
            },
        )
        tx.set(
            conn_to.collection("friends").document(from_uid),
            {
                "friendUid": from_uid,
                "friendShortId": from_info["shortId"],
                "friendName": from_info["name"],
                "friendUsername": from_info["username"],
                "friendAvatarUrl": from_info["avatarUrl"],
                "addedAt": fb_firestore.SERVER_TIMESTAMP,
                "addedVia": added_via,
            },
        )
        tx.set(
            conn_from,
            {"uid": from_uid, "friendCount": count_from + 1, "updatedAt": fb_firestore.SERVER_TIMESTAMP},
            merge=True,
        )
        tx.set(
            conn_to,
            {"uid": to_uid, "friendCount": count_to + 1, "updatedAt": fb_firestore.SERVER_TIMESTAMP},
            merge=True,
        )
        tx.update(req_ref, {"status": "accepted", "updatedAt": fb_firestore.SERVER_TIMESTAMP})

    _accept_tx(transaction)
    _mark_notification_handled(to_uid, f"fr_{request_id}", "handled")

    notif = create_notification(
        target_uid=from_uid,
        notif_type="friend_accepted",
        from_uid=to_uid,
        from_name=to_info["name"],
        title="Friend Request Accepted",
        body=f"{to_info['name']} accepted your friend request",
        payload={"friendUid": to_uid},
        actionable=False,
    )

    return {
        "status": "ACCEPTED",
        "requestId": request_id,
        "fromUid": from_uid,
        "toUid": to_uid,
        "fromName": from_info["name"],
        "toName": to_info["name"],
        "notification": notif,
    }


def remove_mutual_friend(uid_a: str, uid_b: str) -> Dict[str, Any]:
    db = get_firestore_client()
    if db is None:
        return {"error": "FIREBASE_UNAVAILABLE", "message": "Database unavailable."}
    if not uid_a or not uid_b or uid_a == uid_b:
        return {"error": "INVALID_TARGET", "message": "Invalid friend UID."}

    transaction = db.transaction()

    @fb_firestore.transactional
    def _remove_tx(tx):
        conn_a = db.collection("connections").document(uid_a)
        conn_b = db.collection("connections").document(uid_b)
        snap_a = conn_a.get(transaction=tx)
        snap_b = conn_b.get(transaction=tx)
        f_ab = conn_a.collection("friends").document(uid_b)
        f_ba = conn_b.collection("friends").document(uid_a)
        has_ab = f_ab.get(transaction=tx).exists
        has_ba = f_ba.get(transaction=tx).exists

        if has_ab:
            tx.delete(f_ab)
            c_a = max(0, int((snap_a.to_dict() or {}).get("friendCount", 1) or 1) - 1)
            tx.set(conn_a, {"uid": uid_a, "friendCount": c_a, "updatedAt": fb_firestore.SERVER_TIMESTAMP}, merge=True)
        if has_ba:
            tx.delete(f_ba)
            c_b = max(0, int((snap_b.to_dict() or {}).get("friendCount", 1) or 1) - 1)
            tx.set(conn_b, {"uid": uid_b, "friendCount": c_b, "updatedAt": fb_firestore.SERVER_TIMESTAMP}, merge=True)

    _remove_tx(transaction)
    return {"status": "REMOVED", "friendUid": uid_b}


def count_pending_social(uid: str) -> Dict[str, int]:
    db = get_firestore_client()
    if db is None or not uid:
        return {"pendingRequests": 0, "pendingInvites": 0}
    try:
        req_count = len(
            list(
                db.collection("friend_requests")
                .where("toUid", "==", uid)
                .where("status", "==", "pending")
                .limit(50)
                .stream()
            )
        )
    except Exception:
        req_count = 0
    try:
        inv_count = len(
            list(
                db.collection("match_invites")
                .where("toUid", "==", uid)
                .where("status", "==", "pending")
                .limit(20)
                .stream()
            )
        )
    except Exception:
        inv_count = 0
    return {"pendingRequests": req_count, "pendingInvites": inv_count}


def create_match_invite_doc(
    *,
    from_uid: str,
    from_name: str,
    to_uid: str,
    to_name: str,
    time_control: str,
    is_rated: bool,
    room_id: str,
    ttl_seconds: int = 60,
) -> Optional[Dict[str, Any]]:
    db = get_firestore_client()
    if db is None:
        return None
    from datetime import datetime, timedelta, timezone

    now_dt = datetime.now(timezone.utc)
    expires_at = now_dt + timedelta(seconds=ttl_seconds)
    expire_ttl = now_dt + timedelta(days=1)

    doc_ref = db.collection("match_invites").document()
    data = {
        "inviteId": doc_ref.id,
        "fromUid": from_uid,
        "fromName": from_name,
        "toUid": to_uid,
        "toName": to_name,
        "timeControl": time_control,
        "isRated": bool(is_rated),
        "roomId": room_id,
        "status": "pending",
        "createdAt": fb_firestore.SERVER_TIMESTAMP,
        "expiresAtMs": int(expires_at.timestamp() * 1000),
        "expireAt": expire_ttl,
    }
    doc_ref.set(data)

    notif = create_notification(
        target_uid=to_uid,
        notif_type="match_invite",
        from_uid=from_uid,
        from_name=from_name,
        title="Match Challenge",
        body=f"{from_name} challenged you ({time_control})",
        payload={
            "inviteId": doc_ref.id,
            "roomId": room_id,
            "timeControl": time_control,
            "isRated": bool(is_rated),
            "expiresAtMs": int(expires_at.timestamp() * 1000),
        },
        actionable=True,
        ttl_days=1,
        notif_id=f"inv_{doc_ref.id}",
    )

    return {
        "inviteId": doc_ref.id,
        "fromUid": from_uid,
        "fromName": from_name,
        "toUid": to_uid,
        "toName": to_name,
        "timeControl": time_control,
        "isRated": bool(is_rated),
        "roomId": room_id,
        "status": "pending",
        "expiresAtMs": int(expires_at.timestamp() * 1000),
        "notification": notif,
    }


def update_match_invite_status(invite_id: str, new_status: str, target_uid: str = "") -> Optional[Dict[str, Any]]:
    db = get_firestore_client()
    if db is None or not invite_id:
        return None
    ref = db.collection("match_invites").document(invite_id)
    snap = ref.get()
    if not snap.exists:
        return None
    data = snap.to_dict() or {}
    ref.update({"status": new_status, "updatedAt": fb_firestore.SERVER_TIMESTAMP})
    resolved_target = target_uid or str(data.get("toUid") or "")
    if resolved_target:
        _mark_notification_handled(resolved_target, f"inv_{invite_id}", "handled")
    return {**data, "status": new_status}


def get_match_invite_doc(invite_id: str) -> Optional[Dict[str, Any]]:
    db = get_firestore_client()
    if db is None or not invite_id:
        return None
    snap = db.collection("match_invites").document(invite_id).get()
    return snap.to_dict() if snap.exists else None

