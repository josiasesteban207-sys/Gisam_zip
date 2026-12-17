"""Storage adapter for GISAM's end-to-end encrypted diary.

Only ciphertext and a passphrase-wrapped data key are persisted here.
Plaintext must never be passed to this module.
"""
from __future__ import annotations

from typing import Any
from datetime import datetime, timezone
from account_auth import supabase_client

SCHEMA = "gisam"


def _table(name: str):
    return supabase_client.schema(SCHEMA).table(name)


def get_keyring(user_id: str) -> dict[str, Any] | None:
    result = (
        _table("diary_keyrings")
        .select("wrapped_key,wrap_nonce,kdf_salt,kdf_iterations,key_version,created_at,updated_at")
        .eq("user_id", user_id)
        .limit(1)
        .execute()
    )
    return result.data[0] if result.data else None


def create_keyring(user_id: str, payload: dict[str, Any]) -> dict[str, Any]:
    result = _table("diary_keyrings").insert({
        "user_id": user_id,
        **payload,
    }).execute()
    if not result.data:
        raise RuntimeError("No se pudo crear el llavero cifrado.")
    return result.data[0]


def update_keyring(user_id: str, payload: dict[str, Any]) -> dict[str, Any]:
    result = (
        _table("diary_keyrings")
        .update({**payload, "updated_at": datetime.now(timezone.utc).isoformat()})
        .eq("user_id", user_id)
        .execute()
    )
    if not result.data:
        raise LookupError("No existe un llavero para esta cuenta.")
    return result.data[0]


def list_entries(user_id: str, limit: int = 100) -> list[dict[str, Any]]:
    result = (
        _table("diary_entries")
        .select("id,ciphertext,nonce,key_version,created_at,updated_at")
        .eq("user_id", user_id)
        .order("created_at", desc=True)
        .limit(max(1, min(limit, 200)))
        .execute()
    )
    return result.data or []


def create_entry(user_id: str, entry_id: str, ciphertext: str, nonce: str) -> dict[str, Any]:
    result = _table("diary_entries").insert({
        "id": entry_id,
        "user_id": user_id,
        "ciphertext": ciphertext,
        "nonce": nonce,
        "key_version": 1,
    }).execute()
    if not result.data:
        raise RuntimeError("No se pudo guardar la entrada cifrada.")
    return result.data[0]


def delete_entry(user_id: str, entry_id: str) -> bool:
    result = (
        _table("diary_entries")
        .delete()
        .eq("user_id", user_id)
        .eq("id", entry_id)
        .select("id")
        .execute()
    )
    return bool(result.data)
