import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient

import api
from api_auth import authenticated_uid


class EncryptedDiaryApiTests(unittest.TestCase):
    def setUp(self):
        self.client = TestClient(api.app)
        api.app.dependency_overrides[authenticated_uid] = lambda: "account-a"
        self.addCleanup(api.app.dependency_overrides.clear)

    def test_keyring_is_scoped_to_authenticated_account(self):
        expected = {"user_id": "account-a", "wrapped_key": "ciphertext-only"}
        with patch.object(api.diary_store, "get_keyring", return_value=expected) as get:
            response = self.client.get("/diary/keyring")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["keyring"], expected)
        get.assert_called_once_with("account-a")

    def test_entry_owner_comes_from_token_not_request_body(self):
        payload = {
            "id": "4b9e7c21-8b6a-4c10-9ef3-5c6c2e3f41ab",
            "ciphertext": "A" * 40,
            "nonce": "B" * 16,
            "key_version": 1,
            "user_id": "account-b",
        }
        with patch.object(api.diary_store, "create_entry", return_value={"id": payload["id"]}) as create:
            response = self.client.post("/diary/entries", json=payload)
        self.assertEqual(response.status_code, 201)
        create.assert_called_once_with(
            "account-a", payload["id"], payload["ciphertext"], payload["nonce"]
        )

    def test_entry_list_uses_authenticated_account(self):
        with patch.object(api.diary_store, "list_entries", return_value=[]) as list_entries:
            response = self.client.get("/diary/entries?limit=50")
        self.assertEqual(response.status_code, 200)
        list_entries.assert_called_once_with("account-a", 50)

    def test_delete_is_scoped_to_authenticated_account(self):
        entry_id = "4b9e7c21-8b6a-4c10-9ef3-5c6c2e3f41ab"
        with patch.object(api.diary_store, "delete_entry", return_value=True) as delete:
            response = self.client.delete(f"/diary/entries/{entry_id}")
        self.assertEqual(response.status_code, 200)
        delete.assert_called_once_with("account-a", entry_id)

    def test_keyring_rejects_weak_kdf_parameters(self):
        response = self.client.post("/diary/keyring", json={
            "wrapped_key": "A" * 48,
            "wrap_nonce": "B" * 16,
            "kdf_salt": "C" * 24,
            "kdf_iterations": 1000,
            "key_version": 1,
        })
        self.assertEqual(response.status_code, 422)


if __name__ == "__main__":
    unittest.main()
