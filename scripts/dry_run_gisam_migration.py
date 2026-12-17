"""Privacy-preserving, read-only inventory for the GISAM SQLite migration."""
from __future__ import annotations

import argparse
import json
import sqlite3
from pathlib import Path


REQUIRED = {
    "accounts", "google_identities", "profiles", "tree_state",
    "missions", "friendships",
}
OPTIONAL_RUNTIME_TABLES = {"api_progress", "api_missions", "api_feedback"}


def run(db_path: Path) -> dict:
    resolved = db_path.resolve(strict=True)
    uri = resolved.as_uri() + "?mode=ro"
    conn = sqlite3.connect(uri, uri=True)
    conn.execute("PRAGMA query_only=ON")
    try:
        tables = {
            row[0] for row in conn.execute(
                "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'"
            )
        }
        missing = sorted(REQUIRED - tables)
        if missing:
            raise ValueError("Expected GISAM tables are missing: " + ", ".join(missing))
        counts = {
            table: int(conn.execute(f'SELECT COUNT(*) FROM "{table}"').fetchone()[0])
            for table in sorted(REQUIRED)
        }
        runtime_counts = {
            table: int(conn.execute(f'SELECT COUNT(*) FROM "{table}"').fetchone()[0])
            if table in tables else 0
            for table in sorted(OPTIONAL_RUNTIME_TABLES)
        }
        duplicate_email_groups = int(conn.execute(
            "SELECT COUNT(*) FROM (SELECT lower(trim(email)) FROM accounts "
            "GROUP BY lower(trim(email)) HAVING COUNT(*) > 1)"
        ).fetchone()[0])
        checks = {
            "profiles_without_account": int(conn.execute(
                "SELECT COUNT(*) FROM profiles p LEFT JOIN accounts a ON a.id=p.user_id WHERE a.id IS NULL"
            ).fetchone()[0]),
            "accounts_without_profile": int(conn.execute(
                "SELECT COUNT(*) FROM accounts a LEFT JOIN profiles p ON p.user_id=a.id WHERE p.user_id IS NULL"
            ).fetchone()[0]),
            "tree_without_account": int(conn.execute(
                "SELECT COUNT(*) FROM tree_state t LEFT JOIN accounts a ON a.id=t.user_id WHERE a.id IS NULL"
            ).fetchone()[0]),
            "missions_without_account": int(conn.execute(
                "SELECT COUNT(*) FROM missions m LEFT JOIN accounts a ON a.id=m.user_id WHERE a.id IS NULL"
            ).fetchone()[0]),
            "friendships_with_missing_account": int(conn.execute(
                "SELECT COUNT(*) FROM friendships f LEFT JOIN accounts a ON a.id=f.user_id "
                "LEFT JOIN accounts b ON b.id=f.friend_id WHERE a.id IS NULL OR b.id IS NULL"
            ).fetchone()[0]),
            "google_identities_without_account": int(conn.execute(
                "SELECT COUNT(*) FROM google_identities g LEFT JOIN accounts a ON a.id=g.account_id WHERE a.id IS NULL"
            ).fetchone()[0]),
            "duplicate_normalized_email_groups": duplicate_email_groups,
        }
        return {
            "source": "backend/data/gisam_state.db",
            "mode": "read_only_dry_run",
            "source_counts": counts,
            "runtime_local_counts_not_in_legacy_migration": runtime_counts,
            "integrity_checks": checks,
            "source_rows_would_be_migrated": sum(counts.values()),
            "legacy_accounts_requiring_supabase_auth_signup": counts["accounts"],
            "passwords_or_hashes_read_or_migrated": False,
            "sqlite_mutations": 0,
            "device_preferences_included": False,
            "supabase_target_checked_or_written": False,
            "id_uuid_map_created": False,
            "idempotence": "upsert by stable legacy key after verified Auth signup; not run in dry-run",
        }
    finally:
        conn.close()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", type=Path, default=Path(__file__).resolve().parents[1] / "backend/data/gisam_state.db")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    result = run(args.db)
    output = json.dumps(result, indent=2, ensure_ascii=False) + "\n"
    if args.output:
        args.output.write_text(output, encoding="utf-8")
    print(output, end="")


if __name__ == "__main__":
    main()
