"""In-memory Presence Registry, Matchmaking Queue, and Rate Limiting for Last Pawn.

Designed for a single Gunicorn gthread worker (`-w 1 --threads 100`) on Render so
all HTTP ping webhooks and Socket.IO connections share one consistent state.
"""

import threading
import time
from collections import defaultdict, deque
from typing import Any, Callable, Deque, Dict, List, Optional, Tuple

ONLINE_WINDOW_SECONDS = 45
AWAY_WINDOW_SECONDS = 180
QUEUE_STALE_SECONDS = 25


def compute_short_id(uid: str) -> str:
    """Human-friendly deterministic short ID derived from Firebase UID."""
    if not uid:
        return ""
    clean = "".join(ch for ch in str(uid) if ch.isalnum()).upper()
    return f"LP-{clean[:8]}" if clean else ""


class PresenceRegistry:
    def __init__(self):
        self._lock = threading.RLock()
        self._entries: Dict[str, Dict[str, Any]] = {}
        self._sid_to_uid: Dict[str, str] = {}

    def _compute_effective_status(self, entry: Dict[str, Any], now: float) -> str:
        raw_status = str(entry.get("status") or "online")
        if raw_status == "offline":
            return "offline"
        age = now - float(entry.get("lastPingAt") or 0)
        if age <= ONLINE_WINDOW_SECONDS:
            return raw_status if raw_status in ("online", "searching", "in_game") else "online"
        if age <= AWAY_WINDOW_SECONDS:
            return "in_game" if raw_status == "in_game" else "away"
        return "offline"

    def ping(
        self,
        *,
        uid: str,
        name: str = "",
        username: str = "",
        avatar_url: str = "",
        elo: Optional[int] = None,
        rank: str = "",
        status: str = "online",
        room_id: Optional[str] = None,
        sid: Optional[str] = None,
    ) -> Dict[str, Any]:
        if not uid:
            return {}
        now = time.time()
        clean_status = status if status in ("online", "searching", "in_game", "away", "offline") else "online"

        with self._lock:
            existing = self._entries.get(uid, {})
            entry = {
                "uid": uid,
                "name": name or existing.get("name") or "Player",
                "username": username or existing.get("username") or "",
                "shortId": compute_short_id(uid),
                "avatarUrl": avatar_url if avatar_url else existing.get("avatarUrl", ""),
                "elo": int(elo) if elo is not None else int(existing.get("elo") or 0),
                "rank": rank or existing.get("rank") or "UNRANKED",
                "status": clean_status,
                "roomId": room_id if room_id is not None else existing.get("roomId"),
                "sid": sid if sid is not None else existing.get("sid"),
                "lastPingAt": now,
            }
            if sid:
                prev_uid = self._sid_to_uid.get(sid)
                if prev_uid and prev_uid != uid:
                    prev_entry = self._entries.get(prev_uid)
                    if prev_entry and prev_entry.get("sid") == sid:
                        prev_entry["sid"] = None
                self._sid_to_uid[sid] = uid

            self._entries[uid] = entry
            return self._public_view(entry, now)

    def bind_socket(self, uid: str, sid: str, name: str = "", elo: Optional[int] = None) -> Dict[str, Any]:
        return self.ping(uid=uid, sid=sid, name=name, elo=elo, status="online")

    def unbind_socket(self, sid: str) -> Optional[str]:
        with self._lock:
            uid = self._sid_to_uid.pop(sid, None)
            if uid and uid in self._entries and self._entries[uid].get("sid") == sid:
                self._entries[uid]["sid"] = None
            return uid

    def mark_offline(self, uid: str) -> Optional[Dict[str, Any]]:
        now = time.time()
        with self._lock:
            entry = self._entries.get(uid)
            if not entry:
                return None
            sid = entry.get("sid")
            if sid and self._sid_to_uid.get(sid) == uid:
                self._sid_to_uid.pop(sid, None)
            entry["sid"] = None
            entry["status"] = "offline"
            entry["roomId"] = None
            entry["lastPingAt"] = now
            return self._public_view(entry, now)

    def get_sid(self, uid: str) -> Optional[str]:
        with self._lock:
            entry = self._entries.get(uid)
            return entry.get("sid") if entry else None

    def get_uid_for_sid(self, sid: str) -> Optional[str]:
        with self._lock:
            return self._sid_to_uid.get(sid)

    def get_entry(self, uid: str) -> Optional[Dict[str, Any]]:
        now = time.time()
        with self._lock:
            entry = self._entries.get(uid)
            if not entry:
                return None
            return self._public_view(entry, now)

    def get_statuses(self, uids: List[str]) -> Dict[str, Dict[str, Any]]:
        now = time.time()
        out: Dict[str, Dict[str, Any]] = {}
        with self._lock:
            for uid in uids:
                entry = self._entries.get(uid)
                if entry:
                    out[uid] = self._public_view(entry, now)
                else:
                    out[uid] = {
                        "uid": uid,
                        "status": "offline",
                        "lastSeenMs": None,
                        "roomId": None,
                    }
        return out

    def stats(self) -> Dict[str, int]:
        now = time.time()
        online = 0
        searching = 0
        in_game = 0
        with self._lock:
            for entry in self._entries.values():
                eff = self._compute_effective_status(entry, now)
                if eff == "online":
                    online += 1
                elif eff == "searching":
                    online += 1
                    searching += 1
                elif eff == "in_game":
                    online += 1
                    in_game += 1
        return {
            "onlineUsers": online,
            "searchingUsers": searching,
            "inGameUsers": in_game,
        }

    def prune_stale(self, max_age_seconds: int = 3600) -> int:
        now = time.time()
        removed = 0
        with self._lock:
            for uid, entry in list(self._entries.items()):
                if (now - float(entry.get("lastPingAt") or 0)) >= max_age_seconds:
                    sid = entry.get("sid")
                    if sid and self._sid_to_uid.get(sid) == uid:
                        self._sid_to_uid.pop(sid, None)
                    self._entries.pop(uid, None)
                    removed += 1
        return removed

    def _public_view(self, entry: Dict[str, Any], now: float) -> Dict[str, Any]:
        eff = self._compute_effective_status(entry, now)
        return {
            "uid": entry["uid"],
            "name": entry.get("name", "Player"),
            "username": entry.get("username", ""),
            "shortId": entry.get("shortId", compute_short_id(entry["uid"])),
            "avatarUrl": entry.get("avatarUrl", ""),
            "elo": int(entry.get("elo") or 0),
            "rank": entry.get("rank", "UNRANKED"),
            "status": eff,
            "roomId": entry.get("roomId") if eff == "in_game" else None,
            "lastSeenMs": int(float(entry.get("lastPingAt") or now) * 1000),
        }


