from pathlib import Path
p=Path(r"C:\Users\User\Documents\gisi\mobile\lib\features\admin\admin_panel_page.dart")
s=p.read_text(encoding="utf-8")
s=s.replace("  bool grantingCoins = false;\n", "  bool grantingCoins = false;\n  bool updatingFreePurchases = false;\n", 1)
anchor = "  Widget _adminTools() => Container(\n"
method = """  Future<void> _setFreePurchases(bool enabled) async {
    setState(() => updatingFreePurchases = true);
    try {
      await widget.economy.setAdminFreePurchases(enabled);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(enabled
              ? 'Compras gratuitas activadas para tu cuenta.'
              : 'Compras gratuitas desactivadas.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo cambiar el modo de compras: $error')),
      );
    } finally {
      if (mounted) setState(() => updatingFreePurchases = false);
    }
  }

"""
if "Future<void> _setFreePurchases(" not in s:
    if anchor not in s: raise SystemExit("admin tools anchor missing")
    s=s.replace(anchor,method+anchor,1)
old="        onChanged: (value) => setState(() => widget.economy.setAdminFreePurchases(value)),\n"
new="        onChanged: updatingFreePurchases ? null : _setFreePurchases,\n"
if old not in s: raise SystemExit("switch callback anchor missing")
s=s.replace(old,new,1)
p.write_text(s,encoding="utf-8")
print("Admin free-purchase toggle now waits for Supabase and reports failures.")
