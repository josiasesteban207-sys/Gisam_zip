from pathlib import Path
root=Path(r"C:\Users\User\Documents\gisi")
p=root/"mobile/lib/core/services/gisam_economy.dart"
s=p.read_text(encoding="utf-8")
s=s.replace(
"""class GisamEconomy extends ChangeNotifier {
  final ApiService _api = ApiService();
  bool _cloudMode = false;

  GisamEconomy() {
""",
"""class GisamEconomy extends ChangeNotifier {
  GisamEconomy({bool cloudEnabled = false, ApiService? api})
      : _cloudEnabled = cloudEnabled,
        _api = api ?? ApiService() {
"""
)
s=s.replace(
"""  static final List<GisamPetOption> pets = List.unmodifiable([
""",
"""  final bool _cloudEnabled;
  final ApiService _api;
  bool _cloudMode = false;

  static final List<GisamPetOption> pets = List.unmodifiable([
""",1
)
s=s.replace(
"_cloudMode = _userId != 'guest' && _userId != 'usuario_demo';",
"_cloudMode = _cloudEnabled && _userId != 'guest' && _userId != 'usuario_demo';",1
)
p.write_text(s,encoding="utf-8")

p=root/"mobile/lib/app.dart"
s=p.read_text(encoding="utf-8")
old="  final economy = GisamEconomy();"
if old not in s: raise SystemExit("app economy anchor missing")
p.write_text(s.replace(old,"  final economy = GisamEconomy(cloudEnabled: true);",1),encoding="utf-8")
print("Cloud persistence enabled in the production app; isolated local tests remain local.")
