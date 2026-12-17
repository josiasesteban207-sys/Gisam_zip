from pathlib import Path
import sys
sys.path.insert(0, str(Path(r"C:\Users\User\Documents\gisi\backend")))
from services.supabase_gisam_store import (
    import_legacy_economy, apply_economy_action, get_economy,
    get_profile, complete_mission, admin_set_progress
)
from account_auth import supabase_client

uid = "kPHqFOc2fAks0FVLMDG6d-sPAtT5Mgcw"
schema = supabase_client.schema("gisam")

# The table had zero rows before this smoke test, so this is a disposable test row.
state = import_legacy_economy(uid, {
    "coins": 200,
    "owned_backgrounds": ["assets/themes/theme 1.jpg"],
    "owned_pets": [],
    "pet_hunger": 70,
    "pet_affection": 70,
})
assert state["coins"] == 200, state

buy = apply_economy_action(uid, "buy_background", {
    "asset_path": "assets/themes/theme 2.jpg"
})
assert buy["success"] is True, buy
assert buy["economy"]["coins"] == 120, buy

daily = apply_economy_action(uid, "claim_daily")
assert daily["reward"] >= 15, daily

mini = apply_economy_action(uid, "complete_minigame", {
    "score": 20,
    "round_id": "smoke-test-20261205"
})
assert mini["reward"] == 20, mini
repeat = apply_economy_action(uid, "complete_minigame", {
    "score": 20,
    "round_id": "smoke-test-20261205"
})
assert repeat["reward"] == 0, repeat

profile = get_profile(uid)
assert profile["progress"]["xp"] == 105, profile
before = schema.table("tree_state").select("level,xp,xp_required,water,health,happiness").eq("user_id",uid).limit(1).execute().data[0]
mission_before = schema.table("missions").select("completed").eq("user_id",uid).eq("mission_key","activity").limit(1).execute().data[0]["completed"]
mission_result = complete_mission(uid, "activity")
assert mission_result["progress"]["xp"] == 145, mission_result
# Restore the pre-test progress and mission flag, then remove the disposable economy row.
schema.table("tree_state").update(before).eq("user_id",uid).execute()
schema.table("missions").update({"completed": mission_before}).eq("user_id",uid).eq("mission_key","activity").execute()
schema.table("garden_economy_events").delete().eq("user_id",uid).execute()
schema.table("garden_economy").delete().eq("user_id",uid).execute()
print({
    "legacy_import": "ok",
    "background_purchase": "ok",
    "daily_reward": "ok",
    "minigame_idempotency": "ok",
    "mission_rpc": "ok",
    "cleanup": "ok"
})
