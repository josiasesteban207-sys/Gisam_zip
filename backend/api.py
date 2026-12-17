"""API móvil de GISAM.

Expone el backend de chat y la integración con visión para Flutter con una
implementación mínima y estable que no depende de módulos inexistentes.
"""
from __future__ import annotations

import base64
import binascii
import importlib.util
import json
import time
import hmac
import os
import re
import sqlite3
import threading
from collections import OrderedDict
from typing import Any

from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.responses import StreamingResponse
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field, field_validator

from config import FACE_EMOTION_MODEL_PATH, GEMINI_MODEL
from gemini_chat import GisamChat
from chat_history_store import (
    create_conversation,
    list_conversations,
    get_conversation,
    conversation_exists,
    get_recent_context,
    append_turn,
    delete_conversation,
)
from account_auth import (
    get_account,
    get_account_public_uuid,
    get_account_id_by_public_uuid,
    get_firebase_uid,
    login_account,
    login_with_google,
    login_with_firebase,
    verify_legacy_password_for_migration,
    register_account,
    list_accounts,
    update_account_role,
    delete_account,
)
from api_auth import authenticated_uid, require_owner, require_admin
from vision import AnalizadorRostro
from services.qr_invites import create_invite, consume_invite
from services import diary_store
from services.api_progress import record_feedback
from services.supabase_gisam_store import (
    add_friend as persist_friend,
    friends as get_persisted_friends,
    complete_mission as persist_mission,
    get_profile as load_persistent_profile,
    admin_set_progress,
    get_economy as load_economy,
    import_legacy_economy,
    apply_economy_action,
    admin_grant_coins,
    admin_set_free_purchases,
)

APP_VERSION = "0.2.3"
_VISION_STATUS: str | None = None

# Temporal smoothing is isolated by authenticated user AND camera session.
# A shared global analyzer would mix frames from different accounts.
_VISION_ANALYZERS: OrderedDict[tuple[str, str], AnalizadorRostro] = OrderedDict()
_VISION_LOCKS: dict[tuple[str, str], threading.RLock] = {}
_VISION_REGISTRY_LOCK = threading.RLock()
_VISION_CACHE_LIMIT = 128


def _get_vision_analyzer(
    user_id: str, session_id: str
) -> tuple[AnalizadorRostro, threading.RLock]:
    key = (user_id, session_id)
    with _VISION_REGISTRY_LOCK:
        analyzer = _VISION_ANALYZERS.get(key)
        if analyzer is None:
            analyzer = AnalizadorRostro(historial=3)
            _VISION_ANALYZERS[key] = analyzer
            _VISION_LOCKS[key] = threading.RLock()
        _VISION_ANALYZERS.move_to_end(key)

        while len(_VISION_ANALYZERS) > _VISION_CACHE_LIMIT:
            evicted = False
            for candidate in list(_VISION_ANALYZERS.keys()):
                if candidate == key:
                    continue
                candidate_lock = _VISION_LOCKS[candidate]
                if candidate_lock.acquire(blocking=False):
                    candidate_lock.release()
                    _VISION_ANALYZERS.pop(candidate, None)
                    _VISION_LOCKS.pop(candidate, None)
                    evicted = True
                    break
            if not evicted:
                break
        return analyzer, _VISION_LOCKS[key]

app = FastAPI(title="GISAM API", version=APP_VERSION)
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        origin.strip()
        for origin in os.getenv(
            "GISAM_ALLOWED_ORIGINS",
            "http://localhost:5000,http://127.0.0.1:5000,http://10.0.2.2:5000",
        ).split(",")
        if origin.strip()
    ],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Keep one Gemini conversation per authenticated account. A single global
# chat object would mix private context between different GISAM users.
_CHAT_SERVICES: OrderedDict[str, GisamChat] = OrderedDict()
_CHAT_LOCKS: dict[str, threading.RLock] = {}
_CHAT_REGISTRY_LOCK = threading.RLock()
_CHAT_CACHE_LIMIT = 64

HISTORY: dict[str, list[dict[str, str]]] = {}
_HISTORY_LIMIT = 100


