
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import os
import secrets
import time
import uuid
from typing import Any

from fastapi import HTTPException
from supabase import Client, create_client

from config import SUPABASE_URL, SUPABASE_KEY


# ============================================================
# CONFIGURACIÓN DE SUPABASE
# ============================================================

supabase_client: Client = create_client(
    SUPABASE_URL,
    SUPABASE_KEY
)

SCHEMA = "gisam"

_TOKEN_LIFETIME_SECONDS = 7 * 24 * 60 * 60

_SCRYPT_N = 1 << 15
_SCRYPT_R = 8
_SCRYPT_P = 1
_SCRYPT_KEY_LENGTH = 32
_SCRYPT_MAX_MEMORY = 64 * 1024 * 1024


# ============================================================
# CONEXIÓN CON LAS TABLAS
# ============================================================

def _table(name: str):
    return supabase_client.schema(SCHEMA).table(name)


def _database_http_error(error: Exception, fallback: str) -> HTTPException:
    code = getattr(error, "code", None)
    message = str(error)
    if code == "PGRST106" or "PGRST106" in message:
        detail = (
            "El esquema gisam no esta expuesto en el Data API de Supabase. "
            "Revisa las politicas RLS y los permisos antes de habilitarlo."
        )
    elif code == "PGRST125" or "PGRST125" in message:
        detail = (
            "SUPABASE_URL debe contener la URL base del proyecto, sin /rest/v1."
        )
    else:
        detail = fallback
    return HTTPException(status_code=503, detail=detail)


def _fetch_account_by_id(account_id: str) -> dict[str, Any] | None:
    result = (
        _table("accounts")
        .select("*")
        .eq("id", account_id)
        .limit(1)
        .execute()
    )

    return result.data[0] if result.data else None


def _fetch_account_by_email(email: str) -> dict[str, Any] | None:
    result = (
        _table("accounts")
        .select("*")
        .eq("email", email.strip().lower())
        .limit(1)
        .execute()
    )

    return result.data[0] if result.data else None


# ============================================================
# CONTRASEÑAS: HASH SCRYPT
# ============================================================

def _b64encode(value: bytes) -> str:
    return (
        base64.urlsafe_b64encode(value)
        .rstrip(b"=")
        .decode("ascii")
    )


def _b64decode(value: str) -> bytes:
    return base64.urlsafe_b64decode(
        value + "=" * (-len(value) % 4)
    )


def _password_hash(password: str) -> str:
    salt = secrets.token_bytes(16)

    digest = hashlib.scrypt(
        password.encode("utf-8"),
        salt=salt,
        n=_SCRYPT_N,
        r=_SCRYPT_R,
        p=_SCRYPT_P,
        dklen=_SCRYPT_KEY_LENGTH,
        maxmem=_SCRYPT_MAX_MEMORY,
    )

    return "scrypt${}${}${}${}${}".format(
        _SCRYPT_N,
        _SCRYPT_R,
        _SCRYPT_P,
        _b64encode(salt),
        _b64encode(digest),
    )


def _verify_password(
    password: str,
    encoded: str | None
) -> bool:

    if not encoded:
        return False

    try:
        scheme, n, r, p, salt, expected = encoded.split("$")

        if (
            scheme != "scrypt"
            or (int(n), int(r), int(p))
            != (_SCRYPT_N, _SCRYPT_R, _SCRYPT_P)
        ):
            return False

        expected_digest = _b64decode(expected)

        actual = hashlib.scrypt(
            password.encode("utf-8"),
            salt=_b64decode(salt),
            n=int(n),
            r=int(r),
            p=int(p),
            dklen=len(expected_digest),
            maxmem=_SCRYPT_MAX_MEMORY,
        )

    except (ValueError, TypeError):
        return False

    return hmac.compare_digest(actual, expected_digest)


# ============================================================
# JWT: GENERACIÓN Y VALIDACIÓN
# ============================================================

def _token_secret() -> bytes:

    secret = os.getenv(
        "GISAM_JWT_SECRET",
        ""
    ).encode("utf-8")

    if len(secret) < 32:
        raise HTTPException(
            status_code=503,
            detail=(
                "Configura GISAM_JWT_SECRET "
                "con al menos 32 caracteres en el servidor"
            ),
        )

    return secret


