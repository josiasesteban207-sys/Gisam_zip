from pathlib import Path
p=Path(r"C:\Users\User\Documents\gisi\mobile\lib\features\navigation\gisam_shell.dart")
s=p.read_text(encoding="utf-8")
imp="import '../activities/activities_page.dart';"
assert imp in s
s=s.replace(imp, imp+"\nimport '../admin/admin_panel_page.dart';")
needle="""              _DrawerItem(
                  icon: Icons.person_rounded,
                  label: 'Mi perfil',
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => index = 3);
                  }),
"""
addition=needle+"""              if (widget.account?.isAdmin == true)
                _DrawerItem(
                    icon: Icons.admin_panel_settings_rounded,
                    label: 'Administración',
                    onTap: () => _openPage(
                        AdminPanelPage(account: widget.account!))),
"""
assert needle in s
p.write_text(s.replace(needle,addition),encoding="utf-8")
print("Admin panel added to drawer for administrator accounts only.")
