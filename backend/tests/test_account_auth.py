import os
import unittest
from types import SimpleNamespace
from unittest.mock import patch

from fastapi import HTTPException

import account_auth


class _DuplicateError(Exception):
    code = "23505"


class _FakeQuery:
    def __init__(self, database, table):
        self.database = database
        self.table = table
        self.operation = "select"
        self.payload = None
        self.filters = {}
        self.columns = "*"
        self.limit_value = None

    def select(self, columns="*"):
        self.operation, self.columns = "select", columns
        return self

    def insert(self, payload):
        self.operation, self.payload = "insert", payload
        return self

    def update(self, payload):
        self.operation, self.payload = "update", payload
        return self

    def eq(self, key, value):
        self.filters[key] = value
        return self

    def limit(self, value):
        self.limit_value = value
        return self

    def order(self, *_args, **_kwargs):
        return self

    def execute(self):
        rows = self.database.setdefault(self.table, [])
        if self.operation == "insert":
            candidate = dict(self.payload)
            unique = "email" if self.table == "accounts" else "subject" if self.table == "google_identities" else None
            if unique and any(row.get(unique) == candidate.get(unique) for row in rows):
                raise _DuplicateError("duplicate")
            rows.append(candidate)
            return SimpleNamespace(data=[dict(candidate)])
        if self.operation == "update":
            matched = []
            for row in rows:
                if all(row.get(key) == value for key, value in self.filters.items()):
                    row.update(self.payload)
                    matched.append(dict(row))
            return SimpleNamespace(data=matched)
        matched = [dict(row) for row in rows if all(row.get(key) == value for key, value in self.filters.items())]
        if self.columns != "*":
            selected = [part.strip() for part in self.columns.split(",")]
            matched = [{key: row.get(key) for key in selected} for row in matched]
        if self.limit_value is not None:
            matched = matched[:self.limit_value]
        return SimpleNamespace(data=matched)


class _FakeSupabase:
    def __init__(self):
        self.database = {}

    def schema(self, _name):
        return self

    def table(self, name):
        return _FakeQuery(self.database, name)