def _get_chat_service(user_id: str) -> tuple[GisamChat, threading.RLock]:
    with _CHAT_REGISTRY_LOCK:
        service = _CHAT_SERVICES.get(user_id)
        if service is None:
            service = GisamChat()
            _CHAT_SERVICES[user_id] = service
            _CHAT_LOCKS[user_id] = threading.RLock()
        _CHAT_SERVICES.move_to_end(user_id)
        while len(_CHAT_SERVICES) > _CHAT_CACHE_LIMIT:
            expired_user = None
            for candidate in _CHAT_SERVICES:
                if candidate == user_id:
                    continue
                candidate_lock = _CHAT_LOCKS[candidate]
                if candidate_lock.acquire(blocking=False):
                    candidate_lock.release()
                    expired_user = candidate
                    break
            if expired_user is None:
                break  # Temporary overflow is safer than evicting an active session.
            _CHAT_SERVICES.pop(expired_user, None)
            _CHAT_LOCKS.pop(expired_user, None)
            HISTORY.pop(expired_user, None)
        return service, _CHAT_LOCKS[user_id]


class ChatRequest(BaseModel):
    user_id: str = Field(default="usuario_demo", min_length=1, max_length=128)
    message: str = Field(min_length=1, max_length=8000)
    emotion: str | None = Field(default=None, max_length=24)
    emotion_confidence: float = Field(default=0.0, ge=0.0, le=1.0)
    conversation_id: str | None = Field(default=None, max_length=64)


class ChatConversationRequest(BaseModel):
    title: str = Field(default="Nueva conversación", min_length=1, max_length=100)


class FeedbackRequest(BaseModel):
    user_id: str = Field(default="usuario_demo", min_length=1, max_length=128)
    useful: bool


class MissionRequest(BaseModel):
    user_id: str = Field(default="usuario_demo", min_length=1, max_length=128)
    mission_id: str = Field(min_length=1, max_length=64)


class FriendLinkRequest(BaseModel):
    user_id: str = Field(min_length=1, max_length=128)
    friend_id: str = Field(min_length=1, max_length=128)


class EmotionRequest(BaseModel):
    session_id: str = Field(min_length=8, max_length=80)
    image_base64: str | None = Field(default=None, max_length=11_200_000)



class DiaryKeyringRequest(BaseModel):
    wrapped_key: str = Field(min_length=40, max_length=512)
    wrap_nonce: str = Field(min_length=12, max_length=128)
    kdf_salt: str = Field(min_length=16, max_length=128)
    kdf_iterations: int = Field(ge=100000, le=2000000)
    key_version: int = Field(default=1, ge=1, le=1)


class DiaryEntryRequest(BaseModel):
    id: str = Field(pattern=r"^[0-9a-fA-F-]{36}$")
    ciphertext: str = Field(min_length=24, max_length=100000)
    nonce: str = Field(min_length=12, max_length=128)
    key_version: int = Field(default=1, ge=1, le=1)


class AcceptFriendInviteRequest(BaseModel):
    token: str = Field(min_length=10, max_length=2048)


class RegisterRequest(BaseModel):
    display_name: str = Field(min_length=1, max_length=80)
    email: str = Field(min_length=3, max_length=320)
    password: str = Field(min_length=8, max_length=128)

    @field_validator("display_name")
    @classmethod
    def normalize_display_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("El nombre es obligatorio")
        return value

    @field_validator("email")
    @classmethod
    def normalize_email(cls, value: str) -> str:
        value = value.strip().lower()
        if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", value):
            raise ValueError("Ingresa un correo válido")
        return value


class RoleUpdateRequest(BaseModel):
    role: str = Field(pattern=r"^(administrador|usuario_regular)$")


class AdminProgressRequest(BaseModel):
    level: int = Field(ge=1, le=10000)
    xp: int = Field(ge=0, le=1000000000)


class LegacyEconomyImportRequest(BaseModel):
    coins: int = Field(default=0, ge=0, le=1000000000)
    login_streak: int = Field(default=0, ge=0, le=1000000)
    pet_hunger: int = Field(default=70, ge=0, le=100)
    pet_affection: int = Field(default=70, ge=0, le=100)
    last_daily_claim: str | None = Field(default=None, max_length=10)
    owned_backgrounds: list[str] = Field(default_factory=list, max_length=16)
    owned_pets: list[str] = Field(default_factory=list, max_length=16)
    active_background: str | None = Field(default=None, max_length=160)
    active_pet: str | None = Field(default=None, max_length=32)


class EconomyActionRequest(BaseModel):
    action: str = Field(min_length=1, max_length=32)
    payload: dict[str, Any] = Field(default_factory=dict)


