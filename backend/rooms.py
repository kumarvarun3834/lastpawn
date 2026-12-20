import random
import secrets
import string
import threading
import time
from typing import Any, Dict, List, Optional, Tuple

import chess


def parse_time_control(time_control: str) -> Tuple[int, int]:
    """Parses strings like '10+0', '3+2', or 'Untimed' into (base_ms, increment_ms)."""
    if not isinstance(time_control, str):
        return 600_000, 0
    raw = time_control.strip().lower()
    if not raw or raw in ("untimed", "no limit", "none", "0", "0+0"):
        return 0, 0
    if "+" in raw:
        parts = raw.split("+", 1)
        try:
            mins = max(0, float(parts[0].strip()))
            inc = max(0, float(parts[1].strip()))
            return int(mins * 60_000), int(inc * 1_000)
        except ValueError:
            return 600_000, 0
    if "|" in raw:
        parts = raw.split("|", 1)
        try:
            mins = max(0, float(parts[0].strip()))
            inc = max(0, float(parts[1].strip()))
            return int(mins * 60_000), int(inc * 1_000)
        except ValueError:
            return 600_000, 0
    try:
        mins = max(0, float(raw))
        return int(mins * 60_000), 0
    except ValueError:
        return 600_000, 0


def _now_ms() -> int:
    return int(time.time() * 1000)


