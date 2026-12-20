import os
import sys
import unittest
from unittest.mock import MagicMock, patch

BACKEND_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if BACKEND_DIR not in sys.path:
    sys.path.insert(0, BACKEND_DIR)

import chess
import chess.engine
import bot_profiles
import engine as backend_engine
import rooms
import app as backend_app


class FakeScore:
    def __init__(self, cp):
        self._cp = cp

    def white(self):
        return self

    def score(self, mate_score=10000):
        return self._cp


class TestRooms(unittest.TestCase):
    def setUp(self):
        self.manager = rooms.RoomManager()

    def test_white_checkmate_reports_white_winner(self):
        # Scholar's mate: 1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7#
        room = self.manager.create_room("sid_w", "White")
        room.join_guest("sid_b", "Black")
        moves = [
            ("sid_w", "e4"), ("sid_b", "e5"),
            ("sid_w", "Qh5"), ("sid_b", "Nc6"),
            ("sid_w", "Bc4"), ("sid_b", "Nf6"),
            ("sid_w", "Qxf7#"),
        ]
        res = None
        for sid, san in moves:
            res = room.make_move(sid, san)
            self.assertEqual(res["status"], "SUCCESS")

        self.assertTrue(res["isCheckmate"])
        self.assertFalse(res["isDraw"])
        self.assertEqual(res["winner"], "W")
        self.assertEqual(room.status, "COMPLETED")

    def test_black_checkmate_reports_black_winner(self):
        # Fool's mate: 1. f3 e5 2. g4 Qh4#
        room = self.manager.create_room("sid_w", "White")
        room.join_guest("sid_b", "Black")
        moves = [
            ("sid_w", "f3"), ("sid_b", "e5"),
            ("sid_w", "g4"), ("sid_b", "Qh4#"),
        ]
        res = None
        for sid, san in moves:
            res = room.make_move(sid, san)
            self.assertEqual(res["status"], "SUCCESS")

        self.assertTrue(res["isCheckmate"])
        self.assertEqual(res["winner"], "B")
        self.assertEqual(room.status, "COMPLETED")

    def test_resign_returns_opponent_winner(self):
        room = self.manager.create_room("sid_w", "White")
        room.join_guest("sid_b", "Black")

        err = room.resign("stranger")
        self.assertEqual(err["error"], "NOT_A_PLAYER")

        res = room.resign("sid_w")
        self.assertEqual(res["status"], "SUCCESS")
        self.assertEqual(res["winner"], "B")
        self.assertEqual(res["reason"], "resignation")
        self.assertEqual(room.status, "COMPLETED")

    def test_invalid_move_inputs(self):
        room = self.manager.create_room("sid_w", "White")
        room.join_guest("sid_b", "Black")
        self.assertEqual(room.make_move("sid_w", "")["error"], "INVALID_MOVE_FORMAT")
        self.assertEqual(room.make_move("sid_w", None)["error"], "INVALID_MOVE_FORMAT")
        self.assertEqual(room.make_move("sid_b", "e5")["error"], "OUT_OF_TURN")

    def test_disconnect_and_stale_cleanup(self):
        lobby = self.manager.create_room("sid_lobby", "Host")
        affected = self.manager.handle_disconnect("sid_lobby")
        self.assertEqual(affected, [(lobby.room_id, False)])
        self.assertIsNone(self.manager.get_room(lobby.room_id))

        active = self.manager.create_room("sid_w", "White")
        active.join_guest("sid_b", "Black")
        affected = self.manager.handle_disconnect("sid_w")
        self.assertEqual(affected, [(active.room_id, True)])
        self.assertIsNotNone(self.manager.get_room(active.room_id))
        self.manager.handle_disconnect("sid_b")
        self.assertIsNone(self.manager.get_room(active.room_id))


