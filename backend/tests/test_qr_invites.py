import os
import unittest
from unittest.mock import patch

from services.qr_invites import (
    consume_invite,
    create_invite,
    firebase_uid_fingerprint,
)


class QrInviteTests(unittest.TestCase):
    def setUp(self):
        self.secret = patch.dict(
            os.environ,
            {"GISAM_QR_SECRET": "qr-test-secret-" * 3},
        )
        self.secret.start()
        self.addCleanup(self.secret.stop)
        self.public_uuid = "f3a6b6a0-9b21-4c32-9c71-6b1c2d7a9f40"

    def test_invite_round_trip_binds_public_uuid_and_firebase_uid_hash(self):
        token = create_invite(self.public_uuid, "firebase-uid-1", ttl_seconds=300)
        decoded = consume_invite(token)
        self.assertIsNotNone(decoded)
        public_uuid, expires_at, uid_hash = decoded
        self.assertEqual(public_uuid, self.public_uuid)
        self.assertGreater(expires_at, 0)
        self.assertEqual(uid_hash, firebase_uid_fingerprint("firebase-uid-1"))
        self.assertNotIn("firebase-uid-1", token)
        self.assertNotIn(self.public_uuid, token)

    def test_modified_token_is_rejected(self):
        token = create_invite(self.public_uuid, "firebase-uid-1")
        replacement = "A" if token[-1] != "A" else "B"
        self.assertIsNone(consume_invite(token[:-1] + replacement))

    def test_invite_is_bound_to_current_firebase_identity(self):
        token = create_invite(self.public_uuid, "firebase-uid-original")
        decoded = consume_invite(token)
        self.assertNotEqual(
            decoded[2],
            firebase_uid_fingerprint("firebase-uid-replaced"),
        )

    def test_invalid_public_uuid_is_rejected(self):
        with self.assertRaises(ValueError):
            create_invite("not-a-uuid", "firebase-uid-1")

    def test_missing_secret_is_rejected_on_creation(self):
        with patch.dict(os.environ, {"GISAM_QR_SECRET": "", "GISAM_JWT_SECRET": ""}):
            with self.assertRaises(RuntimeError):
                create_invite(self.public_uuid, "firebase-uid-1")


if __name__ == "__main__":
    unittest.main()