def _create_access_token(account_id: str) -> str:

    now = int(time.time())

    header = _b64encode(
        json.dumps(
            {
                "alg": "HS256",
                "typ": "JWT"
            },
            separators=(",", ":")
        ).encode("utf-8")
    )

    payload = _b64encode(
        json.dumps(
            {
                "sub": account_id,
                "iat": now,
                "exp": now + _TOKEN_LIFETIME_SECONDS,
            },
            separators=(",", ":")
        ).encode("utf-8")
    )

    unsigned = f"{header}.{payload}"

    signature = hmac.new(
        _token_secret(),
        unsigned.encode("ascii"),
        hashlib.sha256
    ).digest()

    return f"{unsigned}.{_b64encode(signature)}"


def authenticate_access_token(token: str) -> str:

    try:
        header_part, payload_part, signature_part = token.split(".")

        header = json.loads(
            _b64decode(header_part)
        )

        payload = json.loads(
            _b64decode(payload_part)
        )

        if not isinstance(header, dict) or not isinstance(payload, dict):
            raise ValueError("Token incompleto")

        if (
            header.get("alg") != "HS256"
            or header.get("typ") != "JWT"
        ):
            raise ValueError("Algoritmo inválido")

        unsigned = f"{header_part}.{payload_part}"

        expected = hmac.new(
            _token_secret(),
            unsigned.encode("ascii"),
            hashlib.sha256
        ).digest()

        provided_signature = _b64decode(signature_part)
        # Reject alternate base64url spellings with unused non-zero pad bits.
        if _b64encode(provided_signature) != signature_part:
            raise ValueError("Non-canonical signature")
        if not hmac.compare_digest(expected, provided_signature):
            raise ValueError("Invalid signature")

        account_id = payload.get("sub")
        expiration = payload.get("exp")

        if (
            not isinstance(account_id, str)
            or not account_id
            or type(expiration) is not int
            or expiration <= int(time.time())
        ):
            raise ValueError("Token expirado o incompleto")

    except HTTPException:
        raise

    except (ValueError, TypeError, json.JSONDecodeError) as error:
        raise HTTPException(
            status_code=401,
            detail="Token inválido o expirado"
        ) from error

    return account_id


# ============================================================
# FORMATO DE CUENTA Y SESIÓN
# ============================================================

def _public_account(row: dict[str, Any]) -> dict[str, Any]:

    return {
        "id": row["id"],
        "display_name": row["display_name"],
        "email": row["email"],
        "photo_url": row.get("photo_url"),
        # Accounts created before the roles migration remain regular users.
        "role": row.get("role") or "usuario_regular",
    }


def _issue_session(account: dict[str, Any]) -> dict[str, Any]:

    return {
        "access_token": _create_access_token(account["id"]),
        "token_type": "bearer",
        "user": account,
    }


# ============================================================
# REGISTRO CON CORREO Y CONTRASEÑA
# ============================================================

def register_account(
    email: str,
    password: str,
    display_name: str
) -> dict[str, Any]:

    _token_secret()

    email = email.strip().lower()
    display_name = display_name.strip()

    if not email or not display_name:
        raise HTTPException(
            status_code=400,
            detail="El correo y el nombre son obligatorios"
        )

    if len(password) < 8:
        raise HTTPException(
            status_code=400,
            detail="La contraseña debe tener al menos 8 caracteres"
        )

    account_id = secrets.token_urlsafe(24)

    account_data = {
        "id": account_id,
        "email": email,
        "display_name": display_name,
        "password_hash": _password_hash(password),
        "photo_url": None,
        "role": "usuario_regular",
    }

    try:
        result = (
            _table("accounts")
            .insert(account_data)
            .execute()
        )

        if not result.data:
            raise HTTPException(
                status_code=500,
                detail="No se pudo crear la cuenta"
            )

        account = _public_account(result.data[0])

    except HTTPException:
        raise

    except Exception as error:

        if getattr(error, "code", None) == "23505":
            raise HTTPException(
                status_code=409,
                detail="Ya existe una cuenta con ese correo"
            ) from error

        raise _database_http_error(
            error, "Error al registrar la cuenta en Supabase"
        ) from error

    return _issue_session(account)


# ============================================================
# INICIO DE SESIÓN CON CORREO Y CONTRASEÑA
# ============================================================

