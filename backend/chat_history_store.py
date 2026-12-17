"""Persistent, private GISAM chat history backed by Supabase."""
from __future__ import annotations

from typing import Any
from datetime import datetime, timezone
from uuid import UUID

from account_auth import supabase_client

SCHEMA = "gisam"


def _table(name: str):
    return supabase_client.schema(SCHEMA).table(name)


def _valid_id(value: str) -> str:
    try:
        return str(UUID(str(value)))
    except (ValueError, TypeError, AttributeError) as error:
        raise ValueError("Identificador de conversación inválido.") from error


def create_conversation(user_id: str, title: str = "Nueva conversación") -> dict[str, Any]:
    result = _table("chat_conversations").insert({
        "user_id": user_id,
        "title": (title.strip()[:100] or "Nueva conversación"),
    }).execute()
    if not result.data:
        raise RuntimeError("No se pudo crear la conversación.")
    return result.data[0]


def list_conversations(user_id: str, limit: int = 50) -> list[dict[str, Any]]:
    result = (_table("chat_conversations")
        .select("id,title,created_at,updated_at")
        .eq("user_id", user_id)
        .order("updated_at", desc=True)
        .limit(max(1, min(limit, 100)))
        .execute())
    return result.data or []


def get_conversation(user_id: str, conversation_id: str) -> dict[str, Any] | None:
    conversation_id = _valid_id(conversation_id)
    result = (_table("chat_conversations")
        .select("id,title,created_at,updated_at")
        .eq("user_id", user_id)
        .eq("id", conversation_id)
        .limit(1)
        .execute())
    if not result.data:
        return None
    conversation = result.data[0]
    messages = (_table("chat_messages")
        .select("id,role,content,created_at")
        .eq("user_id", user_id)
        .eq("conversation_id", conversation_id)
        .order("created_at")
        .limit(500)
        .execute())
    return {**conversation, "messages": messages.data or []}


def conversation_exists(user_id: str, conversation_id: str) -> bool:
    """Check ownership without loading the full message history."""
    conversation_id = _valid_id(conversation_id)
    result = (
        _table("chat_conversations")
        .select("id")
        .eq("user_id", user_id)
        .eq("id", conversation_id)
        .limit(1)
        .execute()
    )
    return bool(result.data)


def get_recent_context(
    user_id: str, conversation_id: str, limit: int = 10
) -> list[dict[str, Any]]:
    """Fetch only the newest turns needed for Gemini context."""
    conversation_id = _valid_id(conversation_id)
    result = (
        _table("chat_messages")
        .select("role,content,created_at")
        .eq("user_id", user_id)
        .eq("conversation_id", conversation_id)
        .order("created_at", desc=True)
        .limit(max(2, min(limit, 20)))
        .execute()
    )
    # Gemini expects chronological context, while the database query is newest-first.
    return list(reversed(result.data or []))


def append_turn(
    user_id: str, conversation_id: str, user_message: str, assistant_message: str
) -> None:
    conversation_id = _valid_id(conversation_id)
    # Ownership check is deliberately performed before either write.
    owner = (_table("chat_conversations")
        .select("id,title")
        .eq("id", conversation_id)
        .eq("user_id", user_id)
        .limit(1)
        .execute())
    if not owner.data:
        raise LookupError("La conversación no existe.")
    _table("chat_messages").insert([
        {"conversation_id": conversation_id, "user_id": user_id,
         "role": "user", "content": user_message[:16000]},
        {"conversation_id": conversation_id, "user_id": user_id,
         "role": "assistant", "content": assistant_message[:16000]},
    ]).execute()
    title = owner.data[0].get("title") or "Nueva conversación"
    if title == "Nueva conversación":
        title = user_message.strip().replace("\n", " ")[:72] or title
    _table("chat_conversations").update({
        "title": title,
        "updated_at": datetime.now(timezone.utc).isoformat(),
    }).eq("id", conversation_id).eq("user_id", user_id).execute()


def delete_conversation(user_id: str, conversation_id: str) -> bool:
    conversation_id = _valid_id(conversation_id)
    result = (_table("chat_conversations")
        .delete()
        .eq("id", conversation_id)
        .eq("user_id", user_id)
        .execute())
    return bool(result.data)
