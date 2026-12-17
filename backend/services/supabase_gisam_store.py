"""Supabase-backed GISAM progress and garden economy.

All writes are performed by the trusted API service using the server-only
Supabase key. Mobile clients never receive direct write access to these tables.
"""
from __future__ import annotations

from datetime import date
import re
from typing import Any

from account_auth import get_account, supabase_client

SCHEMA = "gisam"
DEFAULT_BACKGROUND = "assets/themes/theme 1.jpg"

MISSION_CATALOG = (
    ("chat", "Hablar con GISAM", 50),
    ("tree", "Cuidar el arbol", 30),
    ("activity", "Completar una actividad", 40),
    ("music", "Completar una pausa musical", 20),
    ("breathing", "Respirar conscientemente", 25),
    ("diary", "Escribir en tu diario", 25),
    ("gratitude", "Practicar la gratitud", 25),
)

BACKGROUND_PRICES = {
    "assets/themes/theme 1.jpg": 0,
    "assets/themes/theme 2.jpg": 80,
    "assets/themes/theme 3.jpg": 100,
    "assets/themes/theme 4.jpg": 120,
    "assets/themes/theme 5.jpg": 150,
    "assets/themes/theme 6.jpg": 180,
    "assets/themes/Theme 7.jpg": 220,
    "assets/themes/Theme 8.jpg": 250,
}
PET_PRICES = {"cat": 0, "bunny": 35, "bird": 50, "dog": 45, "dragon": 90, "snake": 60}


def _table(name: str):
    return supabase_client.schema(SCHEMA).table(name)


def _ensure_profile(user_id: str) -> None:
    account = get_account(user_id)
    if account is None:
        raise LookupError("Cuenta GISAM no encontrada.")
    _table("profiles").upsert(
        {"user_id": user_id, "display_name": account["display_name"]},
        on_conflict="user_id",
    ).execute()
    _table("tree_state").upsert(
        {
            "user_id": user_id,
            "level": 1,
            "xp": 0,
            "xp_required": 1000,
            "water": 50,
            "health": 50,
            "happiness": 50,
        },
        on_conflict="user_id",
        ignore_duplicates=True,
    ).execute()
    _table("missions").upsert(
        [
            {
                "user_id": user_id,
                "mission_key": key,
                "title": title,
                "xp_reward": reward,
                "completed": False,
            }
            for key, title, reward in MISSION_CATALOG
        ],
        on_conflict="user_id,mission_key",
        ignore_duplicates=True,
    ).execute()


def get_profile(user_id: str) -> dict[str, Any]:
    _ensure_profile(user_id)
    progress_result = (
        _table("tree_state")
        .select("level,xp,xp_required,water,health,happiness")
        .eq("user_id", user_id)
        .limit(1)
        .execute()
    )
    if not progress_result.data:
        raise RuntimeError("No se pudo recuperar el estado del árbol.")
    mission_result = (
        _table("missions")
        .select("mission_key,title,xp_reward,completed")
        .eq("user_id", user_id)
        .order("id")
        .execute()
    )
    mission_states = {
        row["mission_key"]: row
        for row in (mission_result.data or [])
        if row.get("mission_key")
    }
    return {
        "user_id": user_id,
        "progress": progress_result.data[0],
        "missions": [
            {
                "id": key,
                "title": title,
                "xp": reward,
                "completed": bool(mission_states.get(key, {}).get("completed", False)),
            }
            for key, title, reward in MISSION_CATALOG
        ],
    }


def complete_mission(user_id: str, mission_key: str) -> dict[str, Any]:
    catalog = {key: (title, reward) for key, title, reward in MISSION_CATALOG}
    if mission_key not in catalog:
        raise KeyError(mission_key)
    _ensure_profile(user_id)
    title, reward = catalog[mission_key]
    supabase_client.schema(SCHEMA).rpc(
        "complete_mission_atomic",
        {
            "p_user_id": user_id,
            "p_mission_key": mission_key,
            "p_title": title,
            "p_xp_reward": reward,
        },
    ).execute()
    return get_profile(user_id)


