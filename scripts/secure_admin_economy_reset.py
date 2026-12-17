from pathlib import Path
p=Path(r"C:\Users\User\Documents\gisi\mobile\lib\core\services\gisam_economy.dart")
s=p.read_text(encoding="utf-8")
old="  Future<void> loadForUser(String userId) async {\n    _userId = userId.isEmpty ? 'guest' : userId;\n"
new="  Future<void> loadForUser(String userId) async {\n    _userId = userId.isEmpty ? 'guest' : userId;\n    // Never carry administrator-only store privileges across account changes.\n    adminFreePurchases = false;\n"
if old not in s: raise SystemExit("loadForUser anchor missing")
p.write_text(s.replace(old,new,1),encoding="utf-8")
print("Admin purchase privilege now resets on every account switch.")
