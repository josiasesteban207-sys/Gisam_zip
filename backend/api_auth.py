from __future__ import annotations

from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from account_auth import authenticate_access_token, get_account

bearer = HTTPBearer(auto_error=False)


def authenticated_uid(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
) -> str:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(status_code=401, detail="Se requiere autenticación")
    account_id = authenticate_access_token(credentials.credentials)
    if get_account(account_id) is None:
        raise HTTPException(status_code=401, detail="La cuenta ya no existe")
    return account_id


def require_owner(requested_uid: str, authenticated_user: str) -> None:
    if requested_uid != authenticated_user:
        raise HTTPException(status_code=403, detail="No puedes acceder a otra cuenta")


def require_admin(authenticated_user: str = Depends(authenticated_uid)) -> str:
    account = get_account(authenticated_user)
    if account is None or account.get("role") != "administrador":
        raise HTTPException(status_code=403, detail="Se requieren permisos de administrador")
    return authenticated_user