def login_account(
    email: str,
    password: str
) -> dict[str, Any]:

    _token_secret()

    email = email.strip().lower()

    try:
        row = _fetch_account_by_email(email)

    except Exception as error:
        raise _database_http_error(
            error, "No se pudo consultar la base de datos"
        ) from error

    if row is None or not _verify_password(
        password,
        row.get("password_hash")
    ):
        raise HTTPException(
            status_code=401,
            detail="Correo o contraseña incorrectos"
        )

    account = _public_account(row)

    return _issue_session(account)


# ============================================================
# INICIO DE SESIÓN CON GOOGLE
# ============================================================

def login_with_google(
    id_token: str,
    client_id: str
) -> dict[str, Any]:

    _token_secret()

    if not client_id:
        raise HTTPException(
            status_code=503,
            detail="Configura GISAM_GOOGLE_CLIENT_ID en el servidor"
        )

    try:
        from google.auth.exceptions import GoogleAuthError
        from google.auth.transport import requests
        from google.oauth2 import id_token as google_id_token

        identity = google_id_token.verify_oauth2_token(
            id_token,
            requests.Request(),
            audience=client_id
        )

    except GoogleAuthError as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo contactar el servicio de Google"
        ) from error

    except ValueError as error:
        raise HTTPException(
            status_code=401,
            detail="No se pudo verificar la cuenta de Google"
        ) from error

    subject = identity.get("sub")
    email_claim = identity.get("email")

    if (
        not isinstance(subject, str)
        or not subject
        or not isinstance(email_claim, str)
        or not email_claim.strip()
        or identity.get("email_verified") is not True
    ):
        raise HTTPException(
            status_code=401,
            detail="Google no devolvió un correo verificado"
        )

    email = email_claim.strip().lower()

    try:
        # 1. Buscar identidad de Google existente.

        identity_result = (
            _table("google_identities")
            .select("account_id")
            .eq("subject", subject)
            .limit(1)
            .execute()
        )

        account = None

        if identity_result.data:
            account = _fetch_account_by_id(
                identity_result.data[0]["account_id"]
            )

        # 2. Si no existe, buscar una cuenta por correo.

        if account is None:
            account = _fetch_account_by_email(email)

        # 3. Si no existe, crear una cuenta nueva.

        if account is None:

            account_data = {
                "id": secrets.token_urlsafe(24),
                "email": email,
                "display_name": str(
                    identity.get("name") or "Usuario GISAM"
                )[:80],
                "photo_url": identity.get("picture"),
                "password_hash": None,
                "role": "usuario_regular",
            }

            try:
                inserted = (
                    _table("accounts")
                    .insert(account_data)
                    .execute()
                )

                if not inserted.data:
                    raise HTTPException(
                        status_code=500,
                        detail="No se pudo crear la cuenta de Google"
                    )

                account = inserted.data[0]

            except Exception as error:

                # Puede ocurrir si otra solicitud registró
                # simultáneamente el mismo correo.

                if getattr(error, "code", None) == "23505":
                    account = _fetch_account_by_email(email)

                    if account is None:
                        raise

                else:
                    raise

        # 4. Vincular la identidad de Google.

        existing_identity = (
            _table("google_identities")
            .select("account_id")
            .eq("subject", subject)
            .limit(1)
            .execute()
        )

        if not existing_identity.data:

            try:
                (
                    _table("google_identities")
                    .insert({
                        "subject": subject,
                        "account_id": account["id"],
                    })
                    .execute()
                )

            except Exception as error:

                # Si otra solicitud ya vinculó esta identidad,
                # comprobar que pertenece a la misma cuenta.

                if getattr(error, "code", None) == "23505":
                    check = (
                        _table("google_identities")
                        .select("account_id")
                        .eq("subject", subject)
                        .limit(1)
                        .execute()
                    )

                    if (
                        not check.data
                        or check.data[0]["account_id"] != account["id"]
                    ):
                        raise HTTPException(
                            status_code=409,
                            detail="Esta identidad de Google ya está vinculada"
                        ) from error
                else:
                    raise

    except HTTPException:
        raise

    except Exception as error:
        raise _database_http_error(
            error, "Error al autenticar con Google en Supabase"
        ) from error

    account = _promote_allowlisted_admin(account, email, identity)
    return _issue_session(
        _public_account(account)
    )