class AdminCoinGrantRequest(BaseModel):
    amount: int = Field(ge=1, le=1000000000)


class AdminFreePurchasesRequest(BaseModel):
    enabled: bool


class LoginRequest(BaseModel):
    email: str = Field(min_length=3, max_length=320)
    password: str = Field(min_length=1, max_length=128)

    @field_validator("email")
    @classmethod
    def normalize_email(cls, value: str) -> str:
        value = value.strip().lower()
        if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", value):
            raise ValueError("Ingresa un correo válido")
        return value


class GoogleLoginRequest(BaseModel):
    id_token: str = Field(min_length=1, max_length=8192)


class FirebaseLoginRequest(BaseModel):
    id_token: str = Field(min_length=1, max_length=8192)
    display_name: str | None = Field(default=None, max_length=80)
    legacy_password: str | None = Field(default=None, max_length=128)


def _analyze_image_for_user(
    user_id: str,
    session_id: str,
    image_base64: str | None = Field(default=None, max_length=11_200_000),
) -> dict[str, Any]:
    """Analyze one explicitly submitted camera frame without storing it."""
    if not image_base64:
        return {
            "emotion": "neutral",
            "confidence": 0.0,
            "valid": False,
            "face_detected": False,
            "source": "no_image",
        }

    # Accept either raw base64 or a data URL from a client.
    encoded = image_base64.split(",", 1)[-1].strip()
    if len(encoded) > 11_200_000:
        raise HTTPException(status_code=413, detail="La imagen supera el tamaño permitido.")

    try:
        raw = base64.b64decode(encoded, validate=True)
    except (binascii.Error, ValueError):
        raise HTTPException(status_code=400, detail="La imagen enviada no es válida.")

    if not raw or len(raw) > 8 * 1024 * 1024:
        raise HTTPException(status_code=413, detail="La imagen está vacía o supera 8 MB.")

    try:
        import cv2
        import numpy as np
        frame = cv2.imdecode(np.frombuffer(raw, dtype=np.uint8), cv2.IMREAD_COLOR)
        if frame is None:
            raise ValueError("Formato de imagen no compatible.")
        analyzer, analyzer_lock = _get_vision_analyzer(user_id, session_id)
        with analyzer_lock:
            result = analyzer.analizar(frame)
    except HTTPException:
        raise
    except Exception:
        # Keep camera failures non-fatal to the text-chat experience.
        return {
            "emotion": "neutral",
            "confidence": 0.0,
            "valid": False,
            "face_detected": False,
            "source": "vision_unavailable",
        }

    return {
        "emotion": str(result.get("emocion", "neutral")),
        "confidence": float(result.get("confianza", 0.0)),
        "valid": bool(result.get("valida", False)),
        "face_detected": bool(result.get("rostro_detectado", False)),
        "source": str(result.get("fuente", "unknown")),
    }


@app.post("/auth/register")
def register(request: RegisterRequest) -> dict[str, Any]:
    return register_account(
        email=request.email,
        password=request.password,
        display_name=request.display_name,
    )


@app.post("/auth/login")
def login(request: LoginRequest) -> dict[str, Any]:
    return login_account(email=request.email, password=request.password)


@app.post("/auth/google")
def google_login(request: GoogleLoginRequest) -> dict[str, Any]:
    return login_with_google(
        id_token=request.id_token,
        client_id=os.getenv("GISAM_GOOGLE_CLIENT_ID", "").strip(),
    )


@app.post("/auth/legacy/verify")
def verify_legacy_login(request: LoginRequest) -> dict[str, bool]:
    """Prove legacy account ownership before creating its Firebase identity."""
    verify_legacy_password_for_migration(request.email, request.password)
    return {"verified": True}


@app.post("/auth/firebase/session")
def firebase_session(request: FirebaseLoginRequest) -> dict[str, Any]:
    """Verify Firebase Auth and issue the existing GISAM API session."""
    return login_with_firebase(
        id_token=request.id_token,
        display_name=request.display_name,
        legacy_password=request.legacy_password,
    )


@app.get("/admin/users")
def admin_users(_: str = Depends(require_admin)) -> dict[str, Any]:
    return {"users": list_accounts()}


