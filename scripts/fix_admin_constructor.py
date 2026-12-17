from pathlib import Path
p=Path(r"C:\Users\User\Documents\gisi\mobile\lib\features\admin\admin_panel_page.dart")
s=p.read_text(encoding="utf-8")
s=s.replace("  const AdminPanelPage({super.key, required this.account, ApiService? api})\n      : api = api ?? ApiService();","  AdminPanelPage({super.key, required this.account, ApiService? api})\n      : api = api ?? ApiService();")
assert "  AdminPanelPage({super.key, required this.account, ApiService? api})" in s
p.write_text(s,encoding="utf-8")
print("Fixed AdminPanelPage constructor.")