# ============================================================
# CONSULTAR CUENTA POR ID
# ============================================================

def get_account(
    account_id: str
) -> dict[str, Any] | None:

    try:
        row = _fetch_account_by_id(account_id)

        if row is None:
            return None

        return _public_account(row)

    except Exception as error:
        raise _database_http_error(
            error, "No se pudo consultar la cuenta en Supabase"
        ) from error

def get_account_public_uuid(account_id: str) -> str | None:
    """Return the stable public UUID for one internal GISAM account."""
    try:
        result = (
            _table("accounts")
            .select("public_uuid")
            .eq("id", account_id)
            .limit(1)
            .execute()
        )
        if not result.data:
            return None
        value = result.data[0].get("public_uuid")
        return str(value) if value else None
    except Exception as error:
        raise _database_http_error(
            error, "No se pudo consultar el UUID público de la cuenta."
        ) from error


def get_account_id_by_public_uuid(public_uuid: str) -> str | None:
    """Resolve a public UUID to its internal GISAM account ID."""
    try:
        public_uuid = str(uuid.UUID(public_uuid))
    except (ValueError, TypeError, AttributeError):
        return None
    try:
        result = (
            _table("accounts")
            .select("id")
            .eq("public_uuid", public_uuid)
            .limit(1)
            .execute()
        )
        if not result.data:
            return None
        return str(result.data[0]["id"])
    except Exception as error:
        raise _database_http_error(
            error, "No se pudo localizar la cuenta por su UUID."
        ) from error


def get_firebase_uid(account_id: str) -> str | None:
    """Return the linked Firebase Auth UID for trusted backend workflows only."""
    try:
        result = (
            _table("accounts")
            .select("firebase_uid")
            .eq("id", account_id)
            .limit(1)
            .execute()
        )
        if not result.data:
            return None
        value = result.data[0].get("firebase_uid")
        return value if isinstance(value, str) and value.strip() else None
    except Exception as error:
        raise _database_http_error(
            error, "No se pudo verificar la identidad vinculada."
        ) from error


def _firebase_admin_app():
    """Initialize Firebase Admin from explicit service credentials or ADC."""
    import firebase_admin
    from firebase_admin import credentials

    try:
        return firebase_admin.get_app()
    except ValueError:
        service_json = os.getenv("FIREBASE_SERVICE_ACCOUNT_JSON", "").strip()
        service_path = os.getenv("FIREBASE_SERVICE_ACCOUNT_PATH", "").strip()
        if service_json:
            try:
                service_info = json.loads(service_json)
            except json.JSONDecodeError as error:
                raise RuntimeError(
                    "FIREBASE_SERVICE_ACCOUNT_JSON no contiene JSON válido."
                ) from error
            credential = credentials.Certificate(service_info)
        elif service_path:
            if not os.path.isfile(service_path):
                raise RuntimeError(
                    "FIREBASE_SERVICE_ACCOUNT_PATH no apunta a un archivo existente."
                )
            credential = credentials.Certificate(service_path)
        else:
            # Supports GOOGLE_APPLICATION_CREDENTIALS and cloud-host ADC.
            credential = credentials.ApplicationDefault()

        return firebase_admin.initialize_app(
            credential,
            {"projectId": _FIREBASE_PROJECT_ID},
        )



def list_accounts() -> list[dict[str, Any]]:
    """Return safe account fields for the protected admin panel."""
    try:
        result = (
            _table("accounts")
            .select("id,display_name,email,photo_url,role")
            .order("display_name")
            .execute()
        )
        return [_public_account(row) for row in (result.data or [])]
    except Exception as error:
        raise _database_http_error(
            error, "No se pudieron consultar los usuarios"
        ) from error


