from pathlib import Path
root = Path(r"C:\Users\User\Documents\gisi")

def replace_once(rel, old, new):
    p = root / rel
    s = p.read_text(encoding="utf-8")
    if old not in s:
        raise SystemExit(f"Missing anchor in {rel}: {old[:120]!r}")
    p.write_text(s.replace(old, new, 1), encoding="utf-8")

# New Supabase-backed service replaces SQLite as the live progress source.
replace_once(
    "backend/api.py",
    """from services.api_progress import (
    complete_mission as persist_mission,
    get_profile as load_persistent_profile,
    record_feedback,
    admin_set_progress,
)
""",
    """from services.api_progress import record_feedback
from services.supabase_gisam_store import (
    complete_mission as persist_mission,
    get_profile as load_persistent_profile,
    admin_set_progress,
    get_economy as load_economy,
    import_legacy_economy,
    apply_economy_action,
    admin_grant_coins,
    admin_set_free_purchases,
)
"""
)
replace_once("backend/api.py", 'APP_VERSION = "0.2.2"', 'APP_VERSION = "0.2.3"')

# Request models.
anchor = """class AdminProgressRequest(BaseModel):
    level: int = Field(ge=1, le=10000)
    xp: int = Field(ge=0, le=1000000000)


"""
models = """class AdminProgressRequest(BaseModel):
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


"""
replace_once("backend/api.py", anchor, models)

# Admin progress route now persists in Supabase, not the legacy SQLite file.
old = """    try:
        return admin_set_progress(admin_id, request.level, request.xp)
    except ValueError as error:
        raise HTTPException(status_code=422, detail=str(error)) from error
    except (sqlite3.Error, OSError) as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo guardar el progreso administrativo",
        ) from error


@app.get("/health")
"""
new = """    try:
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
"""
replace_once("backend/api.py", old, new)

# Replace SQLite-only exception handling on profile and mission endpoints.
replace_once(
    "backend/api.py",
    """    try:
        return load_persistent_profile(authenticated_user)
    except (sqlite3.Error, OSError) as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo recuperar el progreso guardado",
        ) from error
""",
    """    try:
        return load_persistent_profile(authenticated_user)
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo recuperar el progreso guardado en Supabase",
        ) from error
"""
)
replace_once(
    "backend/api.py",
    """    except KeyError as error:
        raise HTTPException(status_code=404, detail="Mission not found") from error
    except (sqlite3.Error, OSError) as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo guardar el progreso",
        ) from error
""",
    """    except KeyError as error:
        raise HTTPException(status_code=404, detail="Mission not found") from error
    except HTTPException:
        raise
    except Exception as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo guardar el progreso en Supabase",
        ) from error
"""
)

# Bootstrap admin promotion is based on an exact allowlisted email AND verified Firebase claim.
p = root / "backend/account_auth.py"
s = p.read_text(encoding="utf-8")
if "def _promote_allowlisted_admin(" not in s:
    anchor = "\ndef login_with_firebase(\n"
    helper = '''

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

'''
    if anchor not in s:
        raise SystemExit("Firebase login anchor missing")
    s = s.replace(anchor, helper + anchor, 1)
    old = "        account = _attach_firebase_uid(account, firebase_uid)\n"
    new = "        account = _attach_firebase_uid(account, firebase_uid)\n        account = _promote_allowlisted_admin(account, email, identity)\n"
    if old not in s:
        raise SystemExit("Firebase attach anchor missing")
    s = s.replace(old, new, 1)
    p.write_text(s, encoding="utf-8")

print("Supabase-backed progress/economy API and verified admin allowlist wired.")
