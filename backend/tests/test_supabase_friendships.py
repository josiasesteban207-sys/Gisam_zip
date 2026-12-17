import unittest
from types import SimpleNamespace
from unittest.mock import Mock, patch

from services import supabase_gisam_store as store


class SupabaseFriendshipTests(unittest.TestCase):
    def test_add_friend_persists_reciprocal_rows_and_ensures_profiles(self):
        query = Mock()
        query.upsert.return_value = query
        query.execute.return_value = SimpleNamespace(data=[])

        with patch.object(store, "_ensure_profile") as ensure_profile, patch.object(
            store, "_table", return_value=query
        ):
            self.assertTrue(store.add_friend("account-a", "account-b"))

        self.assertEqual(
            [call.args[0] for call in ensure_profile.call_args_list],
            ["account-a", "account-b"],
        )
        query.upsert.assert_called_once_with(
            [
                {"user_id": "account-a", "friend_id": "account-b", "status": "accepted"},
                {"user_id": "account-b", "friend_id": "account-a", "status": "accepted"},
            ],
            on_conflict="user_id,friend_id",
            ignore_duplicates=True,
        )
        query.execute.assert_called_once()

    def test_add_friend_rejects_self_without_database_access(self):
        with patch.object(store, "_ensure_profile") as ensure_profile, patch.object(
            store, "_table"
        ) as table:
            self.assertFalse(store.add_friend("account-a", "account-a"))
        ensure_profile.assert_not_called()
        table.assert_not_called()

    def test_friends_reads_only_accepted_friend_ids_for_owner(self):
        query = Mock()
        query.select.return_value = query
        query.eq.return_value = query
        query.execute.return_value = SimpleNamespace(
            data=[{"friend_id": "account-b"}, {"friend_id": "account-c"}]
        )

        with patch.object(store, "_table", return_value=query):
            result = store.friends("account-a")

        self.assertEqual(result, [{"user_id": "account-b"}, {"user_id": "account-c"}])
        query.select.assert_called_once_with("friend_id")
        self.assertEqual(
            [call.args for call in query.eq.call_args_list],
            [("user_id", "account-a"), ("status", "accepted")],
        )


if __name__ == "__main__":
    unittest.main()