def delete_account(account_id: str) -> dict[str, Any]:
    """Delete a non-current account from Firebase Auth and GISAM storage.

    Firebase deletion is idempotent: if a previous attempt already removed the
    Firebase identity but the database cleanup failed, an administrator can retry.
    """
    try:
        result = (
            _table("accounts")
            .select("id,email,role,firebase_uid")
            .eq("id", account_id)
            .limit(1)
            .execute()
        )
        if not result.data:
            raise HTTPException(status_code=404, detail="Usuario no encontrado")
        target = result.data[0]

        if target.get("role") == "administrador":
            admins = (
                _table("accounts")
                .select("id", count="exact")
                .eq("role", "administrador")
                .execute()
            )
            if (admins.count or 0) <= 1:
                raise HTTPException(
                    status_code=409,
                    detail="GISAM debe conservar al menos un administrador.",
                )

        firebase_uid = target.get("firebase_uid")
        if firebase_uid:
            try:
                from firebase_admin import auth as firebase_auth

                firebase_app = _firebase_admin_app()
                try:
                    firebase_auth.delete_user(firebase_uid, app=firebase_app)
                except firebase_auth.UserNotFoundError:
                    # Safe retry after Firebase succeeded but SQL cleanup failed.
                    pass
            except Exception as error:
                raise HTTPException(
                    status_code=503,
                    detail=(
                        "No se pudo eliminar la identidad Firebase vinculada. "
                        "Configura FIREBASE_SERVICE_ACCOUNT_PATH o "
                        "FIREBASE_SERVICE_ACCOUNT_JSON en el entorno del backend."
                    ),
                ) from error
        # Legacy accounts without firebase_uid have no linked Firebase identity.
        # Never delete by email: that could remove a different person's identity.

        # One database transaction removes all FK-linked records (including
        # diary tables, which intentionally have no account FK) and the profile.
        cleanup = supabase_client.schema(SCHEMA).rpc(
            "delete_account_data", {"p_account_id": account_id}
        ).execute()
        if cleanup.data is not True:
            raise HTTPException(
                status_code=503,
                detail=(
                    "Firebase fue procesado, pero GISAM no confirmó la limpieza "
                    "de los datos. Reintenta la operación para completarla."
                ),
            )
        return {"id": account_id, "email": target.get("email"), "deleted": True}
    except HTTPException:
        raise
    except Exception as error:
        raise _database_http_error(
            error, "No se pudo completar la eliminación de la cuenta en GISAM."
        ) from error


def update_account_role(account_id: str, role: str) -> dict[str, Any]:
    if role not in {"administrador", "usuario_regular"}:
        raise HTTPException(status_code=400, detail="Rol no permitido")
    try:
        # Protect the last administrator from accidental removal.
        if role == "usuario_regular":
            target = (
                _table("accounts")
                .select("id,role")
                .eq("id", account_id)
                .limit(1)
                .execute()
            )
            if target.data and target.data[0].get("role") == "administrador":
                admins = (
                    _table("accounts")
                    .select("id", count="exact")
                    .eq("role", "administrador")
                    .execute()
                )
                if (admins.count or 0) <= 1:
                    raise HTTPException(
                        status_code=409,
                        detail="GISAM debe conservar al menos un administrador.",
                    )
        result = (
            _table("accounts")
            .update({"role": role})
            .eq("id", account_id)
            .execute()
        )
        if not result.data:
            raise HTTPException(status_code=404, detail="Usuario no encontrado")
        if role == "usuario_regular":
            _table("garden_economy").update(
                {"admin_free_purchases": False}
            ).eq("user_id", account_id).execute()
        return _public_account(result.data[0])
    except HTTPException:
        raise
    except Exception as error:

        raise _database_http_error(
            error, "No se pudo actualizar el rol"
        ) from error


# ============================================================
# FIREBASE AUTH: IDENTIDAD CANÓNICA Y VINCULACIÓN LEGACY
# ============================================================

_FIREBASE_PROJECT_ID = os.getenv("FIREBASE_PROJECT_ID", "gisam-387a9").strip()


