import 'package:flutter/material.dart';

import '../../core/gisam_controller.dart';
import '../../core/services/gisam_economy.dart';
import '../../core/services/api_service.dart';
import '../../core/services/gisam_account_service.dart';

class AdminPanelPage extends StatefulWidget {
  final GisamAccount account;
  final ApiService api;
  final GisamEconomy economy;
  final GisamController controller;
  AdminPanelPage(
      {super.key,
      required this.account,
      required this.economy,
      required this.controller,
      ApiService? api})
      : api = api ?? ApiService();

  @override
  State<AdminPanelPage> createState() => _AdminPanelPageState();
}

class _AdminPanelPageState extends State<AdminPanelPage> {
  static const forest = Color(0xFFD9799D);
  static const cream = Color(0xFFFFF6E8);
  static const brown = Color(0xFF897D75);
  final search = TextEditingController();
  final levelInput = TextEditingController();
  final xpInput = TextEditingController();
  final coinsInput = TextEditingController(text: '1000');
  bool savingProgress = false;
  bool grantingCoins = false;
  bool updatingFreePurchases = false;
  List<Map<String, dynamic>> users = [];
  final Set<String> busy = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    search.addListener(() => setState(() {}));
    loadUsers();
  }

  @override
  void dispose() {
    search.dispose();
    levelInput.dispose();
    xpInput.dispose();
    coinsInput.dispose();
    super.dispose();
  }

  Future<void> loadUsers() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.api.getAdminUsers();
      if (!mounted) return;
      result.sort((a, b) => (a['display_name'] as String? ?? '')
          .toLowerCase()
          .compareTo((b['display_name'] as String? ?? '').toLowerCase()));
      setState(() {
        users = result;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  Future<void> changeRole(Map<String, dynamic> user, String role) async {
    final id = user['id'] as String?;
    if (id == null || id == widget.account.uid || busy.contains(id)) return;
    final name = user['display_name'] as String? ?? 'este usuario';
    final promote = role == 'administrador';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(promote ? 'Conceder administración' : 'Cambiar a usuario'),
        content: Text(promote
            ? '¿Confirmas que $name podrá administrar las cuentas de GISAM?'
            : '¿Confirmas que $name dejará de tener permisos de administrador?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar')),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() => busy.add(id));
    try {
      final updated = await widget.api.updateAdminUserRole(id, role);
      if (!mounted) return;
      setState(() {
        final index = users.indexWhere((u) => u['id'] == id);
        if (index >= 0) users[index] = updated;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(promote
                ? '$name ahora es administrador.'
                : 'Rol de $name actualizado.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo cambiar el rol: $e')),
      );
    } finally {
      if (mounted) setState(() => busy.remove(id));
    }
  }

  Future<void> deleteUser(Map<String, dynamic> user) async {
    final id = user['id'] as String? ?? '';
    final name = user['display_name'] as String? ?? 'Usuario GISAM';
    final email = user['email'] as String? ?? '';
    if (id.isEmpty || id == widget.account.uid || busy.contains(id)) return;

    final accepted = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteAccountDialog(name: name, email: email),
    );
    if (accepted != true || !mounted) return;

    setState(() => busy.add(id));
    try {
      await widget.api.deleteAdminUser(id);
      if (!mounted) return;
      setState(() => users.removeWhere((item) => item['id'] == id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('La cuenta de $name fue eliminada.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar la cuenta: $e')),
      );
    } finally {
      if (mounted) setState(() => busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final admins = users.where((u) => u['role'] == 'administrador').length;
    final regulars = users.length - admins;
    final q = search.text.trim().toLowerCase();
    final filtered = users
        .where((u) =>
            (u['display_name'] as String? ?? '').toLowerCase().contains(q) ||
            (u['email'] as String? ?? '').toLowerCase().contains(q))
        .toList();

    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        title: const Text('Administración GISAM'),
        backgroundColor: cream,
        foregroundColor: forest,
        actions: [
          IconButton(
              tooltip: 'Actualizar',
              onPressed: loading ? null : loadUsers,
              icon: const Icon(Icons.refresh_rounded))
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadUsers,
        color: forest,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                  color: forest, borderRadius: BorderRadius.circular(24)),
              child: const Row(children: [
                Icon(Icons.admin_panel_settings_rounded,
                    color: Colors.white, size: 38),
                SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Centro de control',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w900)),
                      SizedBox(height: 4),
                      Text('Gestiona las cuentas y sus permisos.',
                          style: TextStyle(color: Color(0xFFDCEBDD))),
                    ])),
              ]),
            ),
            const SizedBox(height: 16),
            if (loading)
              const Padding(
                  padding: EdgeInsets.all(36),
                  child: Center(child: CircularProgressIndicator()))
            else if (error != null)
              _errorPanel()
            else ...[
              Row(children: [
                Expanded(
                    child: _metric('Cuentas', users.length,
                        Icons.people_alt_rounded, forest)),
                const SizedBox(width: 9),
                Expanded(
                    child: _metric('Administradores', admins,
                        Icons.shield_rounded, brown)),
                const SizedBox(width: 9),
                Expanded(
                    child: _metric('Usuarios', regulars, Icons.person_rounded,
                        const Color(0xFFE9A9B7))),
              ]),
              const SizedBox(height: 22),
              _adminTools(),
              const SizedBox(height: 22),
              Text('Gestión de cuentas',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(color: forest, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              TextField(
                controller: search,
                decoration: InputDecoration(
                  hintText: 'Buscar por nombre o correo',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No se encontraron cuentas.')))
              else
                ...filtered.map(_userCard),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: const Color(0xFFEAF0E4),
                    borderRadius: BorderRadius.circular(16)),
                child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lock_outline_rounded, color: forest),
                      SizedBox(width: 10),
                      Expanded(
                          child: Text(
                        'Las cuentas nuevas comienzan como usuarios regulares. El servidor impide quitarte tus propios permisos y protege al último administrador.',
                        style:
                            TextStyle(color: forest, height: 1.4, fontSize: 12),
                      )),
                    ]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _saveAdminProgress() async {
    final level = int.tryParse(levelInput.text.trim());
    final xp = int.tryParse(xpInput.text.trim());
    if (level == null || xp == null || level < 1 || level > 10000 || xp < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Ingresa un nivel válido y XP no negativos.')),
      );
      return;
    }
    final requiredXp = 1000 + (level - 1) * 250;
    if (xp >= requiredXp) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Para nivel $level, los XP deben ser menores que $requiredXp.')),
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
        const SnackBar(
            content: Text('Ingresa una cantidad entre 1 y 1.000.000.000.')),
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

  Future<void> _setFreePurchases(bool enabled) async {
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
        SnackBar(
            content: Text('No se pudo cambiar el modo de compras: $error')),
      );
    } finally {
      if (mounted) setState(() => updatingFreePurchases = false);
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
            const Expanded(
                child: Text('Herramientas especiales',
                    style: TextStyle(
                        color: forest,
                        fontWeight: FontWeight.w900,
                        fontSize: 17))),
            const Chip(label: Text('ADMIN')),
          ]),
          const SizedBox(height: 4),
          const Text(
              'Controles exclusivos para tu cuenta. No modifican el progreso de otros usuarios.',
              style: TextStyle(
                  color: Color(0xFF847968), fontSize: 12, height: 1.4)),
          const Divider(height: 24),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: widget.economy.adminFreePurchases,
            activeThumbColor: forest,
            title: const Text('Compras ilimitadas para administrador',
                style: TextStyle(color: forest, fontWeight: FontWeight.w800)),
            subtitle: const Text(
                'Accede a mascotas y fondos sin descontar monedas de tu saldo.'),
            onChanged: updatingFreePurchases ? null : _setFreePurchases,
          ),
          const SizedBox(height: 8),
          const Text('Ajustar nivel y experiencia',
              style: TextStyle(color: forest, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: levelInput,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Nivel', hintText: 'Ej. 25'))),
            const SizedBox(width: 10),
            Expanded(
                child: TextField(
                    controller: xpInput,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'XP actual', hintText: 'Ej. 500'))),
          ]),
          const SizedBox(height: 10),
          SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: savingProgress ? null : _saveAdminProgress,
                icon: savingProgress
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.trending_up_rounded),
                label: const Text('Guardar nivel'),
                style: FilledButton.styleFrom(
                    backgroundColor: forest, foregroundColor: Colors.white),
              )),
          const Divider(height: 26),
          const Text('Añadir monedas',
              style: TextStyle(color: forest, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: coinsInput,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Cantidad de monedas'))),
            const SizedBox(width: 10),
            FilledButton(
              onPressed: grantingCoins ? null : _grantAdminCoins,
              style: FilledButton.styleFrom(
                  backgroundColor: brown, foregroundColor: Colors.white),
              child: grantingCoins
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Añadir'),
            ),
          ]),
        ]),
      );

  Widget _metric(String label, int value, IconData icon, Color color) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFFE9E1D5))),
        child: Column(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 7),
          Text('$value',
              style: TextStyle(
                  color: color, fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Color(0xFF847968),
                  fontSize: 10,
                  fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _userCard(Map<String, dynamic> user) {
    final id = user['id'] as String? ?? '';
    final name = user['display_name'] as String? ?? 'Usuario GISAM';
    final email = user['email'] as String? ?? '';
    final role =
        user['role'] == 'administrador' ? 'administrador' : 'usuario_regular';
    final self = id == widget.account.uid;
    final admin = role == 'administrador';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE9E1D5))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            backgroundColor:
                admin ? const Color(0xFFE9E2D7) : const Color(0xFFE4EEE0),
            child: Icon(admin ? Icons.shield_rounded : Icons.person_rounded,
                color: admin ? brown : forest),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: forest, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Color(0xFF847968), fontSize: 12)),
              ])),
          if (self)
            const Chip(label: Text('Tú'), visualDensity: VisualDensity.compact),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
                color:
                    admin ? const Color(0xFFF1E9DD) : const Color(0xFFEAF0E4),
                borderRadius: BorderRadius.circular(20)),
            child: Text(admin ? 'Administrador' : 'Usuario regular',
                style: TextStyle(
                    color: admin ? brown : forest,
                    fontSize: 11,
                    fontWeight: FontWeight.w800)),
          ),
          const Spacer(),
          if (self)
            const Text('Cuenta actual',
                style: TextStyle(color: brown, fontSize: 11))
          else if (busy.contains(id))
            const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2))
          else
            Row(mainAxisSize: MainAxisSize.min, children: [
              DropdownButton<String>(
                value: role,
                underline: const SizedBox.shrink(),
                isDense: true,
                items: const [
                  DropdownMenuItem(
                      value: 'usuario_regular', child: Text('Usuario')),
                  DropdownMenuItem(
                      value: 'administrador', child: Text('Administrador')),
                ],
                onChanged: (value) {
                  if (value != null && value != role) changeRole(user, value);
                },
              ),
              IconButton(
                tooltip: 'Eliminar cuenta',
                visualDensity: VisualDensity.compact,
                color: Colors.red.shade700,
                onPressed: () => deleteUser(user),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ]),
        ]),
      ]),
    );
  }

  Widget _errorPanel() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: const Color(0xFFFFE9E5),
            borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('No se pudieron cargar las cuentas.',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text(error!, maxLines: 3, overflow: TextOverflow.ellipsis),
          Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                  onPressed: loadUsers, child: const Text('Reintentar'))),
        ]),
      );
}

