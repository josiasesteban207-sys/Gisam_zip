from pathlib import Path
root = Path(r"C:\Users\User\Documents\gisi")

p = root / "mobile/lib/features/admin/admin_panel_page.dart"
s = p.read_text(encoding="utf-8").replace("activeColor: forest,", "activeThumbColor: forest,")
p.write_text(s, encoding="utf-8")

p = root / "backend/tests/test_api_progress.py"
s = p.read_text(encoding="utf-8")
anchor = "    def test_unknown_mission_is_rejected(self):\n"
test = '''    def test_admin_progress_override_persists_and_is_account_scoped(self):
        result = api_progress.admin_set_progress("admin-a", level=25, xp=400)
        self.assertEqual(result["progress"]["level"], 25)
        self.assertEqual(result["progress"]["xp"], 400)
        self.assertEqual(result["progress"]["xp_required"], 7000)
        untouched = api_progress.get_profile("account-b")
        self.assertEqual(untouched["progress"]["level"], 1)
        self.assertEqual(untouched["progress"]["xp"], 0)

    def test_admin_progress_rejects_invalid_values(self):
        with self.assertRaises(ValueError):
            api_progress.admin_set_progress("admin-a", level=0, xp=0)
        with self.assertRaises(ValueError):
            api_progress.admin_set_progress("admin-a", level=2, xp=1500)

'''
if "test_admin_progress_override_persists_and_is_account_scoped" not in s:
    if anchor not in s: raise SystemExit("test anchor missing")
    s = s.replace(anchor, test + anchor, 1)
p.write_text(s, encoding="utf-8")

p = root / "backend/tests/test_api_endpoints.py"
s = p.read_text(encoding="utf-8")
anchor = "    def test_admin_user_list_requires_admin_dependency(self):\n"
test = '''    def test_admin_progress_route_requires_admin_and_updates_only_session_owner(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        expected = {"user_id": "admin-a", "progress": {"level": 12, "xp": 300}, "missions": []}
        with patch.object(api, "admin_set_progress", return_value=expected) as update:
            response = self.client.patch(
                "/admin/me/progress", json={"level": 12, "xp": 300}
            )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), expected)
        update.assert_called_once_with("admin-a", 12, 300)

    def test_admin_progress_route_rejects_invalid_payload(self):
        api.app.dependency_overrides[require_admin] = lambda: "admin-a"
        with patch.object(api, "admin_set_progress") as update:
            response = self.client.patch(
                "/admin/me/progress", json={"level": 0, "xp": -1}
            )
        self.assertEqual(response.status_code, 422)
        update.assert_not_called()

'''
if "test_admin_progress_route_requires_admin_and_updates_only_session_owner" not in s:
    if anchor not in s: raise SystemExit("endpoint test anchor missing")
    s = s.replace(anchor, test + anchor, 1)
p.write_text(s, encoding="utf-8")
print("Updated admin progress tests and Flutter deprecation.")