def admin_set_progress(user_id: str, level: int, xp: int) -> dict[str, Any]:
    if not 1 <= level <= 10000 or not 0 <= xp <= 1_000_000_000:
        raise ValueError("Los valores de progreso están fuera del rango permitido.")
    required = 1000 + (level - 1) * 250
    if xp >= required:
        raise ValueError("Los XP deben ser menores que el requisito del nivel.")
    _ensure_profile(user_id)
    result = (
        _table("tree_state")
        .update({"level": level, "xp": xp, "xp_required": required})
        .eq("user_id", user_id)
        .execute()
    )
    if not result.data:
        raise RuntimeError("No se pudo guardar el progreso administrativo.")
    return get_profile(user_id)


def _economy_row(user_id: str) -> dict[str, Any] | None:
    result = (
        _table("garden_economy")
        .select("*")
        .eq("user_id", user_id)
        .limit(1)
        .execute()
    )
    return result.data[0] if result.data else None


def _public_economy(row: dict[str, Any], *, is_admin: bool) -> dict[str, Any]:
    return {
        "coins": int(row.get("coins") or 0),
        "login_streak": int(row.get("login_streak") or 0),
        "pet_hunger": int(row.get("pet_hunger") or 70),
        "pet_affection": int(row.get("pet_affection") or 70),
        "last_daily_claim": row.get("last_daily_claim"),
        "owned_backgrounds": row.get("owned_backgrounds") or [DEFAULT_BACKGROUND],
        "owned_pets": row.get("owned_pets") or [],
        "active_background": row.get("active_background") or DEFAULT_BACKGROUND,
        "active_pet": row.get("active_pet"),
        "admin_free_purchases": bool(row.get("admin_free_purchases")) if is_admin else False,
    }


def get_economy(user_id: str) -> dict[str, Any] | None:
    row = _economy_row(user_id)
    if row is None:
        return None
    account = get_account(user_id)
    return _public_economy(row, is_admin=bool(account and account.get("role") == "administrador"))


def _ensure_economy(user_id: str) -> dict[str, Any]:
    row = _economy_row(user_id)
    if row is not None:
        return row
    account = get_account(user_id)
    if account is None:
        raise LookupError("Cuenta GISAM no encontrada.")
    try:
        _table("garden_economy").insert({"user_id": user_id}).execute()
    except Exception as error:
        if getattr(error, "code", None) not in {"23505", "409"}:
            raise
    row = _economy_row(user_id)
    if row is None:
        raise RuntimeError("No se pudo inicializar la economía del jardín.")
    return row


