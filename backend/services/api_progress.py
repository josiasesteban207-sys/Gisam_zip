"""Legacy SQLite progress helpers and feedback compatibility.

Live profile, mission and progression endpoints now use the Supabase-backed
store. This module remains for feedback compatibility and migration tests.
The caller must supply an account ID obtained from a verified access token.
"""
from __future__ import annotations

import sqlite3
from contextlib import contextmanager
from pathlib import Path
from typing import Any, Iterator

DB_PATH = Path(__file__).resolve().parents[1] / "data" / "gisam_state.db"

MISSION_CATALOG = (
    ("chat", "Hablar con GISAM", 50),
    ("tree", "Cuidar el arbol", 30),
    ("activity", "Completar una actividad", 40),
    ("music", "Completar una pausa musical", 20),
    ("breathing", "Respirar conscientemente", 25),
    ("diary", "Escribir en tu diario", 25),
    ("gratitude", "Practicar la gratitud", 25),
)


def _connect() -> sqlite3.Connection:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    connection = sqlite3.connect(DB_PATH, timeout=15)
    connection.row_factory = sqlite3.Row
    connection.execute("PRAGMA busy_timeout = 15000")
    return connection


@contextmanager
def _connection() -> Iterator[sqlite3.Connection]:
    connection = _connect()
    try:
        yield connection
        connection.commit()
    except Exception:
        connection.rollback()
        raise
    finally:
        connection.close()


def init_progress_db() -> None:
    with _connection() as connection:
        connection.execute("""
            CREATE TABLE IF NOT EXISTS api_progress (
                user_id TEXT PRIMARY KEY,
                level INTEGER NOT NULL DEFAULT 1 CHECK(level >= 1),
                xp INTEGER NOT NULL DEFAULT 0 CHECK(xp >= 0),
                xp_required INTEGER NOT NULL DEFAULT 1000 CHECK(xp_required > 0),
                water INTEGER NOT NULL DEFAULT 50 CHECK(water BETWEEN 0 AND 100),
                health INTEGER NOT NULL DEFAULT 50 CHECK(health BETWEEN 0 AND 100),
                happiness INTEGER NOT NULL DEFAULT 50 CHECK(happiness BETWEEN 0 AND 100),
                updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
            )
        """)
        connection.execute("""
            CREATE TABLE IF NOT EXISTS api_missions (
                user_id TEXT NOT NULL,
                mission_key TEXT NOT NULL,
                completed INTEGER NOT NULL DEFAULT 0 CHECK(completed IN (0, 1)),
                updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
                PRIMARY KEY(user_id, mission_key)
            )
        """)
        connection.execute("""
            CREATE TABLE IF NOT EXISTS api_feedback (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id TEXT NOT NULL,
                useful INTEGER NOT NULL CHECK(useful IN (0, 1)),
                created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
            )
        """)


def _ensure_user(connection: sqlite3.Connection, user_id: str) -> None:
    if not user_id or len(user_id) > 128:
        raise ValueError("Invalid account identifier")
    connection.execute(
        "INSERT OR IGNORE INTO api_progress(user_id) VALUES (?)", (user_id,)
    )
    connection.executemany(
        "INSERT OR IGNORE INTO api_missions(user_id, mission_key) VALUES (?, ?)",
        ((user_id, key) for key, _title, _xp in MISSION_CATALOG),
    )


def get_profile(user_id: str) -> dict[str, Any]:
    init_progress_db()
    with _connection() as connection:
        _ensure_user(connection, user_id)
        progress = connection.execute(
            "SELECT level,xp,xp_required,water,health,happiness "
            "FROM api_progress WHERE user_id=?", (user_id,)
        ).fetchone()
        states = {
            row["mission_key"]: bool(row["completed"])
            for row in connection.execute(
                "SELECT mission_key,completed FROM api_missions WHERE user_id=?",
                (user_id,),
            )
        }
    return {
        "user_id": user_id,
        "progress": dict(progress),
        "missions": [
            {"id": key, "title": title, "xp": reward,
             "completed": states.get(key, False)}
            for key, title, reward in MISSION_CATALOG
        ],
    }


def complete_mission(user_id: str, mission_key: str) -> dict[str, Any]:
    rewards = {key: reward for key, _title, reward in MISSION_CATALOG}
    if mission_key not in rewards:
        raise KeyError(mission_key)
    init_progress_db()
    with _connection() as connection:
        connection.execute("BEGIN IMMEDIATE")
        _ensure_user(connection, user_id)
        cursor = connection.execute(
            "UPDATE api_missions SET completed=1, updated_at=CURRENT_TIMESTAMP "
            "WHERE user_id=? AND mission_key=? AND completed=0",
            (user_id, mission_key),
        )
        if cursor.rowcount:
            row = connection.execute(
                "SELECT level,xp,xp_required,water,health,happiness "
                "FROM api_progress WHERE user_id=?", (user_id,)
            ).fetchone()
            level, xp = row["level"], row["xp"] + rewards[mission_key]
            required = row["xp_required"]
            while xp >= required:
                xp -= required
                level += 1
                required = 1000 + (level - 1) * 250
            water, health, happiness = row["water"], row["health"], row["happiness"]
            if mission_key == "tree":
                water, health = min(100, water + 10), min(100, health + 3)
            elif mission_key == "chat":
                happiness = min(100, happiness + 4)
            elif mission_key == "music":
                happiness = min(100, happiness + 2)
            connection.execute(
                """UPDATE api_progress SET level=?,xp=?,xp_required=?,water=?,
                   health=?,happiness=?,updated_at=CURRENT_TIMESTAMP WHERE user_id=?""",
                (level, xp, required, water, health, happiness, user_id),
            )
    return get_profile(user_id)


def record_feedback(user_id: str, useful: bool) -> None:
    init_progress_db()
    with _connection() as connection:
        connection.execute(
            "INSERT INTO api_feedback(user_id,useful) VALUES (?,?)",
            (user_id, int(useful)),
        )


def admin_set_progress(user_id: str, level: int, xp: int) -> dict[str, Any]:
    """Set a selected account's progress; callers must enforce admin authorization."""
    if not user_id or len(user_id) > 128:
        raise ValueError("Invalid account identifier")
    if not 1 <= level <= 10000 or not 0 <= xp <= 1_000_000_000:
        raise ValueError("Progress values are outside the allowed range")
    required = 1000 + (level - 1) * 250
    if xp >= required:
        raise ValueError("XP must be lower than the requirement for the selected level")
    init_progress_db()
    with _connection() as connection:
        _ensure_user(connection, user_id)
        connection.execute(
            """UPDATE api_progress
               SET level=?, xp=?, xp_required=?, updated_at=CURRENT_TIMESTAMP
               WHERE user_id=?""",
            (level, xp, required, user_id),
        )
    return get_profile(user_id)
