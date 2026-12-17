from pathlib import Path
root=Path(r"C:\Users\User\Documents\gisi")

p=root/"backend/services/supabase_gisam_store.py"
s=p.read_text(encoding="utf-8")
s=s.replace(
"""    elif date.fromisoformat(last_claim).isoformat() != last_claim:
        last_claim = None
""",
"""    else:
        try:
            if date.fromisoformat(last_claim).isoformat() != last_claim:
                last_claim = None
        except ValueError:
            last_claim = None
"""
)
p.write_text(s,encoding="utf-8")

p=root/"backend/account_auth.py"
s=p.read_text(encoding="utf-8")
old="""    return _issue_session(
        _public_account(account)
    )


# ============================================================
# CONSULTAR CUENTA POR ID
"""
new="""    account = _promote_allowlisted_admin(account, email, identity)
    return _issue_session(
        _public_account(account)
    )


# ============================================================
# CONSULTAR CUENTA POR ID
"""
if old not in s: raise SystemExit("Google login return anchor missing")
s=s.replace(old,new,1)

# Turning an administrator into a regular user must revoke their personal free-store flag.
old="""        if not result.data:
            raise HTTPException(status_code=404, detail="Usuario no encontrado")
        return _public_account(result.data[0])
"""
new="""        if not result.data:
            raise HTTPException(status_code=404, detail="Usuario no encontrado")
        if role == "usuario_regular":
            _table("garden_economy").update(
                {"admin_free_purchases": False}
            ).eq("user_id", account_id).execute()
        return _public_account(result.data[0])
"""
if old not in s: raise SystemExit("role update anchor missing")
s=s.replace(old,new,1)
p.write_text(s,encoding="utf-8")

# Add focused route tests for account-scoped economy and admin-only mutations.
p=root/"backend/tests/test_api_endpoints.py"
s=p.read_text(encoding="utf-8")
anchor="    def test_admin_user_list_requires_admin_dependency(self):\n"
tests='''    def test_economy_read_uses_authenticated_account(self):
        expected = {"coins": 12, "owned_pets": ["cat"]}
        with patch.object(api, "load_economy", return_value=expected) as load:
            response = self.client.get("/economy")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"exists": True, "economy": expected})
        load.assert_called_once_with("account-a")

    def test_economy_action_uses_session_owner_not_request_user(self):
        expected = {"success": True, "reward": 15, "economy": {"coins": 15}}
        with patch.object(api, "apply_economy_action", return_value=expected) as apply:
            response = self.client.post(
                "/economy/action",
                json={"action": "claim_daily", "payload": {"user_id": "account-b"}},
            )
        self.assertEqual(response.status_code, 200)
        apply.assert_called_once_with("account-a", "claim_daily", {"user_id": "account-b"})

    def test_legacy_economy_import_is_scoped_to_authenticated_account(self):
        expected = {"coins": 20}
        with patch.object(api, "import_legacy_economy", return_value=expected) as migrate:
            response = self.client.post(
                "/economy/legacy-import",
                json={"coins": 20, "owned_pets": ["cat"]},
            )
        self.assertEqual(response.status_code, 200)
        migrate.assert_called_once()
        self.assertEqual(migrate.call_args.args[0], "account-a")

    def test_admin_coin_grant_requires_admin_dependency(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        expected = {"coins": 100}
        with patch.object(api, "admin_grant_coins", return_value=expected) as grant:
            response = self.client.post("/admin/economy/grant", json={"amount": 100})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["economy"], expected)
        grant.assert_called_once_with("admin-a", 100)

    def test_regular_user_cannot_grant_admin_coins(self):
        response = self.client.post("/admin/economy/grant", json={"amount": 100})
        self.assertEqual(response.status_code, 403)

'''
if "test_economy_read_uses_authenticated_account" not in s:
    if anchor not in s: raise SystemExit("endpoint test insert anchor missing")
    s=s.replace(anchor,tests+anchor,1)
p.write_text(s,encoding="utf-8")
print("Hardened bootstrap/demotion and added economy endpoint tests.")
