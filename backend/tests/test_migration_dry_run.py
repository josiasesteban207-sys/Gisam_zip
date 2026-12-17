import sqlite3
import tempfile
import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from scripts.dry_run_gisam_migration import run


class MigrationDryRunTests(unittest.TestCase):
    def test_counts_orphans_and_does_not_mutate_source(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "fixture.db"
            conn = sqlite3.connect(path)
            conn.executescript("""
                CREATE TABLE accounts(id TEXT, email TEXT);
                CREATE TABLE google_identities(subject TEXT, account_id TEXT);
                CREATE TABLE profiles(user_id TEXT);
                CREATE TABLE tree_state(user_id TEXT);
                CREATE TABLE missions(id INTEGER, user_id TEXT);
                CREATE TABLE friendships(user_id TEXT, friend_id TEXT);
                CREATE TABLE api_progress(user_id TEXT);
                CREATE TABLE api_missions(user_id TEXT, mission_key TEXT);
                CREATE TABLE api_feedback(user_id TEXT, useful INTEGER);
                INSERT INTO accounts VALUES ('legacy-1', 'a@example.test');
                INSERT INTO accounts VALUES ('legacy-2', 'b@example.test');
                INSERT INTO profiles VALUES ('legacy-1');
                INSERT INTO tree_state VALUES ('missing');
                INSERT INTO missions VALUES (1, 'legacy-1');
                INSERT INTO friendships VALUES ('legacy-1', 'missing');
                INSERT INTO google_identities VALUES ('subject', 'legacy-2');
                INSERT INTO api_progress VALUES ('account-a');
                INSERT INTO api_missions VALUES ('account-a', 'chat');
            """)
            conn.commit()
            conn.close()
            before = path.read_bytes()
            report = run(path)
            self.assertEqual(path.read_bytes(), before)
            self.assertEqual(report["source_counts"]["accounts"], 2)
            self.assertEqual(report["source_counts"]["missions"], 1)
            self.assertEqual(report["integrity_checks"]["accounts_without_profile"], 1)
            self.assertEqual(report["integrity_checks"]["tree_without_account"], 1)
            self.assertEqual(report["integrity_checks"]["friendships_with_missing_account"], 1)
            self.assertFalse(report["passwords_or_hashes_read_or_migrated"])
            self.assertFalse(report["supabase_target_checked_or_written"])
            self.assertEqual(report["runtime_local_counts_not_in_legacy_migration"]["api_progress"], 1)
            self.assertEqual(report["runtime_local_counts_not_in_legacy_migration"]["api_missions"], 1)


if __name__ == "__main__":
    unittest.main()
