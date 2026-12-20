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