@app.patch("/admin/users/{user_id}/role")
def admin_update_role(
    user_id: str,
    request: RoleUpdateRequest,
    admin_id: str = Depends(require_admin),
) -> dict[str, Any]:
    # An administrator cannot remove their own access from the active session.
    if user_id == admin_id and request.role != "administrador":
        raise HTTPException(
            status_code=409,
            detail="No puedes quitarte tus propios permisos de administrador.",
        )
    return {"user": update_account_role(user_id, request.role)}


@app.delete("/admin/users/{user_id}")
def admin_delete_user(
    user_id: str,
    admin_id: str = Depends(require_admin),
) -> dict[str, Any]:
    if user_id == admin_id:
        raise HTTPException(
            status_code=409,
            detail="No puedes eliminar tu propia cuenta administradora.",
        )
    return delete_account(user_id)


@app.patch("/admin/me/progress")
def admin_set_own_progress(
    request: AdminProgressRequest,
    admin_id: str = Depends(require_admin),
) -> dict[str, Any]:
    try:
        return admin_set_progress(admin_id, request.level, request.xp)
    except ValueError as error:
        raise HTTPException(status_code=422, detail=str(error)) from error
    except LookupError as error:
        raise HTTPException(status_code=404, detail=str(error)) from error
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo guardar el progreso administrativo en Supabase",
        ) from error


