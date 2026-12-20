import random
import string
import time
import chess
from typing import Dict, Any, List, Optional, Tuple


class GameRoom:
    def __init__(
        self,
        room_id: str,
        host_sid: str,
        host_name: str = "Player 1",
        time_control: str = "10+0",
        host_uid: Optional[str] = None,
    ):
        self.room_id = room_id
        self.host_sid = host_sid
        self.host_name = host_name
        self.host_uid: Optional[str] = host_uid
        self.guest_sid: Optional[str] = None
        self.guest_name: Optional[str] = None
        self.guest_uid: Optional[str] = None

        self.time_control = time_control
        self.status = "LOBBY"  # LOBBY, ACTIVE, COMPLETED

        self.board = chess.Board()
        self.white_sid = host_sid
        self.black_sid: Optional[str] = None

        now = time.time()
        self.created_at = now
        self.last_activity = now
        self.moves_history: List[str] = []
        self.persisted = False

    def join_guest(
        self,
        guest_sid: str,
        guest_name: str = "Player 2",
        guest_uid: Optional[str] = None,
    ) -> bool:
        if self.status != "LOBBY" or self.guest_sid is not None:
            return False

        self.guest_sid = guest_sid
        self.guest_name = guest_name
        self.guest_uid = guest_uid
        self.black_sid = guest_sid
        self.status = "ACTIVE"
        self.last_activity = time.time()
        return True

    def to_pgn(self) -> str:
        parts: List[str] = []
        for idx, san in enumerate(self.moves_history):
            if idx % 2 == 0:
                parts.append(f"{(idx // 2) + 1}. {san}")
            else:
                parts.append(san)
        return " ".join(parts)

    def make_move(self, sender_sid: str, san_or_uci: str) -> Dict[str, Any]:
        """Validates move, executes it on master board, and returns status payload."""
        if self.status != "ACTIVE":
            return {"error": "GAME_NOT_ACTIVE", "message": "Match is not active."}

        if not isinstance(san_or_uci, str) or not san_or_uci.strip():
            return {"error": "INVALID_MOVE_FORMAT", "message": "Move string is required."}

        move_str = san_or_uci.strip()

        # Verify sender turn
        is_white_turn = (self.board.turn == chess.WHITE)
        expected_sid = self.white_sid if is_white_turn else self.black_sid

        if sender_sid != expected_sid:
            return {"error": "OUT_OF_TURN", "message": "It is not your turn."}

        # Parse move
        try:
            move = self.board.parse_san(move_str)
        except ValueError:
            try:
                move = chess.Move.from_uci(move_str)
            except ValueError:
                return {"error": "INVALID_MOVE_FORMAT", "message": f"Cannot parse move '{move_str}'."}

        if move not in self.board.legal_moves:
            return {"error": "ILLEGAL_MOVE", "message": "Move is illegal in current position."}

        san_str = self.board.san(move)
        self.board.push(move)
        self.moves_history.append(san_str)
        self.last_activity = time.time()

        is_checkmate = self.board.is_checkmate()
        is_draw = self.board.is_game_over() and not is_checkmate

        if is_checkmate or is_draw:
            self.status = "COMPLETED"

        # is_white_turn represents the side that just played the move
        winner = "W" if (is_checkmate and is_white_turn) else ("B" if is_checkmate else None)

        return {
            "status": "SUCCESS",
            "san": san_str,
            "uci": move.uci(),
            "fen": self.board.fen(),
            "nextTurn": "W" if self.board.turn == chess.WHITE else "B",
            "isCheckmate": is_checkmate,
            "isDraw": is_draw,
            "winner": winner,
        }

    def resign(self, sender_sid: str) -> Dict[str, Any]:
        """Ends an active match via resignation by one of the seated players."""
        if self.status != "ACTIVE":
            return {"error": "GAME_NOT_ACTIVE", "message": "Match is not active."}

        if sender_sid == self.white_sid:
            winner = "B"
        elif sender_sid == self.black_sid:
            winner = "W"
        else:
            return {"error": "NOT_A_PLAYER", "message": "Only seated players can resign."}

        self.status = "COMPLETED"
        self.last_activity = time.time()
        return {
            "status": "SUCCESS",
            "roomId": self.room_id,
            "winner": winner,
            "reason": "resignation",
            "finalFen": self.board.fen(),
        }

    def to_dict(self) -> Dict[str, Any]:
        return {
            "roomId": self.room_id,
            "status": self.status,
            "fen": self.board.fen(),
            "turn": "W" if self.board.turn == chess.WHITE else "B",
            "hostName": self.host_name,
            "guestName": self.guest_name,
            "timeControl": self.time_control,
            "movesCount": len(self.moves_history),
        }


class RoomManager:
    def __init__(self):
        self.rooms: Dict[str, GameRoom] = {}

    def generate_room_code(self) -> str:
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
    ) -> GameRoom:
        self.cleanup_stale_rooms()
        room_id = self.generate_room_code()
        room = GameRoom(room_id, host_sid, host_name, time_control, host_uid=host_uid)
        self.rooms[room_id] = room
        return room

    def get_room(self, room_id: Optional[str]) -> Optional[GameRoom]:
        if not isinstance(room_id, str) or not room_id:
            return None
        return self.rooms.get(room_id)

    def remove_room(self, room_id: str):
        self.rooms.pop(room_id, None)

    def handle_disconnect(self, sid: str) -> List[Tuple[str, bool]]:
        """
        Handles player disconnection.
        Returns a list of (room_id, notify_opponent) tuples for rooms affected.
        Removes LOBBY and COMPLETED rooms immediately; marks ACTIVE rooms for notification
        and removes them if both players are gone.
        """
        affected: List[Tuple[str, bool]] = []
        for room_id, room in list(self.rooms.items()):
            if room.host_sid == sid or room.guest_sid == sid:
                if room.status == "ACTIVE":
                    affected.append((room_id, True))
                    room.last_activity = time.time()
                    if room.host_sid == sid:
                        room.host_sid = ""
                    if room.guest_sid == sid:
                        room.guest_sid = None
                    if not room.host_sid and room.guest_sid is None:
                        self.remove_room(room_id)
                else:
                    self.remove_room(room_id)
                    affected.append((room_id, False))
        self.cleanup_stale_rooms()
        return affected

    def cleanup_stale_rooms(self, max_age_seconds: int = 3600, completed_ttl_seconds: int = 300) -> int:
        """Removes expired or finished rooms to prevent unbounded memory growth."""
        now = time.time()
        removed = 0
        for room_id, room in list(self.rooms.items()):
            age = now - room.last_activity
            if (room.status == "COMPLETED" and age >= completed_ttl_seconds) or age >= max_age_seconds:
                self.remove_room(room_id)
                removed += 1
        return removed


ROOM_MANAGER = RoomManager()
