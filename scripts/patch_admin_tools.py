from pathlib import Path

root = Path(r"C:\Users\User\Documents\gisi")

def edit(rel, old, new):
    p = root / rel
    s = p.read_text(encoding="utf-8")
    if old not in s:
        raise SystemExit(f"Anchor not found in {rel}: {old[:100]!r}")
    p.write_text(s.replace(old, new, 1), encoding="utf-8")

# Persistent admin-only progress override in the existing account-scoped progress store.
p = root / "backend/services/api_progress.py"
s = p.read_text(encoding="utf-8")
if "def admin_set_progress(" not in s:
    s += '''

def admin_set_progress(user_id: str, level: int, xp: int) -> dict[str, Any]:
    """Set a selected account's progress; callers must enforce admin authorization."""
    if not user_id or len(user_id) > 128:
        raise ValueError("Invalid account identifier")
    if not 1 <= level <= 10000 or not 0 <= xp <= 1_000_000_000:
        raise ValueError("Progress values are outside the allowed range")
    required = 1000 + (level - 1) * 250
    if xp >= required:
        raise ValueError("XP must be lower than the requirement for the selected level")
    init_progress_db()
    with _connection() as connection:
        _ensure_user(connection, user_id)
        connection.execute(
            """UPDATE api_progress
               SET level=?, xp=?, xp_required=?, updated_at=CURRENT_TIMESTAMP
               WHERE user_id=?""",
            (level, xp, required, user_id),
        )
    return get_profile(user_id)
'''
    p.write_text(s, encoding="utf-8")

# API model, import, and route. require_admin resolves the active account from the signed session.
edit("backend/api.py",
     "    record_feedback,\n)",
     "    record_feedback,\n    admin_set_progress,\n)")
edit("backend/api.py",
     "class RoleUpdateRequest(BaseModel):\n    role: str = Field(pattern=r\"^(administrador|usuario_regular)$\")\n",
     "class RoleUpdateRequest(BaseModel):\n    role: str = Field(pattern=r\"^(administrador|usuario_regular)$\")\n\n\nclass AdminProgressRequest(BaseModel):\n    level: int = Field(ge=1, le=10000)\n    xp: int = Field(ge=0, le=1000000000)\n")
anchor = '@app.get("/health")\ndef health()'
route = '''@app.patch("/admin/me/progress")
def admin_set_own_progress(
    request: AdminProgressRequest,
    admin_id: str = Depends(require_admin),
) -> dict[str, Any]:
    try:
        return admin_set_progress(admin_id, request.level, request.xp)
    except ValueError as error:
        raise HTTPException(status_code=422, detail=str(error)) from error
    except (sqlite3.Error, OSError) as error:
        raise HTTPException(
            status_code=503,
            detail="No se pudo guardar el progreso administrativo",
        ) from error


'''
edit("backend/api.py", anchor, route + anchor)

# Mobile API client.
edit("mobile/lib/core/services/api_service.dart",
     "  Future<Map<String, dynamic>> updateAdminUserRole(\n",
     """  Future<Map<String, dynamic>> adminSetOwnProgress({
    required int level,
    required int xp,
  }) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/admin/me/progress'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'level': level, 'xp': xp}),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateAdminUserRole(
""")

# Controller method uses the signed-in API identity and reloads profile.
edit("mobile/lib/core/gisam_controller.dart",
     "  Future<void> addFriend(\n",
     """  Future<void> adminSetOwnProgress({
    required int level,
    required int xp,
  }) async {
    if (userId.isEmpty || userId == 'usuario_demo') {
      throw StateError('Inicia sesión con una cuenta administradora.');
    }
    final data = await api.adminSetOwnProgress(level: level, xp: xp);
    progress = GisamProgress.fromJson(data['progress']);
    missions = (data['missions'] as List<dynamic>)
        .map((e) => GisamMission.fromJson(e))
        .toList();
    notifyListeners();
  }

  Future<void> addFriend(
""")

# Economy: admin-only UI enables free purchases; coins can be granted and persisted.
edit("mobile/lib/core/services/gisam_economy.dart",
     "  bool isLoading = false;\n  String? persistenceError;\n",
     "  bool isLoading = false;\n  String? persistenceError;\n  bool adminFreePurchases = false;\n\n  Future<void> setAdminFreePurchases(bool enabled) async {\n    adminFreePurchases = enabled;\n    notifyListeners();\n  }\n\n  Future<void> adminGrantCoins(int amount) async {\n    if (amount <= 0 || amount > 1000000000) {\n      throw ArgumentError.value(amount, 'amount', 'Cantidad no válida');\n    }\n    final previous = coins;\n    coins += amount;\n    try {\n      await _persist();\n      persistenceError = null;\n      notifyListeners();\n    } catch (error) {\n      coins = previous;\n      persistenceError = error.toString();\n      rethrow;\n    }\n  }\n")
edit("mobile/lib/core/services/gisam_economy.dart",
     "    if (coins < option.price) return false;\n    final oldCoins = coins;\n    coins -= option.price;\n",
     "    if (!adminFreePurchases && coins < option.price) return false;\n    final oldCoins = coins;\n    if (!adminFreePurchases) coins -= option.price;\n")
edit("mobile/lib/core/services/gisam_economy.dart",
     "    if (coins < pet.price) return false;\n    final oldCoins = coins;\n    coins -= pet.price;\n",
     "    if (!adminFreePurchases && coins < pet.price) return false;\n    final oldCoins = coins;\n    if (!adminFreePurchases) coins -= pet.price;\n")