class MatchmakingQueue:
    """Thread-safe queue with expanding Elo window and heartbeat expiry."""

    def __init__(self):
        self._lock = threading.RLock()
        self._entries: Dict[str, Dict[str, Any]] = {}
        self._pending_matches: Dict[str, Tuple[str, float]] = {}  # uid -> (room_id, ts)

    def _elo_window(self, wait_seconds: float) -> Optional[int]:
        if wait_seconds < 10:
            return 150
        if wait_seconds < 25:
            return 400
        return None  # match any

    def _cleanup_locked(self, now: float) -> None:
        for uid, entry in list(self._entries.items()):
            if (now - float(entry.get("lastPingAt") or 0)) > QUEUE_STALE_SECONDS:
                self._entries.pop(uid, None)
        for uid, (_, ts) in list(self._pending_matches.items()):
            if (now - ts) > 120:
                self._pending_matches.pop(uid, None)

    def enqueue_and_try_match(
        self,
        *,
        uid: str,
        sid: Optional[str],
        name: str,
        elo: int,
        time_control: str,
        is_rated: bool = True,
    ) -> Tuple[str, Optional[Tuple[Dict[str, Any], Dict[str, Any]]], Optional[str]]:
        """Returns (status, matched_pair, existing_room_id).

        status in ('MATCHED', 'ALREADY_MATCHED', 'SEARCHING').
        """
        now = time.time()
        tc = (time_control or "10+0").strip()
        with self._lock:
            self._cleanup_locked(now)

            if uid in self._pending_matches:
                return "ALREADY_MATCHED", None, self._pending_matches[uid][0]

            existing = self._entries.get(uid)
            joined_at = float(existing["joinedAt"]) if existing else now
            me = {
                "uid": uid,
                "sid": sid or (existing.get("sid") if existing else None),
                "name": name or (existing.get("name") if existing else "Player"),
                "elo": int(elo or 0),
                "timeControl": tc,
                "isRated": bool(is_rated),
                "joinedAt": joined_at,
                "lastPingAt": now,
            }
            self._entries[uid] = me

            my_wait = now - joined_at
            my_window = self._elo_window(my_wait)

            best_uid = None
            best_diff = None

            for other_uid, other in self._entries.items():
                if other_uid == uid:
                    continue
                if other["timeControl"] != tc:
                    continue
                if bool(other["isRated"]) != bool(is_rated):
                    continue

                diff = abs(me["elo"] - other["elo"])
                other_window = self._elo_window(now - float(other["joinedAt"]))
                allowed = (
                    my_window is None
                    or other_window is None
                    or diff <= max(my_window, other_window)
                )
                if not allowed:
                    continue
                if best_diff is None or diff < best_diff:
                    best_diff = diff
                    best_uid = other_uid

            if best_uid is not None:
                opponent = self._entries.pop(best_uid)
                self._entries.pop(uid, None)
                return "MATCHED", (me, opponent), None

            return "SEARCHING", None, None

    def record_match(self, uid_a: str, uid_b: str, room_id: str) -> None:
        now = time.time()
        with self._lock:
            if uid_a:
                self._pending_matches[uid_a] = (room_id, now)
            if uid_b:
                self._pending_matches[uid_b] = (room_id, now)

    def pop_pending_match(self, uid: str) -> Optional[str]:
        with self._lock:
            info = self._pending_matches.pop(uid, None)
            return info[0] if info else None

    def peek_pending_match(self, uid: str) -> Optional[str]:
        now = time.time()
        with self._lock:
            self._cleanup_locked(now)
            info = self._pending_matches.get(uid)
            return info[0] if info else None

    def cancel(self, uid: str) -> bool:
        with self._lock:
            removed = self._entries.pop(uid, None)
            self._pending_matches.pop(uid, None)
            return removed is not None

    def size(self) -> int:
        now = time.time()
        with self._lock:
            self._cleanup_locked(now)
            return len(self._entries)

    def prune(self) -> None:
        with self._lock:
            self._cleanup_locked(time.time())


class SlidingWindowRateLimiter:
    def __init__(self):
        self._lock = threading.Lock()
        self._buckets: Dict[str, Deque[float]] = defaultdict(deque)

    def allow(self, key: str, max_requests: int, window_seconds: int) -> bool:
        now = time.time()
        cutoff = now - window_seconds
        with self._lock:
            dq = self._buckets[key]
            while dq and dq[0] < cutoff:
                dq.popleft()
            if len(dq) >= max_requests:
                return False
            dq.append(now)
            return True


def _safe_call(fn: Callable, *args, **kwargs) -> None:
    try:
        fn(*args, **kwargs)
    except Exception as exc:
        print(f"[RealtimeHub] Background callback failed ({type(exc).__name__}).")


PRESENCE = PresenceRegistry()
MATCHMAKING = MatchmakingQueue()
RATE_LIMITER = SlidingWindowRateLimiter()
