import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient

import api
from api_auth import authenticated_uid, require_admin


class ApiEndpointTests(unittest.TestCase):
    def setUp(self):
        self.client = TestClient(api.app)
        api.app.dependency_overrides[authenticated_uid] = lambda: "account-a"
        self.addCleanup(api.app.dependency_overrides.clear)

    def test_health_endpoint_is_public_and_reports_api(self):
        response = self.client.get("/health")
        self.assertEqual(response.status_code, 200)
        self.assertTrue(response.json()["ok"])

    def test_profile_rejects_cross_account_access(self):
        response = self.client.get("/profile/account-b")
        self.assertEqual(response.status_code, 403)

    def test_profile_uses_authenticated_account_and_persistent_store(self):
        expected = {"user_id": "account-a", "progress": {}, "missions": []}
        with patch.object(api, "load_persistent_profile", return_value=expected) as load:
            response = self.client.get("/profile/account-a")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), expected)
        load.assert_called_once_with("account-a")

    def test_mission_request_cannot_award_another_account(self):
        response = self.client.post("/missions/complete", json={
            "user_id": "account-b", "mission_id": "chat"
        })
        self.assertEqual(response.status_code, 403)

    def test_feedback_is_recorded_for_token_owner_not_body_user(self):
        with patch.object(api, "record_feedback") as record:
            response = self.client.post("/feedback", json={
                "user_id": "account-b", "useful": True
            })
        self.assertEqual(response.status_code, 200)
        record.assert_called_once_with("account-a", True)

    def test_history_limit_is_bounded(self):
        response = self.client.get("/history/account-a?limit=100000")
        self.assertEqual(response.status_code, 422)

    def test_admin_progress_route_requires_admin_and_updates_only_session_owner(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        expected = {"user_id": "admin-a", "progress": {"level": 12, "xp": 300}, "missions": []}
        with patch.object(api, "admin_set_progress", return_value=expected) as update:
            response = self.client.patch(
                "/admin/me/progress", json={"level": 12, "xp": 300}
            )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), expected)
        update.assert_called_once_with("admin-a", 12, 300)

    def test_admin_progress_route_rejects_invalid_payload(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        with patch.object(api, "admin_set_progress") as update:
            response = self.client.patch(
                "/admin/me/progress", json={"level": 0, "xp": -1}
            )
        self.assertEqual(response.status_code, 422)
        update.assert_not_called()

    def test_economy_read_uses_authenticated_account(self):
        expected = {"coins": 12, "owned_pets": ["cat"]}
        with patch.object(api, "load_economy", return_value=expected) as load:
            response = self.client.get("/economy")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"exists": True, "economy": expected})
        load.assert_called_once_with("account-a")

    def test_economy_action_uses_session_owner_not_request_user(self):
        expected = {"success": True, "reward": 15, "economy": {"coins": 15}}
        with patch.object(api, "apply_economy_action", return_value=expected) as apply:
            response = self.client.post(
                "/economy/action",
                json={"action": "claim_daily", "payload": {"user_id": "account-b"}},
            )
        self.assertEqual(response.status_code, 200)
        apply.assert_called_once_with("account-a", "claim_daily", {"user_id": "account-b"})

    def test_legacy_economy_import_is_scoped_to_authenticated_account(self):
        expected = {"coins": 20}
        with patch.object(api, "import_legacy_economy", return_value=expected) as migrate:
            response = self.client.post(
                "/economy/legacy-import",
                json={"coins": 20, "owned_pets": ["cat"]},
            )
        self.assertEqual(response.status_code, 200)
        migrate.assert_called_once()
        self.assertEqual(migrate.call_args.args[0], "account-a")

    def test_admin_coin_grant_requires_admin_dependency(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        expected = {"coins": 100}
        with patch.object(api, "admin_grant_coins", return_value=expected) as grant:
            response = self.client.post("/admin/economy/grant", json={"amount": 100})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["economy"], expected)
        grant.assert_called_once_with("admin-a", 100)

    def test_regular_user_cannot_grant_admin_coins(self):
        # Keep this authorization test isolated from live Supabase availability.
        with patch("api_auth.get_account", return_value={"role": "usuario_regular"}):
            response = self.client.post("/admin/economy/grant", json={"amount": 100})
        self.assertEqual(response.status_code, 403)

    def test_admin_user_list_requires_admin_dependency(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        expected = [{"id": "account-a", "display_name": "A", "email": "a@example.com",
                     "photo_url": None, "role": "usuario_regular"}]
        with patch.object(api, "list_accounts", return_value=expected):
            response = self.client.get("/admin/users")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["users"], expected)

    def test_admin_cannot_demote_own_account(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        with patch.object(api, "update_account_role") as update:
            response = self.client.patch(
                "/admin/users/admin-a/role", json={"role": "usuario_regular"}
            )
        self.assertEqual(response.status_code, 409)
        update.assert_not_called()

    def test_admin_cannot_delete_own_account(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        with patch.object(api, "delete_account") as delete:
            response = self.client.delete("/admin/users/admin-a")
        self.assertEqual(response.status_code, 409)
        delete.assert_not_called()

    def test_admin_can_delete_another_account(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        expected = {"id": "account-b", "email": "b@example.com", "deleted": True}
        with patch.object(api, "delete_account", return_value=expected) as delete:
            response = self.client.delete("/admin/users/account-b")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), expected)
        delete.assert_called_once_with("account-b")

    def test_admin_can_change_another_account_role(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        expected = {"id": "account-b", "display_name": "B", "email": "b@example.com",
                    "photo_url": None, "role": "administrador"}
        with patch.object(api, "update_account_role", return_value=expected) as update:
            response = self.client.patch(
                "/admin/users/account-b/role", json={"role": "administrador"}
            )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["user"], expected)
        update.assert_called_once_with("account-b", "administrador")

    def test_friend_qr_requires_linked_firebase_uid(self):
        with patch.object(api, "get_firebase_uid", return_value=None):
            response = self.client.post("/friends/invite")
        self.assertEqual(response.status_code, 409)

    def test_friend_qr_returns_public_uuid_and_signed_token(self):
        public_uuid = "f3a6b6a0-9b21-4c32-9c71-6b1c2d7a9f40"
        with (
            patch.object(api, "get_firebase_uid", return_value="firebase-uid-a"),
            patch.object(api, "get_account_public_uuid", return_value=public_uuid),
            patch.object(api, "create_invite", return_value="signed-token"),
        ):
            response = self.client.post("/friends/invite")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["uuid"], public_uuid)
        self.assertEqual(response.json()["token"], "signed-token")
        self.assertEqual(response.json()["expires_in"], 300)

    def test_manual_friend_link_resolves_public_uuid(self):
        public_uuid = "f3a6b6a0-9b21-4c32-9c71-6b1c2d7a9f40"
        with (
            patch.object(api, "get_account_id_by_public_uuid", return_value="account-b"),
            patch.object(api, "persist_friend") as persist,
        ):
            response = self.client.post(
                "/friends/link",
                json={"user_id": "account-a", "friend_id": public_uuid},
            )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"ok": True, "friend_id": "account-b"})
        persist.assert_called_once_with("account-a", "account-b")

    def test_friend_qr_is_bound_to_current_firebase_identity(self):
        from services.qr_invites import create_invite

        public_uuid = "f3a6b6a0-9b21-4c32-9c71-6b1c2d7a9f40"
        token = create_invite(public_uuid, "firebase-uid-b")
        with (
            patch.object(api, "get_account_id_by_public_uuid", return_value="account-b"),
            patch.object(api, "get_firebase_uid", return_value="firebase-uid-b"),
            patch.object(api, "persist_friend") as persist,
        ):
            response = self.client.post(
                "/friends/invite/accept", json={"token": token}
            )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {
            "ok": True,
            "friend_id": "account-b",
            "friend_uuid": public_uuid,
        })
        persist.assert_called_once_with("account-a", "account-b")

    def test_friend_qr_rejects_replaced_firebase_identity(self):
        from services.qr_invites import create_invite

        public_uuid = "f3a6b6a0-9b21-4c32-9c71-6b1c2d7a9f40"
        token = create_invite(public_uuid, "firebase-uid-original")
        with (
            patch.object(api, "get_account_id_by_public_uuid", return_value="account-b"),
            patch.object(api, "get_firebase_uid", return_value="firebase-uid-replaced"),
            patch.object(api, "persist_friend") as persist,
        ):
            response = self.client.post(
                "/friends/invite/accept", json={"token": token}
            )
        self.assertEqual(response.status_code, 400)
        persist.assert_not_called()


if __name__ == "__main__":
    unittest.main()