# Admin panel: add access to the same economy/controller instances.
edit("mobile/lib/features/navigation/gisam_shell.dart",
     "AdminPanelPage(account: widget.account!)",
     "AdminPanelPage(account: widget.account!, economy: widget.economy, controller: widget.controller)")
edit("mobile/lib/features/admin/admin_panel_page.dart",
     "import '../../core/services/api_service.dart';\n",
     "import '../../core/gisam_controller.dart';\nimport '../../core/services/gisam_economy.dart';\nimport '../../core/services/api_service.dart';\n")
edit("mobile/lib/features/admin/admin_panel_page.dart",
     "  final ApiService api;\n  AdminPanelPage({super.key, required this.account, ApiService? api})\n      : api = api ?? ApiService();\n",
     "  final ApiService api;\n  final GisamEconomy economy;\n  final GisamController controller;\n  AdminPanelPage({super.key, required this.account, required this.economy, required this.controller, ApiService? api})\n      : api = api ?? ApiService();\n")
edit("mobile/lib/features/admin/admin_panel_page.dart",
     "  final search = TextEditingController();\n",
     "  final search = TextEditingController();\n  final levelInput = TextEditingController();\n  final xpInput = TextEditingController();\n  final coinsInput = TextEditingController(text: '1000');\n  bool savingProgress = false;\n  bool grantingCoins = false;\n")
edit("mobile/lib/features/admin/admin_panel_page.dart",
     "    search.dispose();\n    super.dispose();\n",
     "    search.dispose();\n    levelInput.dispose();\n    xpInput.dispose();\n    coinsInput.dispose();\n    super.dispose();\n")
# Insert admin tools section before account management.
edit("mobile/lib/features/admin/admin_panel_page.dart",
     "              Text('Gestión de cuentas', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: forest, fontWeight: FontWeight.w900)),\n",
     """              _adminTools(),
              const SizedBox(height: 22),
              Text('Gestión de cuentas', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: forest, fontWeight: FontWeight.w900)),
""")
# Add methods before _metric.
anchor = "  Widget _metric(String label, int value, IconData icon, Color color) => Container("
methods = """  Future<void> _saveAdminProgress() async {
    final level = int.tryParse(levelInput.text.trim());
    final xp = int.tryParse(xpInput.text.trim());
    if (level == null || xp == null || level < 1 || level > 10000 || xp < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un nivel válido y XP no negativos.')),
      );
      return;
    }
    final requiredXp = 1000 + (level - 1) * 250;
    if (xp >= requiredXp) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Para nivel $level, los XP deben ser menores que $requiredXp.')),
      );
      return;
    }
    setState(() => savingProgress = true);
    try {
      await widget.controller.adminSetOwnProgress(level: level, xp: xp);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nivel y experiencia guardados.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar el progreso: $error')),
      );
    } finally {
      if (mounted) setState(() => savingProgress = false);
    }
  }

  Future<void> _grantAdminCoins() async {
    final amount = int.tryParse(coinsInput.text.trim());
    if (amount == null || amount < 1 || amount > 1000000000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa una cantidad entre 1 y 1.000.000.000.')),
      );
      return;
    }
    setState(() => grantingCoins = true);
    try {
      await widget.economy.adminGrantCoins(amount);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Se añadieron $amount monedas a tu jardín.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudieron añadir monedas: $error')),
      );
    } finally {
      if (mounted) setState(() => grantingCoins = false);
    }
  }

  Widget _adminTools() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE9E1D5)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.auto_awesome_rounded, color: forest),
        const SizedBox(width: 8),
        const Expanded(child: Text('Herramientas especiales', style: TextStyle(color: forest, fontWeight: FontWeight.w900, fontSize: 17))),
        const Chip(label: Text('ADMIN')),
      ]),
      const SizedBox(height: 4),
      const Text('Controles exclusivos para tu cuenta. No modifican el progreso de otros usuarios.', style: TextStyle(color: Color(0xFF847968), fontSize: 12, height: 1.4)),
      const Divider(height: 24),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: widget.economy.adminFreePurchases,
        activeColor: forest,
        title: const Text('Compras gratuitas', style: TextStyle(color: forest, fontWeight: FontWeight.w800)),
        subtitle: const Text('Desbloquea cualquier mascota o fondo de la tienda sin gastar monedas.'),
        onChanged: (value) => setState(() => widget.economy.setAdminFreePurchases(value)),
      ),
      const SizedBox(height: 8),
      const Text('Ajustar nivel y experiencia', style: TextStyle(color: forest, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: TextField(controller: levelInput, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nivel', hintText: 'Ej. 25'))),
        const SizedBox(width: 10),
        Expanded(child: TextField(controller: xpInput, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'XP actual', hintText: 'Ej. 500'))),
      ]),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: savingProgress ? null : _saveAdminProgress,
        icon: savingProgress ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.trending_up_rounded),
        label: const Text('Guardar nivel'),
        style: FilledButton.styleFrom(backgroundColor: forest, foregroundColor: Colors.white),
      )),
      const Divider(height: 26),
      const Text('Añadir monedas', style: TextStyle(color: forest, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: TextField(controller: coinsInput, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cantidad de monedas'))),
        const SizedBox(width: 10),
        FilledButton(
          onPressed: grantingCoins ? null : _grantAdminCoins,
          style: FilledButton.styleFrom(backgroundColor: brown, foregroundColor: Colors.white),
          child: grantingCoins ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Añadir'),
        ),
      ]),
    ]),
  );

"""
edit("mobile/lib/features/admin/admin_panel_page.dart", anchor, methods + anchor)

print("GISAM admin tools patch applied.")
