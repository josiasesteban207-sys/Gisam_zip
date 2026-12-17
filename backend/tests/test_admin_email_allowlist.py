import unittest
from types import SimpleNamespace
from unittest.mock import patch

import account_auth


class FakeQuery:
    def __init__(self, table_name, account, allowlisted):
        self.table_name = table_name
        self.account = account
        self.allowlisted = allowlisted
        self.operation = "select"
        self.payload = {}

    def select(self, *_args, **_kwargs):
        self.operation = "select"
        return self

    def update(self, payload):
        self.operation = "update"
        self.payload = payload
        return self

    def eq(self, *_args, **_kwargs):
        return self

    def limit(self, *_args, **_kwargs):
        return self

    def execute(self):
        if self.table_name == "admin_email_allowlist":
            return SimpleNamespace(
                data=[{"email": "madelinesamanthazumbasoriano@gmail.com"}]
                if self.allowlisted else []
            )
        return SimpleNamespace(data=[{**self.account, **self.payload}])


class AdminEmailAllowlistTests(unittest.TestCase):
    def test_verified_allowlisted_email_is_promoted(self):
        account = {"id": "new-account", "role": "usuario_regular"}
        def table(name):
            return FakeQuery(name, account, True)

        with patch.object(account_auth, "_table", side_effect=table):
            result = account_auth._promote_allowlisted_admin(
                account,
                "madelinesamanthazumbasoriano@gmail.com",
                {"email_verified": True},
            )

        self.assertEqual(result["role"], "administrador")

    def test_unverified_email_is_not_promoted(self):
        account = {"id": "new-account", "role": "usuario_regular"}
        with patch.object(account_auth, "_table") as table:
            result = account_auth._promote_allowlisted_admin(
                account,
                "madelinesamanthazumbasoriano@gmail.com",
                {"email_verified": False},
            )
        self.assertEqual(result["role"], "usuario_regular")
        table.assert_not_called()

    def test_unlisted_verified_email_is_not_promoted(self):
        account = {"id": "new-account", "role": "usuario_regular"}
        def table(name):
            return FakeQuery(name, account, False)

        with patch.object(account_auth, "_table", side_effect=table):
            result = account_auth._promote_allowlisted_admin(
                account,
                "someone@example.com",
                {"email_verified": True},
            )

        self.assertEqual(result["role"], "usuario_regular")


if __name__ == "__main__":
    unittest.main()