def import_legacy_economy(user_id: str, payload: dict[str, Any]) -> dict[str, Any]:
    """One-time import of the old device cache. Existing cloud rows always win."""
    existing = _economy_row(user_id)
    if existing is not None:
        account = get_account(user_id)
        return _public_economy(
            existing, is_admin=bool(account and account.get("role") == "administrador")
        )

    def bounded_int(key: str, default: int, minimum: int, maximum: int) -> int:
        try:
            value = int(payload.get(key, default))
        except (TypeError, ValueError):
            value = default
        return max(minimum, min(maximum, value))

    owned_backgrounds = {
        value for value in payload.get("owned_backgrounds", [])
        if isinstance(value, str) and value in BACKGROUND_PRICES
    }
    owned_backgrounds.add(DEFAULT_BACKGROUND)
    owned_pets = {
        value for value in payload.get("owned_pets", [])
        if isinstance(value, str) and value in PET_PRICES
    }
    active_background = payload.get("active_background")
    if active_background not in owned_backgrounds:
        active_background = DEFAULT_BACKGROUND
    active_pet = payload.get("active_pet")
    if active_pet not in owned_pets:
        active_pet = None
    last_claim = payload.get("last_daily_claim")
    if not isinstance(last_claim, str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", last_claim):
        last_claim = None
    else:
        try:
            if date.fromisoformat(last_claim).isoformat() != last_claim:
                last_claim = None
        except ValueError:
            last_claim = None

    row = {
        "user_id": user_id,
        "coins": bounded_int("coins", 0, 0, 1_000_000_000),
        "login_streak": bounded_int("login_streak", 0, 0, 1_000_000),
        "pet_hunger": bounded_int("pet_hunger", 70, 0, 100),
        "pet_affection": bounded_int("pet_affection", 70, 0, 100),
        "last_daily_claim": last_claim,
        "owned_backgrounds": sorted(owned_backgrounds),
        "owned_pets": sorted(owned_pets),
        "active_background": active_background,
        "active_pet": active_pet,
        # Never import this privileged flag from client-controlled preferences.
        "admin_free_purchases": False,
    }
    try:
        _table("garden_economy").insert(row).execute()
    except Exception as error:
        if getattr(error, "code", None) not in {"23505", "409"}:
            raise
    saved = _economy_row(user_id)
    if saved is None:
        raise RuntimeError("No se pudo importar la economía anterior.")
    account = get_account(user_id)
    return _public_economy(saved, is_admin=bool(account and account.get("role") == "administrador"))


def apply_economy_action(
    user_id: str, action: str, payload: dict[str, Any] | None = None
) -> dict[str, Any]:
    allowed = {
        "claim_daily",
        "care",
        "buy_background",
        "adopt_pet",
        "select_background",
        "select_pet",
        "complete_minigame",
    }
    if action not in allowed:
        raise ValueError("Acción de economía no permitida.")
    row = _ensure_economy(user_id)
    account = get_account(user_id)
    is_admin = bool(account and account.get("role") == "administrador")
    if row.get("admin_free_purchases") and not is_admin:
        _table("garden_economy").update({"admin_free_purchases": False}).eq(
            "user_id", user_id
        ).execute()
    result = supabase_client.schema(SCHEMA).rpc(
        "apply_garden_action",
        {
            "p_user_id": user_id,
            "p_action": action,
            "p_payload": payload or {},
        },
    ).execute()
    data = result.data
    if isinstance(data, list):
        data = data[0] if data else None
    if not isinstance(data, dict) or not isinstance(data.get("economy"), dict):
        raise RuntimeError("La base de datos no devolvió el estado actualizado.")
    return {
        "success": bool(data.get("success", True)),
        "reward": int(data.get("reward") or 0),
        "economy": _public_economy(data["economy"], is_admin=is_admin),
    }


def admin_grant_coins(user_id: str, amount: int) -> dict[str, Any]:
    if not 1 <= amount <= 1_000_000_000:
        raise ValueError("La cantidad debe estar entre 1 y 1.000.000.000.")
    _ensure_economy(user_id)
    result = supabase_client.schema(SCHEMA).rpc(
        "grant_admin_garden_coins",
        {"p_user_id": user_id, "p_amount": amount},
    ).execute()
    data = result.data
    if isinstance(data, list):
        data = data[0] if data else None
    if not isinstance(data, dict):
        raise RuntimeError("No se pudo aplicar el saldo administrativo.")
    return _public_economy(data, is_admin=True)


def admin_set_free_purchases(user_id: str, enabled: bool) -> dict[str, Any]:
    _ensure_economy(user_id)
    result = (
        _table("garden_economy")
        .update({"admin_free_purchases": bool(enabled)})
        .eq("user_id", user_id)
        .execute()
    )
    if not result.data:
        raise RuntimeError("No se pudo actualizar el modo de compras gratuitas.")
    return _public_economy(result.data[0], is_admin=True)



def add_friend(user_id: str, friend_id: str) -> bool:
    """Persist a reciprocal friendship in Supabase for two valid GISAM accounts."""
    if not user_id or not friend_id:
        raise ValueError("Se requieren dos cuentas GISAM válidas.")
    if user_id == friend_id:
        return False

    # The friendship rows reference profiles, so ensure both account profiles exist.
    _ensure_profile(user_id)
    _ensure_profile(friend_id)
    _table("friendships").upsert(
        [
            {"user_id": user_id, "friend_id": friend_id, "status": "accepted"},
            {"user_id": friend_id, "friend_id": user_id, "status": "accepted"},
        ],
        on_conflict="user_id,friend_id",
        ignore_duplicates=True,
    ).execute()
    return True


def friends(user_id: str) -> list[dict[str, str]]:
    """Return accepted friend IDs for one account from the canonical store."""
    if not user_id:
        raise ValueError("Se requiere una cuenta GISAM válida.")
    result = (
        _table("friendships")
        .select("friend_id")
        .eq("user_id", user_id)
        .eq("status", "accepted")
        .execute()
    )
    return [
        {"user_id": row["friend_id"]}
        for row in (result.data or [])
        if row.get("friend_id")
    ]