class TestEngineAndProfiles(unittest.TestCase):
    def setUp(self):
        backend_engine.ANALYSIS_USAGE.clear()

    def test_difficulty_string_mapping(self):
        easy = bot_profiles.get_bot_profile("easy")
        medium = bot_profiles.get_bot_profile("medium")
        hard = bot_profiles.get_bot_profile("hard")
        gm = bot_profiles.get_bot_profile("grandmaster")
        self.assertLess(easy["elo"], medium["elo"])
        self.assertLess(medium["elo"], hard["elo"])
        self.assertLess(hard["elo"], gm["elo"])
        self.assertEqual(gm["elo"], 2850)

    def test_invalid_fen_returns_error(self):
        res = backend_engine.calculate_bot_move("not-a-valid-fen")
        self.assertEqual(res["error"], "INVALID_FEN")

        res_empty = backend_engine.calculate_bot_move("")
        self.assertEqual(res_empty["error"], "INVALID_FEN")

    def test_game_over_fen_returns_error(self):
        # Fool's mate final FEN
        board = chess.Board()
        for san in ["f3", "e5", "g4", "Qh4#"]:
            board.push_san(san)
        res = backend_engine.calculate_bot_move(board.fen())
        self.assertEqual(res["error"], "GAME_OVER")

    def test_calculate_bot_move_always_quits_engine(self):
        mock_engine = MagicMock()
        mock_engine.play.return_value = MagicMock(move=chess.Move.from_uci("e2e4"))
        with patch.object(backend_engine, "get_engine_instance", return_value=mock_engine):
            res = backend_engine.calculate_bot_move(chess.STARTING_FEN, bot_id="the_last_pawn", time_limit_ms=5000)
        self.assertIn("bestMove", res)
        mock_engine.quit.assert_called_once()

    def test_analyze_pgn_invalid_does_not_consume_quota(self):
        res = backend_engine.analyze_pgn("not valid pgn", user_id="u1")
        self.assertEqual(res["error"], "INVALID_PGN")
        self.assertNotIn("u1", backend_engine.ANALYSIS_USAGE)

        res_empty = backend_engine.analyze_pgn("[Event \"Empty\"]", user_id="u1")
        self.assertEqual(res_empty["error"], "INVALID_PGN")
        self.assertNotIn("u1", backend_engine.ANALYSIS_USAGE)

    def test_analyze_pgn_single_pass_and_quits_engine(self):
        mock_engine = MagicMock()
        # Initial + 2 plies = 3 calls (not 2*2 = 4)
        mock_engine.analyse.side_effect = [
            {"score": FakeScore(20)},
            {"score": FakeScore(10)},
            {"score": FakeScore(60)},
        ]
        with patch.object(backend_engine, "get_engine_instance", return_value=mock_engine):
            res = backend_engine.analyze_pgn("1. e4 e5", user_id="u2", depth=10)

        self.assertEqual(res["status"], "SUCCESS")
        self.assertEqual(mock_engine.analyse.call_count, 3)
        self.assertEqual(len(res["evalGraph"]), 3)
        self.assertEqual(len(res["moves"]), 2)
        self.assertEqual(res["moves"][0]["cpLoss"], 10.0)
        self.assertEqual(res["moves"][1]["cpLoss"], 50.0)
        mock_engine.quit.assert_called_once()


