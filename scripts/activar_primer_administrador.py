from __future__ import annotations

import sys
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[1] / "backend"
sys.path.insert(0, str(BACKEND))

from account_auth import (  # noqa: E402
    _fetch_account_by_email,
    list_accounts,
    update_account_role,
)


def main() -> int:
    email = (sys.argv[1] if len(sys.argv) > 1 else input("Correo exacto de la cuenta: ")).strip().lower()
    if not email or "@" not in email:
        print("Correo no válido.")
        return 2

    accounts = list_accounts()
    admins = [account for account in accounts if account.get("role") == "administrador"]
    if admins:
        print("GISAM ya tiene al menos un administrador. No se ejecutó ningún cambio.")
        return 3

    account = _fetch_account_by_email(email)
    if account is None:
        print("No existe una cuenta GISAM con ese correo.")
        return 4

    print(f"Cuenta seleccionada: {account.get('display_name')} <{account.get('email')}>")
    print("Esta operación concederá el primer rol de administrador de GISAM.")
    confirmation = input("Escribe exactamente ACTIVAR ADMIN GISAM para continuar: ")
    if confirmation != "ACTIVAR ADMIN GISAM":
        print("Confirmación incorrecta. No se modificó nada.")
        return 5

    updated = update_account_role(account["id"], "administrador")
    print(f"Administrador inicial activado: {updated.get('display_name')} <{updated.get('email')}>")
    print("Cierra y vuelve a iniciar sesión en GISAM para actualizar el perfil y ver Administración.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
