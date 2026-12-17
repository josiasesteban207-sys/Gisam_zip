import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from services import api_progress


class ApiProgressTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path_patch = patch.object(api_progress, "DB_PATH", Path(self.temp.name) / "gisam_test.db")
        self.path_patch.start()
        self.addCleanup(self.path_patch.stop)
        self.addCleanup(self.temp.cleanup)

    def test_progress_persists_and_is_isolated_by_account(self):
        first = api_progress.get_profile("account-a")
        second = api_progress.get_profile("account-b")
        self.assertEqual(first["progress"]["xp"], 0)
        api_progress.complete_mission("account-a", "tree")
        again = api_progress.get_profile("account-a")
        untouched = api_progress.get_profile("account-b")
        self.assertEqual(again["progress"]["xp"], 30)
        self.assertTrue(next(item for item in again["missions"] if item["id"] == "tree")["completed"])
        self.assertFalse(next(item for item in untouched["missions"] if item["id"] == "tree")["completed"])

    def test_mission_reward_is_idempotent(self):
        api_progress.complete_mission("account-a", "chat")
        api_progress.complete_mission("account-a", "chat")
        result = api_progress.get_profile("account-a")
        self.assertEqual(result["progress"]["xp"], 50)
        self.assertEqual(result["progress"]["happiness"], 54)

    def test_admin_progress_override_persists_and_is_account_scoped(self):
        result = api_progress.admin_set_progress("admin-a", level=25, xp=400)
        self.assertEqual(result["progress"]["level"], 25)
        self.assertEqual(result["progress"]["xp"], 400)
        self.assertEqual(result["progress"]["xp_required"], 7000)
        untouched = api_progress.get_profile("account-b")
        self.assertEqual(untouched["progress"]["level"], 1)
        self.assertEqual(untouched["progress"]["xp"], 0)

    def test_admin_progress_rejects_invalid_values(self):
        with self.assertRaises(ValueError):
            api_progress.admin_set_progress("admin-a", level=0, xp=0)
        with self.assertRaises(ValueError):
            api_progress.admin_set_progress("admin-a", level=2, xp=1500)

    def test_unknown_mission_is_rejected(self):
        with self.assertRaises(KeyError):
            api_progress.complete_mission("account-a", "not-a-mission")

    def test_feedback_is_saved_without_message_content(self):
        api_progress.record_feedback("account-a", True)
        with api_progress._connection() as connection:
            rows = connection.execute("SELECT user_id,useful FROM api_feedback").fetchall()
        self.assertEqual([(row["user_id"], row["useful"]) for row in rows], [("account-a", 1)])


if __name__ == "__main__":
    unittest.main()