class TestFlaskAndSocketIO(unittest.TestCase):
    def setUp(self):
        backend_app.ROOM_MANAGER.rooms.clear()
        backend_engine.ANALYSIS_USAGE.clear()
        self.client = backend_app.app.test_client()

    def test_root_and_health_return_server_health(self):
        for path in ["/", "/health"]:
            resp = self.client.get(path)
            self.assertEqual(resp.status_code, 200)
            data = resp.get_json()
            self.assertEqual(data["status"], "UP")
            self.assertIn("stockfishAvailable", data)
            self.assertIn("activeRooms", data)
            self.assertIn("timestamp", data)
            self.assertIn("version", data)

    def test_bot_move_invalid_json_and_fen(self):
        resp = self.client.post("/api/v1/bot/move", data="{bad", content_type="application/json")
        self.assertEqual(resp.status_code, 400)

        resp = self.client.post("/api/v1/bot/move", json={"fen": "bad-fen"})
        self.assertEqual(resp.status_code, 400)
        self.assertEqual(resp.get_json()["error"], "INVALID_FEN")

    def test_analyze_proxy_ip_and_quota(self):
        with patch.object(backend_engine, "get_engine_instance", return_value=None):
            for i in range(3):
                resp = self.client.post(
                    "/api/v1/analyze",
                    json={"pgn": "1. e4 e5"},
                    headers={"X-Forwarded-For": "203.0.113.5, 10.0.0.1"},
                )
                self.assertEqual(resp.status_code, 200, f"request {i}")

            resp_429 = self.client.post(
                "/api/v1/analyze",
                json={"pgn": "1. e4 e5"},
                headers={"X-Forwarded-For": "203.0.113.5, 10.0.0.1"},
            )
            self.assertEqual(resp_429.status_code, 429)

            resp_other = self.client.post(
                "/api/v1/analyze",
                json={"pgn": "1. e4 e5"},
                headers={"X-Forwarded-For": "203.0.113.9"},
            )
            self.assertEqual(resp_other.status_code, 200)

    def test_socketio_lifecycle_and_resign(self):
        c1 = backend_app.socketio.test_client(backend_app.app)
        c2 = backend_app.socketio.test_client(backend_app.app)

        c1.emit("CREATE_ROOM", {"displayName": "Alice", "timeControl": "5+0"})
        c1_events = c1.get_received()
        created = next(e for e in c1_events if e["name"] == "ROOM_CREATED")
        room_id = created["args"][0]["roomId"]
        self.assertEqual(created["args"][0]["assignedColor"], "PENDING")

        c2.emit("JOIN_ROOM", {"roomCode": room_id, "displayName": "Bob"})
        c2_events = c2.get_received()
        c1_events = c1.get_received()
        self.assertTrue(any(e["name"] == "ROOM_JOINED" for e in c2_events))
        self.assertTrue(any(e["name"] == "MATCH_FOUND" for e in c2_events))
        self.assertTrue(any(e["name"] == "SIDE_ROLL" for e in c2_events))
        self.assertTrue(any(e["name"] == "MATCH_STARTED" for e in c2_events))

        c2_joined = next(e for e in c2_events if e["name"] == "ROOM_JOINED")["args"][0]
        c2_color = c2_joined["assignedColor"]
        white_client = c2 if c2_color == "W" else c1
        other_client = c1 if c2_color == "W" else c2
        expected_resign_winner = "B"

        white_client.emit("MAKE_MOVE", {"roomId": room_id, "san": "e4"})
        other_events = other_client.get_received()
        self.assertTrue(any(e["name"] == "MOVE_RELAYED" for e in other_events))

        white_client.emit("RESIGN", {"roomId": room_id})
        other_events = other_client.get_received()
        ended = next(e for e in other_events if e["name"] == "MATCH_ENDED")
        self.assertEqual(ended["args"][0]["winner"], expected_resign_winner)
        self.assertEqual(ended["args"][0]["reason"], "resignation")

        c1.emit("PING", None)
        pong = next(e for e in c1.get_received() if e["name"] == "PONG")["args"][0]
        self.assertIn("serverTimeMs", pong)

        c1.disconnect()
        c2.disconnect()
        self.assertNotIn(room_id, backend_app.ROOM_MANAGER.rooms)

    def test_csprng_color_roll_and_reconnect_and_rematch(self):
        room = rooms.ROOM_MANAGER.create_room("sid_h", "Host", "3+2", host_uid="u_host")
        self.assertTrue(room.join_guest("sid_g", "Guest", guest_uid="u_guest", randomize_colors=True))
        self.assertIsNotNone(room.roll_payload)
        self.assertIn(room.get_color_for_uid("u_host"), ("W", "B"))
        self.assertNotEqual(room.get_color_for_uid("u_host"), room.get_color_for_uid("u_guest"))

        # Reconnect swaps sid cleanly
        orig_host_color = room.get_color_for_uid("u_host")
        room.mark_seat_disconnected("sid_h")
        rec = room.reconnect_player(room.host_token, "sid_h_new")
        self.assertIsNotNone(rec)
        self.assertEqual(rec["assignedColor"], orig_host_color)

        # Rematch swaps colors
        first_white_uid = room.white_uid
        white_sid = room.white_sid
        black_sid = room.black_sid
        room.resign(white_sid)
        self.assertEqual(room.offer_rematch(white_sid)["status"], "SUCCESS")
        rem = room.accept_rematch(black_sid)
        self.assertEqual(rem["status"], "ACCEPTED")
        self.assertNotEqual(room.white_uid, first_white_uid)

    def test_matchmaking_queue_prevents_self_match_and_matches_two_users(self):
        import realtime_hub
        q = realtime_hub.MatchmakingQueue()
        st1, pair1, _ = q.enqueue_and_try_match(uid="u1", sid="s1", name="One", elo=1000, time_control="10+0")
        self.assertEqual(st1, "SEARCHING")
        self.assertIsNone(pair1)
        # Same user pinging again must not self-match
        st_self, pair_self, _ = q.enqueue_and_try_match(uid="u1", sid="s1", name="One", elo=1000, time_control="10+0")
        self.assertEqual(st_self, "SEARCHING")
        self.assertIsNone(pair_self)
        # Second user within Elo window matches immediately
        st2, pair2, _ = q.enqueue_and_try_match(uid="u2", sid="s2", name="Two", elo=1050, time_control="10+0")
        self.assertEqual(st2, "MATCHED")
        self.assertEqual({pair2[0]["uid"], pair2[1]["uid"]}, {"u1", "u2"})

    def test_presence_matchmaking_and_qr_endpoints(self):
        import firebase_admin_service as fb_service
        import matchmaking_routes
        backend_app.MATCHMAKING._entries.clear()
        backend_app.MATCHMAKING._pending_matches.clear()

        def _fake_verify(token):
            if token == "t1":
                return {"uid": "user_one", "firebase": {"sign_in_provider": "password"}}
            if token == "t2":
                return {"uid": "user_two", "firebase": {"sign_in_provider": "password"}}
            return None

        with patch.object(fb_service, "is_firebase_enabled", return_value=True), \
             patch.object(fb_service, "verify_id_token", side_effect=_fake_verify), \
             patch.object(matchmaking_routes, "get_public_player_summary", side_effect=lambda u: {"uid": u, "name": u, "username": u, "elo": 1000, "rank": "UNRANKED"}), \
             patch.object(matchmaking_routes, "count_pending_social", return_value={"pendingRequests": 0, "pendingInvites": 0}):
            # Presence ping
            rp = self.client.post(
                "/api/v1/presence/ping",
                headers={"Authorization": "Bearer t1"},
                json={"name": "One", "status": "online"},
            )
            self.assertEqual(rp.status_code, 200)
            self.assertEqual(rp.get_json()["presence"]["status"], "online")

            # Matchmaking pings
            m1 = self.client.post(
                "/api/v1/matchmaking/ping",
                headers={"Authorization": "Bearer t1"},
                json={"timeControl": "5+0", "isRated": True},
            )
            self.assertEqual(m1.status_code, 202)
            self.assertEqual(m1.get_json()["status"], "SEARCHING")

            m2 = self.client.post(
                "/api/v1/matchmaking/ping",
                headers={"Authorization": "Bearer t2"},
                json={"timeControl": "5+0", "isRated": True},
            )
            self.assertEqual(m2.status_code, 200)
            data2 = m2.get_json()
            self.assertEqual(data2["status"], "MATCH_FOUND")
            self.assertIn(data2["assignedColor"], ("W", "B"))
            self.assertIsNotNone(data2["roll"])

            # QR room creation
            qr = self.client.post(
                "/api/v1/pvp/qr-room",
                headers={"Authorization": "Bearer t1"},
                json={"timeControl": "10+0"},
            )
            self.assertEqual(qr.status_code, 201)
            qrd = qr.get_json()
            self.assertIn("/join/", qrd["joinUrl"])
            self.assertTrue(qrd["joinToken"])


if __name__ == "__main__":
    unittest.main()
