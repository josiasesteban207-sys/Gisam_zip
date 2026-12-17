from pathlib import Path
import sys
sys.path.insert(0, str(Path(r"C:\Users\User\Documents\gisi\backend")))
from fastapi.testclient import TestClient
import api
from account_auth import _create_access_token, _table

uid = "kPHqFOc2fAks0FVLMDG6d-sPAtT5Mgcw"
# Remove only the disposable row left by the prior interrupted smoke check.
_table("garden_economy_events").delete().eq("user_id", uid).execute()
_table("garden_economy").delete().eq("user_id", uid).execute()

token = _create_access_token(uid)
client = TestClient(api.app)
headers = {"Authorization": f"Bearer {token}"}

profile = client.get(f"/profile/{uid}", headers=headers)
assert profile.status_code == 200, profile.text
assert profile.json()["progress"]["xp"] == 105, profile.json()

economy = client.get("/economy", headers=headers)
assert economy.status_code == 200 and economy.json()["exists"] is False, economy.text

imported = client.post("/economy/legacy-import", headers=headers, json={
    "coins": 200,
    "owned_backgrounds": ["assets/themes/theme 1.jpg"],
    "owned_pets": [],
    "pet_hunger": 70,
    "pet_affection": 70,
})
assert imported.status_code == 200, imported.text
assert imported.json()["economy"]["coins"] == 200, imported.json()

purchase = client.post("/economy/action", headers=headers, json={
    "action": "buy_background",
    "payload": {"asset_path": "assets/themes/theme 2.jpg"},
})
assert purchase.status_code == 200 and purchase.json()["success"] is True, purchase.text
assert purchase.json()["economy"]["coins"] == 120, purchase.json()

rejected = client.post("/economy/action", headers=headers, json={
    "action": "buy_background",
    "payload": {"asset_path": "assets/themes/Theme 8.jpg"},
})
assert rejected.status_code == 200 and rejected.json()["success"] is False, rejected.text
assert rejected.json()["economy"]["coins"] == 120, rejected.json()

denied = client.post("/admin/economy/grant", headers=headers, json={"amount": 100})
assert denied.status_code == 403, denied.text

_table("garden_economy_events").delete().eq("user_id", uid).execute()
_table("garden_economy").delete().eq("user_id", uid).execute()

allowlist = _table("admin_email_allowlist").select("email").eq(
    "email", "madelinesamantha.admin@gmail.com"
).limit(1).execute()
assert allowlist.data, "Bootstrap administrator email is not allowlisted"

print({
    "profile_from_supabase": "ok",
    "economy_legacy_import_route": "ok",
    "successful_purchase": "ok",
    "insufficient_balance_rejected": "ok",
    "regular_account_admin_denied": "ok",
    "admin_email_allowlist": "ok",
    "test_economy_cleaned": "ok",
})
