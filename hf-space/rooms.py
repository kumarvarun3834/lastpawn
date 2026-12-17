import random
import string
import time
import chess
from typing import Dict, Any, Optional

class GameRoom:
    def __init__(self, room_id: str, host_sid: str, host_name: str = "Player 1", time_control: str = "10+0"):
        self.room_id = room_id
        self.host_sid = host_sid
        self.host_name = host_name
        self.guest_sid: Optional[str] = None
        self.guest_name: Optional[str] = None

        self.time_control = time_control
        self.status = "LOBBY"  # LOBBY, ACTIVE, COMPLETED

        self.board = chess.Board()
        self.white_sid = host_sid
        self.black_sid: Optional[str] = None

        self.created_at = time.time()
        self.moves_history = []

    def join_guest(self, guest_sid: str, guest_name: str = "Player 2") -> bool:
        if self.status != "LOBBY" or self.guest_sid is not None:
            return False

        self.guest_sid = guest_sid
        self.guest_name = guest_name
        self.black_sid = guest_sid
        self.status = "ACTIVE"
        return True

    def make_move(self, sender_sid: str, san_or_uci: str) -> Dict[str, Any]:
        """Validates move, executes it on master board, and returns status payload."""
        if self.status != "ACTIVE":
            return {"error": "GAME_NOT_ACTIVE", "message": "Match is not active."}

        # Verify sender turn
        is_white_turn = (self.board.turn == chess.WHITE)
        expected_sid = self.white_sid if is_white_turn else self.black_sid

        if sender_sid != expected_sid:
            return {"error": "OUT_OF_TURN", "message": "It is not your turn."}

        # Parse move
        try:
            move = self.board.parse_san(san_or_uci)
        except ValueError:
            try:
                move = chess.Move.from_uci(san_or_uci)
            except ValueError:
                return {"error": "INVALID_MOVE_FORMAT", "message": f"Cannot parse move '{san_or_uci}'."}

        if move not in self.board.legal_moves:
            return {"error": "ILLEGAL_MOVE", "message": "Move is illegal in current position."}

        san_str = self.board.san(move)
        self.board.push(move)
        self.moves_history.append(san_str)

        is_checkmate = self.board.is_checkmate()
        is_draw = self.board.is_game_over() and not is_checkmate

        if is_checkmate or is_draw:
            self.status = "COMPLETED"

        return {
            "status": "SUCCESS",
            "san": san_str,
            "uci": move.uci(),
            "fen": self.board.fen(),
            "nextTurn": "W" if self.board.turn == chess.WHITE else "B",
            "isCheckmate": is_checkmate,
            "isDraw": is_draw,
            "winner": "W" if (is_checkmate and not is_white_turn) else ("B" if is_checkmate else None)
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
            "movesCount": len(self.moves_history)
        }


class RoomManager:
    def __init__(self):
        self.rooms: Dict[str, GameRoom] = {}

    def generate_room_code(self) -> str:
        while True:
            code = f"PAWN-{''.join(random.choices(string.digits, k=6))}"
            if code not in self.rooms:
                return code

    def create_room(self, host_sid: str, host_name: str = "Player 1", time_control: str = "10+0") -> GameRoom:
        room_id = self.generate_room_code()
        room = GameRoom(room_id, host_sid, host_name, time_control)
        self.rooms[room_id] = room
        return room

    def get_room(self, room_id: str) -> Optional[GameRoom]:
        return self.rooms.get(room_id)

    def remove_room(self, room_id: str):
        if room_id in self.rooms:
            del self.rooms[room_id]


ROOM_MANAGER = RoomManager()
