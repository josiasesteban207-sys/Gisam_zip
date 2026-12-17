from pathlib import Path
root=Path(r"C:\Users\User\Documents\gisi")

p=root/"mobile/lib/core/services/gisam_economy.dart"
s=p.read_text(encoding="utf-8")
s=s.replace(
"""    if (lastDailyClaim != null) {
      await preferences.setString(_key('lastDailyClaim'), lastDailyClaim!);
    }
""",
"""    if (lastDailyClaim != null) {
      await preferences.setString(_key('lastDailyClaim'), lastDailyClaim!);
    } else {
      await preferences.remove(_key('lastDailyClaim'));
    }
""",1)
s=s.replace(
"""  Future<String> startMiniGame() async {
    return 'local';
  }
""",
"""  Future<String> startMiniGame() async {
    final nonce = math.Random.secure().nextInt(1 << 32);
    return 'gisam-' +
        DateTime.now().microsecondsSinceEpoch.toString() +
        '-' +
        nonce.toString();
  }
""",1)
p.write_text(s,encoding="utf-8")

p=root/"backend/services/api_progress.py"
s=p.read_text(encoding="utf-8")
old='''"""Persistent account-scoped progress and feedback for GISAM API.

SQLite remains a local persistence layer until the separately approved
Supabase migration is implemented. The caller must supply an account ID
obtained from a verified access token, never an untrusted request field.
"""'''
new='''"""Legacy SQLite progress helpers and feedback compatibility.

Live profile, mission and progression endpoints now use the Supabase-backed
store. This module remains for feedback compatibility and migration tests.
The caller must supply an account ID obtained from a verified access token.
"""'''
if old not in s: raise SystemExit("api_progress docstring anchor missing")
p.write_text(s.replace(old,new,1),encoding="utf-8")

p=root/"mobile/test/core/services/gisam_economy_test.dart"
s=p.read_text(encoding="utf-8")
anchor="  test('guest minigame coins unlock and select a background', () async {\n"
test="""  test('each minigame receives a unique cloud-safe round identifier',
      () async {
    final economy = GisamEconomy();
    final first = await economy.startMiniGame();
    final second = await economy.startMiniGame();

    expect(first, isNot('local'));
    expect(first.length, greaterThanOrEqualTo(8));
    expect(second, isNot(first));
  });

"""
if "each minigame receives a unique cloud-safe round identifier" not in s:
    if anchor not in s: raise SystemExit("economy test anchor missing")
    s=s.replace(anchor,test+anchor,1)
p.write_text(s,encoding="utf-8")
print("Fixed minigame idempotency identifiers and legacy store documentation.")