class AccountAuthTests(unittest.TestCase):
    def setUp(self):
        self.fake = _FakeSupabase()
        self.client_patch = patch.object(account_auth, "supabase_client", self.fake)
        self.client_patch.start()
        self.addCleanup(self.client_patch.stop)
        self.secret_patch = patch.dict(os.environ, {"GISAM_JWT_SECRET": "test-secret-" * 4})
        self.secret_patch.start()
        self.addCleanup(self.secret_patch.stop)

    def test_manual_registration_and_login(self):
        registration = account_auth.register_account(
            "person@example.com", "a-strong-password", "Test User"
        )
        login = account_auth.login_account(
            "person@example.com", "a-strong-password"
        )
        self.assertEqual(registration["user"]["id"], login["user"]["id"])
        self.assertNotIn("password_hash", registration["user"])
        stored = self.fake.database["accounts"][0]["password_hash"]
        self.assertTrue(stored.startswith("scrypt$"))
        self.assertNotEqual(stored, "a-strong-password")
        self.assertEqual(
            registration["user"]["id"],
            account_auth.authenticate_access_token(registration["access_token"]),
        )
        with self.assertRaises(HTTPException) as error:
            account_auth.login_account("person@example.com", "incorrect")
        self.assertEqual(error.exception.status_code, 401)

    def test_duplicate_email_is_rejected(self):
        account_auth.register_account("person@example.com", "a-strong-password", "Test")
        with self.assertRaises(HTTPException) as error:
            account_auth.register_account("person@example.com", "another-password", "Other")
        self.assertEqual(error.exception.status_code, 409)

    def test_google_identity_reuses_verified_email_account(self):
        identity = {
            "sub": "google-subject", "email": "person@example.com",
            "email_verified": True, "name": "Google User",
            "picture": "https://example.com/avatar.png",
        }
        manual = account_auth.register_account("person@example.com", "a-strong-password", "Manual")
        with patch("google.oauth2.id_token.verify_oauth2_token", return_value=identity):
            first = account_auth.login_with_google("valid-token", "web-client")
            second = account_auth.login_with_google("valid-token", "web-client")
        self.assertEqual(manual["user"]["id"], first["user"]["id"])
        self.assertEqual(first["user"]["id"], second["user"]["id"])

    def test_registration_requires_jwt_secret_before_writing(self):
        with patch.dict(os.environ, {"GISAM_JWT_SECRET": ""}):
            with self.assertRaises(HTTPException) as error:
                account_auth.register_account("person@example.com", "a-strong-password", "Test")
        self.assertEqual(error.exception.status_code, 503)
        self.assertEqual(self.fake.database, {})

    def test_tampered_access_token_is_rejected(self):
        session = account_auth.register_account("person@example.com", "a-strong-password", "Test")
        token = session["access_token"]
        replacement = "A" if token[-1] != "A" else "B"
        with self.assertRaises(HTTPException) as error:
            account_auth.authenticate_access_token(token[:-1] + replacement)
        self.assertEqual(error.exception.status_code, 401)

    def test_unexposed_supabase_schema_returns_actionable_service_error(self):
        error = Exception("PGRST106 schema not exposed")
        error.code = "PGRST106"
        mapped = account_auth._database_http_error(error, "fallback")
        self.assertEqual(mapped.status_code, 503)
        self.assertIn("esquema gisam no esta expuesto", mapped.detail)


    def test_legacy_password_migration_preflight_accepts_only_correct_password(self):
        account_auth.register_account(
            "person@example.com", "legacy-password", "Legacy User"
        )
        account_auth.verify_legacy_password_for_migration(
            "person@example.com", "legacy-password"
        )
        with self.assertRaises(HTTPException) as wrong_password:
            account_auth.verify_legacy_password_for_migration(
                "person@example.com", "incorrect-password"
            )
        self.assertEqual(wrong_password.exception.status_code, 401)
        with self.assertRaises(HTTPException) as unknown_email:
            account_auth.verify_legacy_password_for_migration(
                "unknown@example.com", "legacy-password"
            )
        self.assertEqual(unknown_email.exception.status_code, 401)

    def test_firebase_creates_new_regular_account(self):
        identity = {
            "sub": "firebase-user-001",
            "aud": "gisam-387a9",
            "iss": "https://securetoken.google.com/gisam-387a9",
            "email": "new@example.com",
            "name": "New Firebase User",
            "firebase": {"sign_in_provider": "password", "identities": {}},
        }
        with patch.object(account_auth, "verify_firebase_identity", return_value=identity):
            session = account_auth.login_with_firebase("firebase-token")
        self.assertEqual(session["user"]["role"], "usuario_regular")
        self.assertEqual(
            self.fake.database["accounts"][0]["firebase_uid"],
            "firebase-user-001",
        )
        self.assertEqual(
            account_auth.authenticate_access_token(session["access_token"]),
            session["user"]["id"],
        )

    def test_firebase_links_legacy_password_account_without_changing_id(self):
        legacy = account_auth.register_account(
            "person@example.com", "same-password-123", "Legacy User"
        )
        identity = {
            "sub": "firebase-user-002",
            "aud": "gisam-387a9",
            "iss": "https://securetoken.google.com/gisam-387a9",
            "email": "person@example.com",
            "firebase": {"sign_in_provider": "password", "identities": {}},
        }
        with patch.object(account_auth, "verify_firebase_identity", return_value=identity):
            linked = account_auth.login_with_firebase(
                "firebase-token",
                legacy_password="same-password-123",
            )
        self.assertEqual(linked["user"]["id"], legacy["user"]["id"])
        self.assertEqual(
            self.fake.database["accounts"][0]["firebase_uid"],
            "firebase-user-002",
        )

    def test_firebase_does_not_merge_legacy_account_by_email_only(self):
        legacy = account_auth.register_account(
            "person@example.com", "original-password", "Legacy User"
        )
        identity = {
            "sub": "firebase-user-003",
            "aud": "gisam-387a9",
            "iss": "https://securetoken.google.com/gisam-387a9",
            "email": "person@example.com",
            "firebase": {"sign_in_provider": "password", "identities": {}},
        }
        with patch.object(account_auth, "verify_firebase_identity", return_value=identity):
            with self.assertRaises(HTTPException) as error:
                account_auth.login_with_firebase("firebase-token")
        self.assertEqual(error.exception.status_code, 409)
        self.assertEqual(self.fake.database["accounts"][0]["id"], legacy["user"]["id"])
        self.assertIsNone(self.fake.database["accounts"][0].get("firebase_uid"))

    def test_firebase_links_legacy_google_by_provider_subject(self):
        legacy = account_auth.register_account(
            "person@example.com", "old-password-123", "Legacy User"
        )
        google_identity = {
            "sub": "google-subject-001",
            "email": "person@example.com",
            "email_verified": True,
            "name": "Google User",
            "picture": None,
        }
        with patch(
            "google.oauth2.id_token.verify_oauth2_token",
            return_value=google_identity,
        ):
            account_auth.login_with_google("google-token", "web-client")
        firebase_identity = {
            "sub": "firebase-user-004",
            "aud": "gisam-387a9",
            "iss": "https://securetoken.google.com/gisam-387a9",
            "email": "person@example.com",
            "firebase": {
                "sign_in_provider": "google.com",
                "identities": {"google.com": ["google-subject-001"]},
            },
        }
        with patch.object(
            account_auth,
            "verify_firebase_identity",
            return_value=firebase_identity,
        ):
            linked = account_auth.login_with_firebase("firebase-token")
        self.assertEqual(linked["user"]["id"], legacy["user"]["id"])
        self.assertEqual(
            self.fake.database["accounts"][0]["firebase_uid"],
            "firebase-user-004",
        )


if __name__ == "__main__":
    unittest.main()