class GameRoom:
    def __init__(
        self,
        room_id: str,
        host_sid: str,
        host_name: str = "Player 1",
        time_control: str = "10+0",
        host_uid: Optional[str] = None,
        host_elo: int = 0,
        is_rated: bool = True,
        mode: str = "room",  # "room", "qr", "random", "invite"
        qr_ttl_seconds: Optional[int] = None,
    ):
        self.lock = threading.RLock()
        self.room_id = room_id
        self.mode = mode
        self.is_rated = bool(is_rated)

        self.host_sid = host_sid
        self.host_name = host_name or "Player 1"
        self.host_uid: Optional[str] = host_uid
        self.host_elo: int = int(host_elo or 0)
        self.host_token: str = secrets.token_urlsafe(16)

        self.guest_sid: Optional[str] = None
        self.guest_name: Optional[str] = None
        self.guest_uid: Optional[str] = None
        self.guest_elo: int = 0
        self.guest_token: Optional[str] = None

        self.time_control = time_control or "10+0"
        base_ms, inc_ms = parse_time_control(self.time_control)
        self.initial_time_ms = base_ms
        self.increment_ms = inc_ms
        self.is_untimed = base_ms <= 0
        self.white_time_ms = base_ms
        self.black_time_ms = base_ms
        self.last_turn_ts_ms: Optional[int] = None

        self.status = "LOBBY"  # LOBBY, ACTIVE, COMPLETED
        self.board = chess.Board()

        # Color seats (explicitly decoupled from host/guest!)
        self.white_sid: Optional[str] = host_sid
        self.white_uid: Optional[str] = host_uid
        self.white_name: str = self.host_name
        self.white_elo: int = self.host_elo

        self.black_sid: Optional[str] = None
        self.black_uid: Optional[str] = None
        self.black_name: str = "Waiting..."
        self.black_elo: int = 0

        self.roll_payload: Optional[Dict[str, Any]] = None
        self.draw_offered_by: Optional[str] = None  # "W" or "B"
        self.rematch_offered_by: Optional[str] = None  # "W" or "B"
        self.winner: Optional[str] = None
        self.end_reason: Optional[str] = None

        now = time.time()
        self.created_at = now
        self.last_activity = now
        self.moves_history: List[str] = []
        self.persisted = False

        self.qr_join_token: Optional[str] = (
            secrets.token_urlsafe(12) if qr_ttl_seconds else None
        )
        self.qr_expires_at: Optional[float] = (
            (now + qr_ttl_seconds) if qr_ttl_seconds else None
        )

        # Disconnect grace tracking
        self.disconnected_sids: Dict[str, float] = {}  # role ("host"/"guest") -> ts
        self.disconnect_timers: Dict[str, threading.Timer] = {}

    def is_qr_expired(self) -> bool:
        return (
            self.qr_expires_at is not None
            and self.status == "LOBBY"
            and time.time() >= self.qr_expires_at
        )

    def join_guest(
        self,
        guest_sid: str,
        guest_name: str = "Player 2",
        guest_uid: Optional[str] = None,
        guest_elo: int = 0,
        randomize_colors: bool = False,
        roll_delay_ms: int = 2500,
        start_grace_ms: int = 800,
    ) -> bool:
        with self.lock:
            if self.status != "LOBBY" or self.guest_sid is not None:
                return False
            if self.is_qr_expired():
                return False
            if self.host_uid and guest_uid and self.host_uid == guest_uid:
                return False

            self.guest_sid = guest_sid
            self.guest_name = guest_name or "Player 2"
            self.guest_uid = guest_uid
            self.guest_elo = int(guest_elo or 0)
            self.guest_token = secrets.token_urlsafe(16)

            if randomize_colors:
                self._assign_colors_locked(
                    host_is_white=secrets.choice([True, False]),
                    roll_delay_ms=roll_delay_ms,
                    start_grace_ms=start_grace_ms,
                )
            else:
                self._assign_colors_locked(
                    host_is_white=True,
                    roll_delay_ms=0,
                    start_grace_ms=0,
                )

            self.status = "ACTIVE"
            self.last_activity = time.time()
            self.last_turn_ts_ms = None
            return True

    def _assign_colors_locked(
        self,
        host_is_white: bool,
        roll_delay_ms: int = 2500,
        start_grace_ms: int = 800,
    ) -> Dict[str, Any]:
        if host_is_white:
            self.white_sid = self.host_sid
            self.white_uid = self.host_uid
            self.white_name = self.host_name
            self.white_elo = self.host_elo

            self.black_sid = self.guest_sid
            self.black_uid = self.guest_uid
            self.black_name = self.guest_name or "Player 2"
            self.black_elo = self.guest_elo
        else:
            self.white_sid = self.guest_sid
            self.white_uid = self.guest_uid
            self.white_name = self.guest_name or "Player 2"
            self.white_elo = self.guest_elo

            self.black_sid = self.host_sid
            self.black_uid = self.host_uid
            self.black_name = self.host_name
            self.black_elo = self.host_elo

        now_ms = _now_ms()
        self.roll_payload = {
            "roomId": self.room_id,
            "rollId": secrets.token_hex(6),
            "rollSeed": secrets.randbelow(1_000_000),
            "flipsCount": 6 + secrets.randbelow(2),
            "whiteUid": self.white_uid or "",
            "whiteName": self.white_name,
            "whiteElo": self.white_elo,
            "blackUid": self.black_uid or "",
            "blackName": self.black_name,
            "blackElo": self.black_elo,
            "serverTimeMs": now_ms,
            "revealAtServerMs": now_ms + max(0, roll_delay_ms),
            "matchStartsAtServerMs": now_ms + max(0, roll_delay_ms + start_grace_ms),
        }
        return self.roll_payload

    def get_color_for_sid(self, sid: str) -> Optional[str]:
        if sid and sid == self.white_sid:
            return "W"
        if sid and sid == self.black_sid:
            return "B"
        return None

    def get_color_for_uid(self, uid: str) -> Optional[str]:
        if uid and uid == self.white_uid:
            return "W"
        if uid and uid == self.black_uid:
            return "B"
        return None

    def get_sid_for_color(self, color: str) -> Optional[str]:
        return self.white_sid if color == "W" else (self.black_sid if color == "B" else None)

    def get_token_for_sid(self, sid: str) -> Optional[str]:
        if sid and sid == self.host_sid:
            return self.host_token
        if sid and sid == self.guest_sid:
            return self.guest_token
        return None

    def update_sid_for_seat(self, role: str, new_sid: str) -> None:
        if role == "host":
            old_sid = self.host_sid
            self.host_sid = new_sid
            if self.white_sid == old_sid or (self.host_uid and self.white_uid == self.host_uid):
                self.white_sid = new_sid
            if self.black_sid == old_sid or (self.host_uid and self.black_uid == self.host_uid):
                self.black_sid = new_sid
        elif role == "guest":
            old_sid = self.guest_sid
            self.guest_sid = new_sid
            if self.white_sid == old_sid or (self.guest_uid and self.white_uid == self.guest_uid):
                self.white_sid = new_sid
            if self.black_sid == old_sid or (self.guest_uid and self.black_uid == self.guest_uid):
                self.black_sid = new_sid

    def reconnect_player(self, player_token: str, new_sid: str) -> Optional[Dict[str, Any]]:
        with self.lock:
            role = None
            if player_token and player_token == self.host_token:
                role = "host"
            elif player_token and player_token == self.guest_token:
                role = "guest"
            if not role:
                return None

            timer = self.disconnect_timers.pop(role, None)
            if timer:
                timer.cancel()
            self.disconnected_sids.pop(role, None)

            self.update_sid_for_seat(role, new_sid)
            self.last_activity = time.time()
            return {
                "roomId": self.room_id,
                "assignedColor": self.get_color_for_sid(new_sid),
                "state": self.to_dict(),
            }

    def mark_seat_disconnected(self, sid: str) -> Optional[str]:
        with self.lock:
            role = None
            if sid and sid == self.host_sid:
                role = "host"
                self.host_sid = ""
                if self.white_sid == sid:
                    self.white_sid = None
                if self.black_sid == sid:
                    self.black_sid = None
            elif sid and sid == self.guest_sid:
                role = "guest"
                self.guest_sid = None
                if self.white_sid == sid:
                    self.white_sid = None
                if self.black_sid == sid:
                    self.black_sid = None
            if role:
                self.disconnected_sids[role] = time.time()
                self.last_activity = time.time()
            return role

    def cancel_disconnect_timers(self) -> None:
        with self.lock:
            for timer in self.disconnect_timers.values():
                timer.cancel()
            self.disconnect_timers.clear()

    def forfeit_disconnected_role(self, role: str) -> Optional[Dict[str, Any]]:
        with self.lock:
            self.disconnect_timers.pop(role, None)
            if self.status != "ACTIVE":
                return None
            if role not in self.disconnected_sids:
                return None

            if role == "host":
                disconnected_is_white = (
                    (self.host_uid is not None and self.white_uid == self.host_uid)
                    or self.white_sid is None
                )
            else:
                disconnected_is_white = (
                    (self.guest_uid is not None and self.white_uid == self.guest_uid)
                    or self.white_sid is None
                )

            # Determine strictly by seat identity when available
            if role == "host":
                if self.white_uid and self.host_uid:
                    winner = "B" if self.white_uid == self.host_uid else "W"
                elif self.white_sid is None and self.black_sid is not None:
                    winner = "B"
                elif self.black_sid is None and self.white_sid is not None:
                    winner = "W"
                else:
                    winner = "B" if disconnected_is_white else "W"
            else:
                if self.white_uid and self.guest_uid:
                    winner = "B" if self.white_uid == self.guest_uid else "W"
                elif self.white_sid is None and self.black_sid is not None:
                    winner = "B"
                elif self.black_sid is None and self.white_sid is not None:
                    winner = "W"
                else:
                    winner = "W" if disconnected_is_white else "B"

            self.status = "COMPLETED"
            self.winner = winner
            self.end_reason = "abandonment"
            self.last_activity = time.time()
            return {
                "status": "SUCCESS",
                "roomId": self.room_id,
                "winner": winner,
                "reason": "abandonment",
                "finalFen": self.board.fen(),
            }

    def to_pgn(self) -> str:
        parts: List[str] = []
        for idx, san in enumerate(self.moves_history):
            if idx % 2 == 0:
                parts.append(f"{(idx // 2) + 1}. {san}")
            else:
                parts.append(san)
        return " ".join(parts)

    def _compute_live_clocks_locked(self, now_ms: Optional[int] = None) -> Tuple[int, int]:
        if self.is_untimed or self.status != "ACTIVE" or self.last_turn_ts_ms is None:
            return self.white_time_ms, self.black_time_ms
        cur_ms = now_ms if now_ms is not None else _now_ms()
        elapsed = max(0, cur_ms - self.last_turn_ts_ms)
        if self.board.turn == chess.WHITE:
            return max(0, self.white_time_ms - elapsed), self.black_time_ms
        return self.white_time_ms, max(0, self.black_time_ms - elapsed)

    def check_timeout(self) -> Optional[Dict[str, Any]]:
        with self.lock:
            if self.status != "ACTIVE" or self.is_untimed or self.last_turn_ts_ms is None:
                return None
            w_ms, b_ms = self._compute_live_clocks_locked()
            if w_ms <= 0:
                self.white_time_ms = 0
                self.status = "COMPLETED"
                self.winner = "B"
                self.end_reason = "timeout"
                return {
                    "status": "SUCCESS",
                    "roomId": self.room_id,
                    "winner": "B",
                    "reason": "timeout",
                    "finalFen": self.board.fen(),
                    "whiteTimeMs": 0,
                    "blackTimeMs": b_ms,
                }
            if b_ms <= 0:
                self.black_time_ms = 0
                self.status = "COMPLETED"
                self.winner = "W"
                self.end_reason = "timeout"
                return {
                    "status": "SUCCESS",
                    "roomId": self.room_id,
                    "winner": "W",
                    "reason": "timeout",
                    "finalFen": self.board.fen(),
                    "whiteTimeMs": w_ms,
                    "blackTimeMs": 0,
                }
            return None

    def make_move(
        self,
        sender_sid: str,
        san_or_uci: str,
        is_premove: bool = False,
    ) -> Dict[str, Any]:
        """Validates move, updates authoritative clocks, executes move, returns payload."""
        with self.lock:
            if self.status != "ACTIVE":
                return {"error": "GAME_NOT_ACTIVE", "message": "Match is not active."}

            timeout_res = self.check_timeout()
            if timeout_res:
                return {
                    "error": "TIME_EXPIRED",
                    "message": "Time expired.",
                    "timeoutResult": timeout_res,
                }

            if not isinstance(san_or_uci, str) or not san_or_uci.strip():
                return {
                    "error": "INVALID_MOVE_FORMAT",
                    "message": "Move string is required.",
                }

            move_str = san_or_uci.strip()
            is_white_turn = self.board.turn == chess.WHITE
            expected_sid = self.white_sid if is_white_turn else self.black_sid

            if sender_sid != expected_sid:
                return {"error": "OUT_OF_TURN", "message": "It is not your turn."}

            try:
                move = self.board.parse_san(move_str)
            except ValueError:
                try:
                    move = chess.Move.from_uci(move_str)
                except ValueError:
                    return {
                        "error": "INVALID_MOVE_FORMAT",
                        "message": f"Cannot parse move '{move_str}'.",
                    }

            if move not in self.board.legal_moves:
                return {
                    "error": "ILLEGAL_MOVE",
                    "message": "Move is illegal in current position.",
                }

            now_ms = _now_ms()
            if not self.is_untimed:
                # Start ticking after the very first move so players never lose time to roll animation
                if self.last_turn_ts_ms is not None:
                    elapsed = max(0, now_ms - self.last_turn_ts_ms)
                    # Honor instant premoves with 0ms deducted (capped to tight RTT window).
                    if is_premove and elapsed <= 1500:
                        elapsed = 0
                    if is_white_turn:
                        self.white_time_ms = max(0, self.white_time_ms - elapsed) + self.increment_ms
                    else:
                        self.black_time_ms = max(0, self.black_time_ms - elapsed) + self.increment_ms
                else:
                    # Opening move completed: start opponent's clock now
                    if is_white_turn:
                        self.white_time_ms += self.increment_ms
                self.last_turn_ts_ms = now_ms

            san_str = self.board.san(move)
            self.board.push(move)
            self.moves_history.append(san_str)
            self.draw_offered_by = None
            self.last_activity = time.time()

            is_checkmate = self.board.is_checkmate()
            is_draw = self.board.is_game_over() and not is_checkmate
            winner = None
            reason = None

            if is_checkmate or is_draw:
                self.status = "COMPLETED"
                self.last_turn_ts_ms = None
                winner = "W" if (is_checkmate and is_white_turn) else ("B" if is_checkmate else None)
                reason = "checkmate" if is_checkmate else "draw"
                self.winner = winner
                self.end_reason = reason

            return {
                "status": "SUCCESS",
                "san": san_str,
                "uci": move.uci(),
                "fen": self.board.fen(),
                "nextTurn": "W" if self.board.turn == chess.WHITE else "B",
                "isCheckmate": is_checkmate,
                "isDraw": is_draw,
                "winner": winner,
                "reason": reason,
                "whiteTimeMs": self.white_time_ms,
                "blackTimeMs": self.black_time_ms,
                "serverTimeMs": now_ms,
            }

    def resign(self, sender_sid: str) -> Dict[str, Any]:
        """Ends an active match via resignation by one of the seated players."""
        with self.lock:
            if self.status != "ACTIVE":
                return {"error": "GAME_NOT_ACTIVE", "message": "Match is not active."}

            if sender_sid == self.white_sid:
                winner = "B"
            elif sender_sid == self.black_sid:
                winner = "W"
            else:
                return {"error": "NOT_A_PLAYER", "message": "Only seated players can resign."}

            self.status = "COMPLETED"
            self.winner = winner
            self.end_reason = "resignation"
            self.last_turn_ts_ms = None
            self.last_activity = time.time()
            return {
                "status": "SUCCESS",
                "roomId": self.room_id,
                "winner": winner,
                "reason": "resignation",
                "finalFen": self.board.fen(),
            }

    def offer_draw(self, sender_sid: str) -> Dict[str, Any]:
        with self.lock:
            if self.status != "ACTIVE":
                return {"error": "GAME_NOT_ACTIVE", "message": "Match is not active."}
            color = self.get_color_for_sid(sender_sid)
            if not color:
                return {"error": "NOT_A_PLAYER", "message": "Only seated players can offer a draw."}
            self.draw_offered_by = color
            self.last_activity = time.time()
            return {"status": "SUCCESS", "offeredBy": color}

    def respond_draw(self, sender_sid: str, accepted: bool) -> Dict[str, Any]:
        with self.lock:
            if self.status != "ACTIVE":
                return {"error": "GAME_NOT_ACTIVE", "message": "Match is not active."}
            color = self.get_color_for_sid(sender_sid)
            if not color:
                return {"error": "NOT_A_PLAYER", "message": "Only seated players can respond to a draw."}
            if not self.draw_offered_by or self.draw_offered_by == color:
                return {"error": "NO_DRAW_OFFER", "message": "No incoming draw offer."}
            self.draw_offered_by = None
            if not accepted:
                return {"status": "DECLINED", "declinedBy": color}
            self.status = "COMPLETED"
            self.winner = None
            self.end_reason = "draw_agreement"
            self.last_turn_ts_ms = None
            self.last_activity = time.time()
            return {
                "status": "ACCEPTED",
                "roomId": self.room_id,
                "winner": None,
                "reason": "draw_agreement",
                "finalFen": self.board.fen(),
            }

    def offer_rematch(self, sender_sid: str) -> Dict[str, Any]:
        with self.lock:
            if self.status != "COMPLETED":
                return {"error": "GAME_NOT_COMPLETED", "message": "Match is still active."}
            color = self.get_color_for_sid(sender_sid)
            if not color:
                return {"error": "NOT_A_PLAYER", "message": "Only seated players can offer a rematch."}
            self.rematch_offered_by = color
            self.last_activity = time.time()
            return {"status": "SUCCESS", "offeredBy": color}

    def accept_rematch(self, sender_sid: str, roll_delay_ms: int = 2200) -> Dict[str, Any]:
        with self.lock:
            if self.status != "COMPLETED":
                return {"error": "GAME_NOT_COMPLETED", "message": "Match is still active."}
            color = self.get_color_for_sid(sender_sid)
            if not color:
                return {"error": "NOT_A_PLAYER", "message": "Only seated players can accept a rematch."}
            if not self.rematch_offered_by or self.rematch_offered_by == color:
                return {"error": "NO_REMATCH_OFFER", "message": "No incoming rematch offer."}

            # Swap colors cleanly for fairness
            prev_white_is_host = (
                self.white_uid == self.host_uid
                if (self.white_uid and self.host_uid)
                else self.white_sid == self.host_sid
            )
            self.board = chess.Board()
            self.moves_history = []
            self.white_time_ms = self.initial_time_ms
            self.black_time_ms = self.initial_time_ms
            self.last_turn_ts_ms = None
            self.draw_offered_by = None
            self.rematch_offered_by = None
            self.winner = None
            self.end_reason = None
            self.persisted = False
            self.status = "ACTIVE"
            self.last_activity = time.time()

            roll = self._assign_colors_locked(
                host_is_white=not prev_white_is_host,
                roll_delay_ms=roll_delay_ms,
                start_grace_ms=800,
            )
            return {
                "status": "ACCEPTED",
                "roomId": self.room_id,
                "roll": roll,
            }

    def to_dict(self) -> Dict[str, Any]:
        with self.lock:
            w_ms, b_ms = self._compute_live_clocks_locked()
            return {
                "roomId": self.room_id,
                "mode": self.mode,
                "status": self.status,
                "isRated": self.is_rated,
                "fen": self.board.fen(),
                "turn": "W" if self.board.turn == chess.WHITE else "B",
                "hostName": self.host_name,
                "guestName": self.guest_name,
                "whiteName": self.white_name,
                "blackName": self.black_name,
                "whiteUid": self.white_uid or "",
                "blackUid": self.black_uid or "",
                "whiteElo": self.white_elo,
                "blackElo": self.black_elo,
                "timeControl": self.time_control,
                "isUntimed": self.is_untimed,
                "initialTimeMs": self.initial_time_ms,
                "incrementMs": self.increment_ms,
                "whiteTimeMs": w_ms,
                "blackTimeMs": b_ms,
                "movesCount": len(self.moves_history),
                "movesHistory": list(self.moves_history),
                "winner": self.winner,
                "endReason": self.end_reason,
                "roll": self.roll_payload,
                "qrExpiresAtMs": int(self.qr_expires_at * 1000) if self.qr_expires_at else None,
                "serverTimeMs": _now_ms(),
            }