def verify_firebase_identity(id_token: str) -> dict[str, Any]:
    """Verify a Firebase ID token against GISAM's exact Firebase project."""
    if not _FIREBASE_PROJECT_ID:
        raise HTTPException(
            status_code=503,
            detail="Configura FIREBASE_PROJECT_ID en el servidor.",
        )
    if not isinstance(id_token, str) or not id_token.strip():
        raise HTTPException(status_code=401, detail="Token de Firebase no válido.")

    try:
        from google.auth.transport.requests import Request
        from google.oauth2 import id_token as firebase_id_token

        identity = firebase_id_token.verify_firebase_token(
            id_token.strip(),
            Request(),
            audience=_FIREBASE_PROJECT_ID,
        )
    except ValueError as error:
        raise HTTPException(
            status_code=401,
            detail="La sesión de Firebase no es válida o ha caducado.",
        ) from error
    except Exception as error:
        # Network/certificate errors are service failures, not bad credentials.
        from google.auth.exceptions import GoogleAuthError

        if isinstance(error, GoogleAuthError):
            raise HTTPException(
                status_code=503,
                detail="No se pudo verificar Firebase en este momento.",
            ) from error
        raise

    uid = identity.get("sub")
    issuer = identity.get("iss")
    if (
        not isinstance(uid, str)
        or not uid
        or issuer != f"https://securetoken.google.com/{_FIREBASE_PROJECT_ID}"
        or identity.get("aud") != _FIREBASE_PROJECT_ID
    ):
        raise HTTPException(status_code=401, detail="Identidad Firebase no válida.")

    return dict(identity)


def _fetch_account_by_firebase_uid(firebase_uid: str) -> dict[str, Any] | None:
    result = (
        _table("accounts")
        .select("*")
        .eq("firebase_uid", firebase_uid)
        .limit(1)
        .execute()
    )
    return result.data[0] if result.data else None


def _find_legacy_google_account(identity: dict[str, Any]) -> dict[str, Any] | None:
    firebase_claims = identity.get("firebase")
    if not isinstance(firebase_claims, dict):
        return None
    identities = firebase_claims.get("identities")
    if not isinstance(identities, dict):
        return None
    subjects = identities.get("google.com", [])
    if isinstance(subjects, str):
        subjects = [subjects]
    if not isinstance(subjects, list):
        return None

    for subject in subjects:
        if not isinstance(subject, str) or not subject:
            continue
        result = (
            _table("google_identities")
            .select("account_id")
            .eq("subject", subject)
            .limit(1)
            .execute()
        )
        if result.data:
            account = _fetch_account_by_id(result.data[0]["account_id"])
            if account is not None:
                return account
    return None


def _attach_firebase_uid(
    account: dict[str, Any],
    firebase_uid: str,
) -> dict[str, Any]:
    current_uid = account.get("firebase_uid")
    if current_uid and current_uid != firebase_uid:
        raise HTTPException(
            status_code=409,
            detail="Esta cuenta GISAM ya está vinculada a otra identidad Firebase.",
        )
    if current_uid == firebase_uid:
        return account

    try:
        result = (
            _table("accounts")
            .update({"firebase_uid": firebase_uid})
            .eq("id", account["id"])
            .execute()
        )
        if result.data:
            return result.data[0]
        refreshed = _fetch_account_by_firebase_uid(firebase_uid)
        if refreshed is not None:
            return refreshed
        raise HTTPException(
            status_code=409,
            detail="No se pudo vincular la identidad Firebase a esta cuenta.",
        )
    except HTTPException:
        raise
    except Exception as error:
        if getattr(error, "code", None) == "23505":
            raise HTTPException(
                status_code=409,
                detail="Esta identidad Firebase ya está vinculada a otra cuenta.",
            ) from error
        raise _database_http_error(
            error, "No se pudo vincular la cuenta con Firebase."
        ) from error


def verify_legacy_password_for_migration(email: str, password: str) -> None:
    """Require proof of the old GISAM password before creating a Firebase user."""
    _token_secret()
    try:
        row = _fetch_account_by_email(email.strip().lower())
    except Exception as error:
        raise _database_http_error(
            error, "No se pudo comprobar la cuenta anterior."
        ) from error
    if row is None or not _verify_password(password, row.get("password_hash")):
        # Same response for unknown accounts and incorrect passwords.
        raise HTTPException(
            status_code=401,
            detail="No se pudo verificar la cuenta anterior.",
        )



def _promote_allowlisted_admin(
    account: dict[str, Any],
    email: str,
    identity: dict[str, Any],
) -> dict[str, Any]:
    """Promote only a verified Firebase identity explicitly allowlisted by GISAM."""
    if identity.get("email_verified") is not True:
        return account
    allowed = (
        _table("admin_email_allowlist")
        .select("email")
        .eq("email", email.strip().lower())
        .limit(1)
        .execute()
    )
    if not allowed.data or account.get("role") == "administrador":
        return account
    result = (
        _table("accounts")
        .update({"role": "administrador"})
        .eq("id", account["id"])
        .execute()
    )
    return result.data[0] if result.data else _fetch_account_by_id(account["id"]) or account


