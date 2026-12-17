from pathlib import Path
root = Path(r"C:\Users\User\Documents\gisi")

p = root / "backend" / "api.py"
s = p.read_text(encoding="utf-8")
old = '''def admin_update_role(
    user_id: str,
    request: RoleUpdateRequest,
    _: str = Depends(require_admin),
) -> dict[str, Any]:
    return {"user": update_account_role(user_id, request.role)}
'''
new = '''def admin_update_role(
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
'''
assert old in s
p.write_text(s.replace(old, new), encoding="utf-8")

p = root / "backend" / "account_auth.py"
s = p.read_text(encoding="utf-8")
old = '''def update_account_role(account_id: str, role: str) -> dict[str, Any]:
    if role not in {"administrador", "usuario_regular"}:
        raise HTTPException(status_code=400, detail="Rol no permitido")
    try:
        result = (
'''
new = '''def update_account_role(account_id: str, role: str) -> dict[str, Any]:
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
'''
assert old in s
p.write_text(s.replace(old, new), encoding="utf-8")

p = root / "backend" / "tests" / "test_api_endpoints.py"
s = p.read_text(encoding="utf-8")
s = s.replace("from api_auth import authenticated_uid", "from api_auth import authenticated_uid, require_admin")
needle = '''    def test_history_limit_is_bounded(self):
        response = self.client.get("/history/account-a?limit=100000")
        self.assertEqual(response.status_code, 422)
'''
addition = needle + '''
    def test_admin_user_list_requires_admin_dependency(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        expected = [{"id": "account-a", "display_name": "A", "email": "a@example.com",
                     "photo_url": None, "role": "usuario_regular"}]
        with patch.object(api, "list_accounts", return_value=expected):
            response = self.client.get("/admin/users")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["users"], expected)

    def test_admin_cannot_demote_own_account(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        with patch.object(api, "update_account_role") as update:
            response = self.client.patch(
                "/admin/users/admin-a/role", json={"role": "usuario_regular"}
            )
        self.assertEqual(response.status_code, 409)
        update.assert_not_called()

    def test_admin_can_change_another_account_role(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        expected = {"id": "account-b", "display_name": "B", "email": "b@example.com",
                    "photo_url": None, "role": "administrador"}
        with patch.object(api, "update_account_role", return_value=expected) as update:
            response = self.client.patch(
                "/admin/users/account-b/role", json={"role": "administrador"}
            )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["user"], expected)
        update.assert_called_once_with("account-b", "administrador")
'''
assert needle in s
p.write_text(s.replace(needle, addition), encoding="utf-8")
print("Backend admin authorization and tests patched.")
