"""Short-lived, signed GISAM UUID invitations bound to Firebase Auth."""
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import os
import secrets
import time
import uuid


def _secret() -> bytes:
    value = os.getenv("GISAM_QR_SECRET", os.getenv("GISAM_JWT_SECRET", ""))
    if len(value.encode("utf-8")) < 32:
        raise RuntimeError(
            "Configura GISAM_QR_SECRET con al menos 32 caracteres aleatorios."
        )
    return value.encode("utf-8")


def firebase_uid_fingerprint(firebase_uid: str) -> str:
    if not isinstance(firebase_uid, str) or not firebase_uid.strip():
        raise ValueError("Se necesita un UID de Firebase válido.")
    return hashlib.sha256(firebase_uid.encode("utf-8")).hexdigest()


def _normalize_uuid(public_uuid: str) -> str:
    try:
        return str(uuid.UUID(str(public_uuid)))
    except (ValueError, TypeError, AttributeError) as error:
        raise ValueError("Se necesita un UUID público GISAM válido.") from error


def create_invite(
    public_uuid: str,
    firebase_uid: str,
    ttl_seconds: int = 300,
) -> str:
    """Create an HMAC-protected invite; never embeds email or raw Firebase UID."""
    subject_uuid = _normalize_uuid(public_uuid)
    exp = int(time.time()) + max(30, min(int(ttl_seconds), 3600))
    payload = {
        "v": 3,
        "sub_uuid": subject_uuid,
        "firebase_uid_sha256": firebase_uid_fingerprint(firebase_uid),
        "exp": exp,
        "jti": secrets.token_urlsafe(16),
    }
    raw = json.dumps(payload, separators=(",", ":"), sort_keys=True).encode()
    signature = hmac.new(_secret(), raw, hashlib.sha256).digest()
    return base64.urlsafe_b64encode(raw + signature).decode().rstrip("=")


def consume_invite(token: str) -> tuple[str, int, str] | None:
    """Verify signature, UUID format and expiry; caller re-checks live DB identity."""
    try:
        if not isinstance(token, str) or len(token) > 2048:
            return None
        raw = base64.urlsafe_b64decode(token + "=" * (-len(token) % 4))
        # Reject non-canonical base64url variants with altered unused pad bits.
        canonical = base64.urlsafe_b64encode(raw).decode().rstrip("=")
        if not hmac.compare_digest(canonical, token):
            return None
        digest_size = hashlib.sha256().digest_size
        if len(raw) <= digest_size:
            return None
        payload_bytes = raw[:-digest_size]
        signature = raw[-digest_size:]
        expected = hmac.new(_secret(), payload_bytes, hashlib.sha256).digest()
        if not hmac.compare_digest(signature, expected):
            return None
        payload = json.loads(payload_bytes.decode("utf-8"))
        if payload.get("v") != 3:
            return None
        public_uuid = _normalize_uuid(payload.get("sub_uuid"))
        expires_at = payload.get("exp")
        uid_hash = payload.get("firebase_uid_sha256")
        jti = payload.get("jti")
        if (
            type(expires_at) is not int
            or expires_at <= int(time.time())
            or not isinstance(uid_hash, str)
            or len(uid_hash) != 64
            or not isinstance(jti, str)
            or not jti
        ):
            return None
        return public_uuid, expires_at, uid_hash
    except Exception:
        return None
