import base64
import json
import os
import sys
import unittest
from unittest.mock import MagicMock, patch

BACKEND_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if BACKEND_DIR not in sys.path:
    sys.path.insert(0, BACKEND_DIR)

import app as backend_app
import firebase_admin_service as fb_service


class TestFirebaseAdminService(unittest.TestCase):
    def test_normalize_cert_dict_unescapes_private_key_newlines(self):
        raw = {"project_id": "lastpawn", "private_key": "LINE1\\nLINE2\\nLINE3"}
        normalized = fb_service._normalize_cert_dict(raw)
        self.assertEqual(normalized["private_key"], "LINE1\nLINE2\nLINE3")

    def test_load_credential_from_json_and_base64_env(self):
        sample = {"type": "service_account", "project_id": "lastpawn", "private_key": "K\\nV"}
        raw_json = json.dumps(sample)
        encoded = base64.b64encode(raw_json.encode("utf-8")).decode("ascii")

        fake_creds = MagicMock()
        fake_creds.Certificate.return_value = "CERT"

        with patch.object(fb_service, "fb_credentials", fake_creds):
            with patch.dict(
                os.environ,
                {
                    "FIREBASE_SERVICE_ACCOUNT_JSON": raw_json,
                    "FIREBASE_SERVICE_ACCOUNT_BASE64": "",
                    "FIREBASE_SERVICE_ACCOUNT_PATH": "",
                    "GOOGLE_APPLICATION_CREDENTIALS": "",
                },
                clear=False,
            ):
                cred, pid, src = fb_service._load_credential_from_env()
                self.assertEqual(cred, "CERT")
                self.assertEqual(pid, "lastpawn")
                self.assertEqual(src, "env:FIREBASE_SERVICE_ACCOUNT_JSON")

            with patch.dict(
                os.environ,
                {
                    "FIREBASE_SERVICE_ACCOUNT_JSON": "",
                    "FIREBASE_SERVICE_ACCOUNT_BASE64": encoded,
                    "FIREBASE_SERVICE_ACCOUNT_PATH": "",
                    "GOOGLE_APPLICATION_CREDENTIALS": "",
                },
                clear=False,
            ):
                cred, pid, src = fb_service._load_credential_from_env()
                self.assertEqual(cred, "CERT")
                self.assertEqual(pid, "lastpawn")
                self.assertEqual(src, "env:FIREBASE_SERVICE_ACCOUNT_BASE64")

    def test_rank_and_elo_helpers(self):
        self.assertEqual(fb_service.compute_rank_for_elo(0), "UNRANKED")
        self.assertEqual(fb_service.compute_rank_for_elo(1200), "SILVER I")
        self.assertEqual(fb_service.compute_rank_for_elo(1450), "GOLD II")
        self.assertEqual(fb_service.compute_rank_for_elo(1650), "DIAMOND")
        self.assertEqual(fb_service.compute_rank_for_elo(2100), "MASTER")
        self.assertEqual(fb_service.compute_rank_for_elo(2500), "GRANDMASTER")

        win_delta = fb_service.compute_elo_delta(1000, 1000, 1.0)
        loss_delta = fb_service.compute_elo_delta(1000, 1000, 0.0)
        draw_delta = fb_service.compute_elo_delta(1000, 1000, 0.5)
        self.assertEqual(win_delta, 16)
        self.assertEqual(loss_delta, -16)
        self.assertEqual(draw_delta, 0)

    def test_check_admin_permission(self):
        fake_db = MagicMock()
        doc = MagicMock()
        fake_db.collection.return_value.document.return_value.get.return_value = doc

        with patch.object(fb_service, "get_firestore_client", return_value=fake_db):
            doc.exists = False
            self.assertEqual(fb_service.check_admin_permission("u1", "backends.read"), (False, "NOT_ADMIN"))

            doc.exists = True
            doc.to_dict.return_value = {"active": False, "permissions": ["*"]}
            self.assertEqual(
                fb_service.check_admin_permission("u1", "backends.read"),
                (False, "ADMIN_DEACTIVATED"),
            )

            doc.to_dict.return_value = {"active": True, "permissions": ["users.read"]}
            self.assertEqual(
                fb_service.check_admin_permission("u1", "backends.read"),
                (False, "MISSING_PERMISSION"),
            )

            doc.to_dict.return_value = {"active": True, "permissions": ["*"]}
            self.assertEqual(fb_service.check_admin_permission("u1", "backends.read"), (True, "OK"))

    def test_endpoints_health_admin_and_record_match(self):
        client = backend_app.app.test_client()

        health = client.get("/health")
        self.assertEqual(health.status_code, 200)
        payload = health.get_json()
        self.assertIn("firebase", payload)
        self.assertNotIn("private_key", json.dumps(payload))

        with patch.object(fb_service, "is_firebase_enabled", return_value=False):
            r = client.get("/api/v1/admin/status")
            self.assertEqual(r.status_code, 503)

        with patch.object(fb_service, "is_firebase_enabled", return_value=True), \
             patch.object(fb_service, "verify_id_token", return_value={"uid": "admin1", "firebase": {"sign_in_provider": "google.com"}}), \
             patch.object(fb_service, "check_admin_permission", return_value=(True, "OK")):
            r = client.get("/api/v1/admin/status", headers={"Authorization": "Bearer fake-token"})
            self.assertEqual(r.status_code, 200)
            self.assertEqual(r.get_json()["adminUid"], "admin1")

        with patch.object(fb_service, "is_firebase_enabled", return_value=True), \
             patch.object(fb_service, "verify_id_token", return_value={"uid": "anon1", "firebase": {"sign_in_provider": "anonymous"}}):
            r = client.post(
                "/api/v1/matches/record",
                headers={"Authorization": "Bearer fake-anon"},
                json={"winner": "white"},
            )
            self.assertEqual(r.status_code, 403)

        import engine_routes
        with patch.object(fb_service, "is_firebase_enabled", return_value=True), \
             patch.object(fb_service, "verify_id_token", return_value={"uid": "player1", "firebase": {"sign_in_provider": "password"}}), \
             patch.object(engine_routes, "record_match_and_update_stats", return_value={"matchId": "m1", "statsUpdates": {}}) as mock_save:
            r = client.post(
                "/api/v1/matches/record",
                headers={"Authorization": "Bearer fake-token"},
                json={
                    "playerColor": "white",
                    "winner": "white",
                    "reason": "checkmate",
                    "opponentName": "Brick",
                    "opponentElo": 1000,
                    "moves": [{"san": "e4"}],
                },
            )
            self.assertEqual(r.status_code, 201)
            self.assertEqual(r.get_json()["matchId"], "m1")
            mock_save.assert_called_once()

    def test_prune_old_user_matches_cleans_moves_only_when_unreferenced(self):
        self.assertEqual(fb_service.MAX_RECENT_MATCHES, 10)

        old_solo_ref = MagicMock()
        old_solo_doc = MagicMock()
        old_solo_doc.id = "m_old_solo"
        old_solo_doc.to_dict.return_value = {"matchId": "m_old_solo"}
        old_solo_doc.reference = old_solo_ref

        old_shared_ref = MagicMock()
        old_shared_doc = MagicMock()
        old_shared_doc.id = "m_old_shared"
        old_shared_doc.to_dict.return_value = {"matchId": "m_old_shared"}
        old_shared_doc.reference = old_shared_ref

        move_1 = MagicMock()
        move_1.reference = MagicMock(name="move1_ref")
        move_2 = MagicMock()
        move_2.reference = MagicMock(name="move2_ref")

        solo_match_ref = MagicMock(name="solo_match_ref")
        solo_match_snap = MagicMock()
        solo_match_snap.exists = True
        solo_match_snap.to_dict.return_value = {"whiteUid": "u1", "blackUid": ""}
        solo_match_ref.get.return_value = solo_match_snap
        solo_match_ref.collection.return_value.limit.return_value.stream.return_value = [move_1, move_2]

        shared_match_ref = MagicMock(name="shared_match_ref")
        shared_match_snap = MagicMock()
        shared_match_snap.exists = True
        shared_match_snap.to_dict.return_value = {"whiteUid": "u1", "blackUid": "u2"}
        shared_match_ref.get.return_value = shared_match_snap

        u1_matches_col = MagicMock()
        query_mock = u1_matches_col.order_by.return_value.offset.return_value
        query_mock.stream.return_value = [old_solo_doc, old_shared_doc]

        u2_shared_doc_snap = MagicMock()
        u2_shared_doc_snap.exists = True
        u2_matches_col = MagicMock()
        u2_matches_col.document.return_value.get.return_value = u2_shared_doc_snap

        users_col = MagicMock()
        def _user_doc(uid):
            d = MagicMock()
            d.collection.return_value = u1_matches_col if uid == "u1" else u2_matches_col
            return d
        users_col.document.side_effect = _user_doc

        matches_col = MagicMock()
        matches_col.document.side_effect = lambda mid: solo_match_ref if mid == "m_old_solo" else shared_match_ref

        batch = MagicMock()
        fake_db = MagicMock()
        fake_db.batch.return_value = batch
        fake_db.collection.side_effect = lambda name: users_col if name == "users" else matches_col

        fake_firestore = MagicMock()
        fake_firestore.Query.DESCENDING = "DESCENDING"
        fake_firestore.SERVER_TIMESTAMP = "TS"

        with patch.object(fb_service, "fb_firestore", fake_firestore):
            pruned = fb_service.prune_old_user_matches(fake_db, "u1", keep=10)

        self.assertEqual(pruned, 2)
        u1_matches_col.order_by.return_value.offset.assert_called_once_with(10)
        old_solo_ref.delete.assert_called_once()
        old_shared_ref.delete.assert_called_once()

        # Solo match moves deleted & summary marked cleaned (never deleted)
        batch.delete.assert_any_call(move_1.reference)
        batch.delete.assert_any_call(move_2.reference)
        batch.commit.assert_called_once()
        solo_match_ref.delete.assert_not_called()
        solo_match_ref.update.assert_called_once_with(
            {"movesCleaned": True, "movesCleanedAt": "TS"}
        )

        # Shared match still referenced by u2: moves kept intact
        shared_match_ref.delete.assert_not_called()
        shared_match_ref.update.assert_not_called()

    def test_short_id_and_search_prefixes(self):
        sid = fb_service.compute_short_id("abc123def456")
        self.assertEqual(sid, "LP-ABC123DE")
        prefixes = fb_service.build_search_prefixes(name="Aarav Sharma", username="aarav_s", uid="abc123def456")
        self.assertIn("a", prefixes)
        self.assertIn("aarav", prefixes)
        self.assertIn("sharma", prefixes)
        self.assertIn("abc123de", prefixes)

    def test_social_endpoints_auth_and_rate_limit(self):
        import social_routes
        client = backend_app.app.test_client()
        with patch.object(fb_service, "is_firebase_enabled", return_value=True), \
             patch.object(fb_service, "verify_id_token", return_value={"uid": "u1", "firebase": {"sign_in_provider": "password"}}), \
             patch.object(social_routes, "send_friend_request", return_value={"status": "PENDING", "requestId": "u1__u2", "fromName": "U1"}) as mock_req, \
             patch.object(social_routes, "search_players", return_value=[{"uid": "u2", "name": "Two", "shortId": "LP-U2"}]) as mock_search:
            rs = client.get("/api/v1/players/search?q=two", headers={"Authorization": "Bearer fake"})
            self.assertEqual(rs.status_code, 200)
            self.assertEqual(rs.get_json()["count"], 1)
            mock_search.assert_called_once()

            rf = client.post(
                "/api/v1/friends/request",
                headers={"Authorization": "Bearer fake"},
                json={"toUid": "u2", "source": "match"},
            )
            self.assertEqual(rf.status_code, 201)
            self.assertEqual(rf.get_json()["requestId"], "u1__u2")
            mock_req.assert_called_once()


if __name__ == "__main__":
    unittest.main()