def login_with_firebase(
    id_token: str,
    *,
    display_name: str | None = None,
    legacy_password: str | None = None,
) -> dict[str, Any]:
    """Exchange a verified Firebase identity for a GISAM API session.

    Existing GISAM account IDs stay unchanged so friendships, progress and
    other foreign keys remain valid. Legacy email/password accounts are linked
    only after the old password hash is verified. Legacy Google accounts are
    linked by the stable Google provider subject, never by email alone.
    """
    _token_secret()
    identity = verify_firebase_identity(id_token)
    firebase_uid = identity["sub"]
    email_claim = identity.get("email")
    if not isinstance(email_claim, str) or not email_claim.strip():
        raise HTTPException(
            status_code=400,
            detail="La cuenta Firebase debe tener un correo electrónico.",
        )
    email = email_claim.strip().lower()

    try:
        account = _fetch_account_by_firebase_uid(firebase_uid)

        if account is None:
            # Strong provider link for accounts created through the old
            # Google flow. Email matching alone is deliberately not enough.
            account = _find_legacy_google_account(identity)

        if account is None:
            legacy_account = _fetch_account_by_email(email)
            if legacy_account is not None:
                if not legacy_password or not _verify_password(
                    legacy_password,
                    legacy_account.get("password_hash"),
                ):
                    raise HTTPException(
                        status_code=409,
                        detail=(
                            "Esta cuenta ya existía en GISAM. Inicia sesión "
                            "con tu contraseña anterior para vincularla a Firebase."
                        ),
                    )
                account = legacy_account

        if account is None:
            safe_name = (
                display_name
                or identity.get("name")
                or "Usuario GISAM"
            )
            safe_name = str(safe_name).strip()[:80] or "Usuario GISAM"
            account_data = {
                "id": secrets.token_urlsafe(24),
                "email": email,
                "display_name": safe_name,
                "photo_url": identity.get("picture"),
                "password_hash": None,
                "role": "usuario_regular",
                "firebase_uid": firebase_uid,
            }
            try:
                inserted = _table("accounts").insert(account_data).execute()
                if not inserted.data:
                    raise HTTPException(
                        status_code=500,
                        detail="No se pudo crear el perfil GISAM.",
                    )
                account = inserted.data[0]
            except HTTPException:
                raise
            except Exception as error:
                if getattr(error, "code", None) == "23505":
                    # A concurrent registration may have claimed this email.
                    existing = _fetch_account_by_email(email)
                    if existing is not None and legacy_password and _verify_password(
                        legacy_password, existing.get("password_hash")
                    ):
                        account = existing
                    else:
                        raise HTTPException(
                            status_code=409,
                            detail=(
                                "Ya existe una cuenta GISAM con ese correo. "
                                "Usa el acceso de la cuenta anterior para vincularla."
                            ),
                        ) from error
                else:
                    raise

        account = _attach_firebase_uid(account, firebase_uid)
        account = _promote_allowlisted_admin(account, email, identity)

        # Preserve compatibility with older GISAM builds that still consult
        # google_identities. The Firebase UID remains the canonical identity.
        firebase_claims = identity.get("firebase")
        provider_identities = (
            firebase_claims.get("identities", {})
            if isinstance(firebase_claims, dict)
            else {}
        )
        google_subjects = (
            provider_identities.get("google.com", [])
            if isinstance(provider_identities, dict)
            else []
        )
        if isinstance(google_subjects, str):
            google_subjects = [google_subjects]
        if isinstance(google_subjects, list):
            for subject in google_subjects:
                if not isinstance(subject, str) or not subject:
                    continue
                existing = (
                    _table("google_identities")
                    .select("account_id")
                    .eq("subject", subject)
                    .limit(1)
                    .execute()
                )
                if not existing.data:
                    try:
                        _table("google_identities").insert({
                            "subject": subject,
                            "account_id": account["id"],
                        }).execute()
                    except Exception as error:
                        if getattr(error, "code", None) != "23505":
                            raise

    except HTTPException:
        raise
    except Exception as error:
        raise _database_http_error(
            error, "No se pudo sincronizar la identidad Firebase con GISAM."
        ) from error

    return _issue_session(_public_account(account))