@app.get("/economy")
def economy_profile(
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        state = load_economy(authenticated_user)
        return {"exists": state is not None, "economy": state}
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo recuperar la economía.") from error


@app.post("/economy/legacy-import")
def economy_legacy_import(
    request: LegacyEconomyImportRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        state = import_legacy_economy(authenticated_user, request.model_dump())
        return {"exists": True, "economy": state}
    except HTTPException:
        raise
    except LookupError as error:
        raise HTTPException(status_code=404, detail=str(error)) from error
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo migrar la economía anterior.") from error


@app.post("/economy/action")
def economy_action(
    request: EconomyActionRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        return apply_economy_action(authenticated_user, request.action, request.payload)
    except ValueError as error:
        raise HTTPException(status_code=422, detail=str(error)) from error
    except LookupError as error:
        raise HTTPException(status_code=404, detail=str(error)) from error
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(status_code=409, detail="No se pudo completar la acción del jardín.") from error


@app.post("/admin/economy/grant")
def admin_economy_grant(
    request: AdminCoinGrantRequest,
    admin_id: str = Depends(require_admin),
) -> dict[str, Any]:
    try:
        return {"economy": admin_grant_coins(admin_id, request.amount)}
    except ValueError as error:
        raise HTTPException(status_code=422, detail=str(error)) from error
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudieron añadir las monedas.") from error


@app.patch("/admin/economy/free-purchases")
def admin_economy_free_purchases(
    request: AdminFreePurchasesRequest,
    admin_id: str = Depends(require_admin),
) -> dict[str, Any]:
    try:
        return {"economy": admin_set_free_purchases(admin_id, request.enabled)}
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo actualizar el modo de compras.") from error


@app.get("/health")
def health() -> dict[str, Any]:
    global _VISION_STATUS
    if _VISION_STATUS is None:
        try:
            AnalizadorRostro()._cargar_modelo()
            _VISION_STATUS = "ready"
        except Exception:
            _VISION_STATUS = "unavailable"
    return {
        "ok": True,
        "gisam": APP_VERSION,
        "llm_disponible": bool(os.getenv("GEMINI_API_KEY", "").strip()),
        "llm": {"model": GEMINI_MODEL},
        "vision": _VISION_STATUS,
    }

@app.get("/profile/{user_id}")
def profile(
    user_id: str,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    require_owner(user_id, authenticated_user)
    try:
        return load_persistent_profile(authenticated_user)
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo recuperar el progreso guardado en Supabase",
        ) from error


@app.post("/missions/complete")
def complete_mission(
    request: MissionRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    require_owner(request.user_id, authenticated_user)
    try:
        return persist_mission(authenticated_user, request.mission_id)
    except KeyError as error:
        raise HTTPException(status_code=404, detail="Mission not found") from error
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo guardar el progreso en Supabase",
        ) from error


@app.get("/chat/conversations")
def chat_conversations(
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        return {"items": list_conversations(authenticated_user)}
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo cargar el historial de chats.") from error


@app.post("/chat/conversations", status_code=201)
def create_chat_conversation(
    request: ChatConversationRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        return {"conversation": create_conversation(authenticated_user, request.title)}
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo crear una conversación.") from error


@app.get("/chat/conversations/{conversation_id}")
def read_chat_conversation(
    conversation_id: str,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        conversation = get_conversation(authenticated_user, conversation_id)
        if conversation is None:
            raise HTTPException(status_code=404, detail="La conversación no existe.")
        return {"conversation": conversation}
    except ValueError as error:
        raise HTTPException(status_code=422, detail=str(error)) from error
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo abrir la conversación.") from error


@app.delete("/chat/conversations/{conversation_id}")
def remove_chat_conversation(
    conversation_id: str,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, bool]:
    try:
        deleted = delete_conversation(authenticated_user, conversation_id)
        if not deleted:
            raise HTTPException(status_code=404, detail="La conversación no existe.")
        return {"deleted": True}
    except ValueError as error:
        raise HTTPException(status_code=422, detail=str(error)) from error
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo eliminar la conversación.") from error


@app.post("/chat")
def chat(
    request: ChatRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    text = request.message.strip()
    if not text:
        raise HTTPException(status_code=400, detail="Mensaje vacío")

    allowed_emotions = {"enojo", "ansiedad", "felicidad", "tristeza", "neutral"}
    supplied_emotion = request.emotion if request.emotion in allowed_emotions else None
    emotion = (
        supplied_emotion
        if supplied_emotion is not None and request.emotion_confidence >= 0.65
        else "neutral"
    )
    try:
        conversation_id = request.conversation_id
        if conversation_id:
            if not conversation_exists(authenticated_user, conversation_id):
                raise HTTPException(status_code=404, detail="La conversación no existe.")
            context = get_recent_context(authenticated_user, conversation_id, limit=10)
        else:
            conversation = create_conversation(authenticated_user)
            conversation_id = conversation["id"]
            context = []

        active_chat, chat_lock = _get_chat_service(authenticated_user)
        with chat_lock:
            # A fresh Gemini session plus the saved transcript prevents context
            # from leaking between separate conversations or accounts.
            if hasattr(active_chat, "new_chat"):
                active_chat.new_chat()
            response = active_chat.responder(
                text,
                emotion=emotion if emotion != "neutral" else None,
                confidence=request.emotion_confidence,
                context=context,
            )
            append_turn(authenticated_user, conversation_id, text, response)
            history_rows = HISTORY.setdefault(authenticated_user, [])
            history_rows.append({"message": text, "emotion": emotion, "response": response})
            del history_rows[:-_HISTORY_LIMIT]
    except HTTPException:
        raise
    except ValueError as error:
        raise HTTPException(status_code=503, detail=str(error)) from error
    except LookupError as error:
        raise HTTPException(status_code=404, detail=str(error)) from error
    except Exception as error:
        raise HTTPException(
            status_code=502,
            detail="GISAM no pudo generar o guardar la respuesta. Inténtalo de nuevo.",
        ) from error

    return {
        "response": response,
        "conversation_id": conversation_id,
        "emotion": emotion,
        "emotion_confidence": (
            request.emotion_confidence if emotion != "neutral" else 0.0
        ),
        "response_type": "chat",
        "llm_used": True,
        "llm": {"model": active_chat.model},
        "strategy": "empatía",
    }


@app.post("/chat/stream")
def chat_stream(
    request: ChatRequest,
    authenticated_user: str = Depends(authenticated_uid),
):
    """Stream Gemini deltas as SSE and persist the completed turn in Supabase."""
    text = request.message.strip()
    if not text:
        raise HTTPException(status_code=400, detail="Mensaje vacío")

    allowed_emotions = {"enojo", "ansiedad", "felicidad", "tristeza", "neutral"}
    supplied_emotion = request.emotion if request.emotion in allowed_emotions else None
    emotion = supplied_emotion if supplied_emotion and request.emotion_confidence >= 0.65 else "neutral"
    try:
        conversation_id = request.conversation_id
        if conversation_id:
            if not conversation_exists(authenticated_user, conversation_id):
                raise HTTPException(status_code=404, detail="La conversación no existe.")
            context = get_recent_context(authenticated_user, conversation_id, limit=10)
        else:
            conversation = create_conversation(authenticated_user)
            conversation_id = conversation["id"]
            context = []
        active_chat, chat_lock = _get_chat_service(authenticated_user)
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo preparar la conversación.") from error

    def events():
        started = time.perf_counter()
        first_chunk = None
        answer_parts: list[str] = []
        try:
            with chat_lock:
                active_chat.new_chat()
                for piece in active_chat.responder_stream(
                    text,
                    emotion=emotion if emotion != "neutral" else None,
                    confidence=request.emotion_confidence,
                    context=context,
                ):
                    if first_chunk is None:
                        first_chunk = time.perf_counter()
                    answer_parts.append(piece)
                    yield "data: " + json.dumps({"type": "delta", "text": piece}, ensure_ascii=False) + "\n\n"
                answer = "".join(answer_parts).strip()
                if not answer:
                    raise RuntimeError("Gemini no devolvió texto.")
                append_turn(authenticated_user, conversation_id, text, answer)
                history_rows = HISTORY.setdefault(authenticated_user, [])
                history_rows.append({"message": text, "emotion": emotion, "response": answer})
                del history_rows[:-_HISTORY_LIMIT]
            finished = time.perf_counter()
            yield "data: " + json.dumps({
                "type": "done",
                "conversation_id": conversation_id,
                "emotion": emotion,
                "emotion_confidence": request.emotion_confidence if emotion != "neutral" else 0.0,
                "response_type": "chat",
                "llm_used": True,
                "llm": {"model": active_chat.model},
                "strategy": "empatía",
                "metrics": {
                    "time_to_first_chunk_ms": round((first_chunk - started) * 1000, 1) if first_chunk else None,
                    "total_ms": round((finished - started) * 1000, 1),
                },
            }, ensure_ascii=False) + "\n\n"
        except Exception:
            yield "data: " + json.dumps({"type": "error", "message": "GISAM no pudo completar o guardar la respuesta. Inténtalo de nuevo."}, ensure_ascii=False) + "\n\n"

    return StreamingResponse(
        events(),
        media_type="text/event-stream",
        headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"},
    )


@app.post("/feedback")
def feedback(
    request: FeedbackRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        record_feedback(authenticated_user, request.useful)
    except (sqlite3.Error, OSError) as error:
        raise HTTPException(
            status_code=503,
            detail="Could not save feedback",
        ) from error
    return {"registered": True, "useful": request.useful}


@app.get("/history/{user_id}")
def history(
    user_id: str,
    limit: int = Query(default=20, ge=1, le=_HISTORY_LIMIT),
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    require_owner(user_id, authenticated_user)
    rows = HISTORY.get(authenticated_user, [])[-limit:]
    return {"items": rows}


@app.post("/friends/invite")
def create_friend_invite(
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        firebase_uid = get_firebase_uid(authenticated_user)
        if not firebase_uid:
            raise HTTPException(
                status_code=409,
                detail="Vuelve a iniciar sesión con Firebase para vincular tu identidad antes de generar el QR.",
            )
        public_uuid = get_account_public_uuid(authenticated_user)
        if not public_uuid:
            raise HTTPException(
                status_code=503,
                detail="La cuenta todavía no tiene un UUID público en Supabase.",
            )
        return {
            "token": create_invite(
                public_uuid, firebase_uid, ttl_seconds=300
            ),
            "uuid": public_uuid,
            "expires_in": 300,
            "identity": "gisam_public_uuid+firebase_uid_sha256",
        }
    except RuntimeError as error:
        raise HTTPException(status_code=503, detail=str(error)) from error


@app.post("/friends/invite/accept")
def accept_friend_invite(
    request: AcceptFriendInviteRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        decoded = consume_invite(request.token)
    except RuntimeError as error:
        raise HTTPException(status_code=503, detail=str(error)) from error
    if decoded is None:
        raise HTTPException(status_code=400, detail="El QR es inválido o ha caducado.")
    owner_uuid, _expires_at, signed_uid_hash = decoded
    owner = get_account_id_by_public_uuid(owner_uuid)
    if owner is None:
        raise HTTPException(status_code=404, detail="La cuenta de la invitación ya no existe.")
    if owner == authenticated_user:
        raise HTTPException(status_code=400, detail="No puedes agregarte a ti mismo.")
    current_firebase_uid = get_firebase_uid(owner)
    if not current_firebase_uid:
        raise HTTPException(status_code=409, detail="La identidad Firebase de esta cuenta ya no está vinculada.")
    from services.qr_invites import firebase_uid_fingerprint
    if not hmac.compare_digest(
        signed_uid_hash, firebase_uid_fingerprint(current_firebase_uid)
    ):
        raise HTTPException(status_code=400, detail="El QR ya no corresponde a la identidad actual de esta cuenta.")
    persist_friend(authenticated_user, owner)
    return {"ok": True, "friend_id": owner, "friend_uuid": owner_uuid}


@app.post("/friends/link")
def link_friend(
    request: FriendLinkRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    # The mobile UI accepts the public UUID. Keep legacy internal IDs working
    # for older clients, but never expose Firebase UIDs as friend identifiers.
    friend_id = get_account_id_by_public_uuid(request.friend_id)
    if friend_id is None:
        friend_id = request.friend_id if get_account(request.friend_id) else None
    if friend_id is None:
        raise HTTPException(status_code=404, detail="No existe una cuenta GISAM con ese UUID.")
    if authenticated_user == friend_id:
        raise HTTPException(status_code=400, detail="No puedes agregarte a ti mismo")
    persist_friend(authenticated_user, friend_id)
    return {"ok": True, "friend_id": friend_id}


@app.get("/friends/{user_id}")
def friends(
    user_id: str,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    require_owner(user_id, authenticated_user)
    return {
        "friends": [
            {"id": item["user_id"]}
            for item in get_persisted_friends(authenticated_user)
        ]
    }


@app.post("/vision/emotion")
def vision_emotion(
    request: EmotionRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    result = _analyze_image_for_user(
        authenticated_user, request.session_id, request.image_base64
    )
    if result.get("valid"):
        key = (authenticated_user, request.session_id)
        with _VISION_REGISTRY_LOCK:
            _VISION_ANALYZERS.pop(key, None)
            _VISION_LOCKS.pop(key, None)
    unavailable_sources = {
        "vision_unavailable",
        "no_image",
        "error_inicializacion_o_detector",
        "error_inferencia_onnx_runtime",
    }
    return {**result, "ready": result["source"] not in unavailable_sources}



@app.get("/diary/keyring")
def get_diary_keyring(
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        return {"keyring": diary_store.get_keyring(authenticated_user)}
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo consultar el llavero privado.") from error


@app.post("/diary/keyring", status_code=201)
def create_diary_keyring(
    request: DiaryKeyringRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        if diary_store.get_keyring(authenticated_user) is not None:
            raise HTTPException(status_code=409, detail="El diario ya tiene una llave configurada.")
        keyring = diary_store.create_keyring(authenticated_user, request.model_dump())
        return {"keyring": keyring}
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo configurar el diario cifrado.") from error


@app.put("/diary/keyring")
def update_diary_keyring(
    request: DiaryKeyringRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        keyring = diary_store.update_keyring(authenticated_user, request.model_dump())
        return {"keyring": keyring}
    except LookupError as error:
        raise HTTPException(status_code=404, detail="No existe un llavero configurado.") from error
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo actualizar el llavero privado.") from error


@app.get("/diary/entries")
def list_diary_entries(
    limit: int = Query(default=100, ge=1, le=200),
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        return {"items": diary_store.list_entries(authenticated_user, limit)}
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudieron cargar las entradas cifradas.") from error


@app.post("/diary/entries", status_code=201)
def create_diary_entry(
    request: DiaryEntryRequest,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    try:
        entry = diary_store.create_entry(
            authenticated_user,
            request.id,
            request.ciphertext,
            request.nonce,
        )
        return {"item": entry}
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo guardar la entrada cifrada.") from error


@app.delete("/diary/entries/{entry_id}")
def delete_diary_entry(
    entry_id: str,
    authenticated_user: str = Depends(authenticated_uid),
) -> dict[str, Any]:
    if not re.fullmatch(r"[0-9a-fA-F-]{36}", entry_id):
        raise HTTPException(status_code=422, detail="Identificador de entrada inválido.")
    try:
        deleted = diary_store.delete_entry(authenticated_user, entry_id)
        if not deleted:
            raise HTTPException(status_code=404, detail="La entrada no existe.")
        return {"deleted": True}
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(status_code=503, detail="No se pudo eliminar la entrada cifrada.") from error


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(
        "api:app",
        host=os.getenv("GISAM_HOST", "0.0.0.0"),
        port=int(os.getenv("GISAM_PORT", "8000")),
        reload=False,
    )