class _DeleteAccountDialog extends StatefulWidget {
  final String name;
  final String email;

  const _DeleteAccountDialog({required this.name, required this.email});

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  late final TextEditingController _confirmation;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _confirmation = TextEditingController();
  }

  @override
  void dispose() {
    _confirmation.dispose();
    super.dispose();
  }

  void _confirm() {
    final entered = _confirmation.text.trim().toLowerCase();
    final expected = widget.email.trim().toLowerCase();
    if (entered != expected || expected.isEmpty) {
      setState(() => _validationError =
          'El correo no coincide. Revísalo e inténtalo otra vez.');
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Eliminar cuenta definitivamente'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              'Se eliminarán la cuenta de ${widget.name}, su acceso y los datos asociados en GISAM.'),
          const SizedBox(height: 10),
          Text(widget.email,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          const Text('Escribe el correo exacto para confirmar.'),
          const SizedBox(height: 8),
          TextField(
            controller: _confirmation,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            onChanged: (_) {
              if (_validationError != null) {
                setState(() => _validationError = null);
              }
            },
            decoration: InputDecoration(
              hintText: 'Correo de la cuenta',
              errorText: _validationError,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
          onPressed: _confirm,
          child: const Text('Eliminar definitivamente'),
        ),
      ],
    );
  }
}