class RoomManager:
    def __init__(self):
        self._lock = threading.RLock()
        self.rooms: Dict[str, GameRoom] = {}

    def generate_room_code(self) -> str:
        with self._lock:
            while True:
                code = f"PAWN-{''.join(random.choices(string.digits, k=6))}"
                if code not in self.rooms:
                    return code

    def create_room(
        self,
        host_sid: str,
        host_name: str = "Player 1",
        time_control: str = "10+0",
        host_uid: Optional[str] = None,
        host_elo: int = 0,
        is_rated: bool = True,
        mode: str = "room",
        qr_ttl_seconds: Optional[int] = None,
    ) -> GameRoom:
        self.cleanup_stale_rooms()
        room_id = self.generate_room_code()
        room = GameRoom(
            room_id,
            host_sid,
            host_name,
            time_control,
            host_uid=host_uid,
            host_elo=host_elo,
            is_rated=is_rated,
            mode=mode,
            qr_ttl_seconds=qr_ttl_seconds,
        )
        with self._lock:
            self.rooms[room_id] = room
        return room

    def get_room(self, room_id: Optional[str]) -> Optional[GameRoom]:
        if not isinstance(room_id, str) or not room_id:
            return None
        with self._lock:
            return self.rooms.get(room_id.strip().upper()) or self.rooms.get(room_id.strip())

    def remove_room(self, room_id: str) -> None:
        with self._lock:
            room = self.rooms.pop(room_id, None)
        if room:
            room.cancel_disconnect_timers()

    def handle_disconnect(self, sid: str) -> List[Tuple[str, bool]]:
        """
        Handles player disconnection.
        Returns a list of (room_id, notify_opponent) tuples for rooms affected.
        Removes LOBBY and COMPLETED rooms immediately; marks ACTIVE rooms for notification
        and removes them if both players are gone.
        """
        affected: List[Tuple[str, bool]] = []
        with self._lock:
            items = list(self.rooms.items())
        for room_id, room in items:
            if room.host_sid == sid or room.guest_sid == sid:
                if room.status == "ACTIVE":
                    affected.append((room_id, True))
                    room.mark_seat_disconnected(sid)
                    if not room.host_sid and room.guest_sid is None:
                        self.remove_room(room_id)
                else:
                    self.remove_room(room_id)
                    affected.append((room_id, False))
        self.cleanup_stale_rooms()
        return affected

    def find_active_room_for_uid(self, uid: str) -> Optional[GameRoom]:
        if not uid:
            return None
        with self._lock:
            for room in self.rooms.values():
                if room.status == "ACTIVE" and uid in (room.host_uid, room.guest_uid):
                    return room
        return None

    def cleanup_stale_rooms(
        self, max_age_seconds: int = 3600, completed_ttl_seconds: int = 300
    ) -> int:
        """Removes expired QR lobbies, completed rooms, or abandoned rooms."""
        now = time.time()
        removed = 0
        with self._lock:
            items = list(self.rooms.items())
        for room_id, room in items:
            age = now - room.last_activity
            if (
                room.is_qr_expired()
                or (room.status == "COMPLETED" and age >= completed_ttl_seconds)
                or age >= max_age_seconds
            ):
                self.remove_room(room_id)
                removed += 1
        return removed


ROOM_MANAGER = RoomManager()
