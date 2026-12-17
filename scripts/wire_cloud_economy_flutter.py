from pathlib import Path
root=Path(r"C:\Users\User\Documents\gisi")

def edit(rel, old, new):
    p=root/rel
    s=p.read_text(encoding="utf-8")
    if old not in s:
        raise SystemExit(f"Anchor missing in {rel}: {old[:100]!r}")
    p.write_text(s.replace(old,new,1),encoding="utf-8")

# API client methods for authenticated cloud economy.
edit(
"mobile/lib/core/services/api_service.dart",
"  Future<List<Map<String, dynamic>>> getAdminUsers() async {\n",
"""  Future<Map<String, dynamic>> getEconomy() async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/economy'),
          headers: await _authorizedHeaders(),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> importLegacyEconomy(
    Map<String, dynamic> state,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/economy/legacy-import'),
          headers: await _authorizedHeaders(),
          body: jsonEncode(state),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> performEconomyAction(
    String action, {
    Map<String, dynamic> payload = const {},
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/economy/action'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'action': action, 'payload': payload}),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> adminGrantEconomyCoins(int amount) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/admin/economy/grant'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'amount': amount}),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> adminSetFreePurchases(bool enabled) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/admin/economy/free-purchases'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'enabled': enabled}),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getAdminUsers() async {
""")

# Import API service and configure signed-in accounts to use cloud persistence.
edit(
"mobile/lib/core/services/gisam_economy.dart",
"import '../backgrounds.dart';\n",
"import '../backgrounds.dart';\nimport 'api_service.dart';\n"
)
edit(
"mobile/lib/core/services/gisam_economy.dart",
"class GisamEconomy extends ChangeNotifier {\n  GisamEconomy() {\n",
"class GisamEconomy extends ChangeNotifier {\n  final ApiService _api = ApiService();\n  bool _cloudMode = false;\n\n  GisamEconomy() {\n"
)

# Replace local-only admin controls with server-authorized operations.
edit(
"mobile/lib/core/services/gisam_economy.dart",
"""  Future<void> setAdminFreePurchases(bool enabled) async {
    adminFreePurchases = enabled;
    notifyListeners();
  }

  Future<void> adminGrantCoins(int amount) async {
    if (amount <= 0 || amount > 1000000000) {
      throw ArgumentError.value(amount, 'amount', 'Cantidad no válida');
    }
    final previous = coins;
    coins += amount;
    try {
      await _persist();
      persistenceError = null;
      notifyListeners();
    } catch (error) {
      coins = previous;
      persistenceError = error.toString();
      rethrow;
    }
  }
""",
"""  Future<void> setAdminFreePurchases(bool enabled) async {
    if (!_cloudMode) {
      throw StateError('El modo administrador requiere una sesión autenticada.');
    }
    try {
      final result = await _api.adminSetFreePurchases(enabled);
      final state = result['economy'];
      if (state is! Map<String, dynamic>) {
        throw const FormatException('Respuesta de economía no válida.');
      }
      _readCloudState(state);
      await _persist();
      persistenceError = null;
      notifyListeners();
    } catch (error) {
      persistenceError = error.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> adminGrantCoins(int amount) async {
    if (amount <= 0 || amount > 1000000000) {
      throw ArgumentError.value(amount, 'amount', 'Cantidad no válida');
    }
    if (!_cloudMode) {
      throw StateError('El saldo administrativo requiere una sesión autenticada.');
    }
    try {
      final result = await _api.adminGrantEconomyCoins(amount);
      final state = result['economy'];
      if (state is! Map<String, dynamic>) {
        throw const FormatException('Respuesta de economía no válida.');
      }
      _readCloudState(state);
      await _persist();
      persistenceError = null;
      notifyListeners();
    } catch (error) {
      persistenceError = error.toString();
      notifyListeners();
      rethrow;
    }
  }
""")

# Replace loadForUser with one-time legacy import and Supabase-first reads.
start = "  Future<void> loadForUser(String userId) async {\n"
end = "  void _readState(Map<String, dynamic> data) {\n"
p = root / "mobile/lib/core/services/gisam_economy.dart"
s = p.read_text(encoding="utf-8")
i = s.find(start)
j = s.find(end, i)
if i < 0 or j < 0:
    raise SystemExit("Could not locate loadForUser method boundaries")
new_load = """  Future<void> loadForUser(String userId) async {
    _userId = userId.isEmpty ? 'guest' : userId;
    _cloudMode = _userId != 'guest' && _userId != 'usuario_demo';
    // Privileged state is always reloaded from the authenticated server.
    adminFreePurchases = false;
    coins = 0;
    loginStreak = 0;
    petHunger = 70;
    petAffection = 70;
    lastDailyClaim = null;
    ownedBackgrounds = {GisamBackgrounds.defaultAssetPath};
    ownedPets = {};
    activeBackground = GisamBackgrounds.defaultAssetPath;
    activePet = null;
    isLoading = true;
    persistenceError = null;
    notifyListeners();
    _syncPetState();
    try {
      final preferences = await SharedPreferences.getInstance();
      final legacyState = <String, dynamic>{
        'coins': preferences.getInt(_key('coins')) ?? 0,
        'login_streak': preferences.getInt(_key('loginStreak')) ?? 0,
        'pet_hunger': preferences.getInt(_key('petHunger')) ?? 70,
        'pet_affection': preferences.getInt(_key('petAffection')) ?? 70,
        'last_daily_claim': preferences.getString(_key('lastDailyClaim')),
        'owned_backgrounds':
            preferences.getStringList(_key('backgrounds')) ?? [],
        'owned_pets': preferences.getStringList(_key('pets')) ?? [],
        'active_background': preferences.getString(_key('activeBackground')),
        'active_pet': preferences.getString(_key('activePet')),
      };

      if (_cloudMode) {
        final remote = await _api.getEconomy();
        final importedOrRemote = remote['exists'] == true
            ? remote
            : await _api.importLegacyEconomy(legacyState);
        final state = importedOrRemote['economy'];
        if (state is! Map<String, dynamic>) {
          throw const FormatException('Supabase no devolvió la economía de la cuenta.');
        }
        _readCloudState(state);
      } else {
        _readState({
          'coins': legacyState['coins'],
          'loginStreak': legacyState['login_streak'],
          'petHunger': legacyState['pet_hunger'],
          'petAffection': legacyState['pet_affection'],
          'lastDailyClaim': legacyState['last_daily_claim'],
          'ownedBackgrounds': legacyState['owned_backgrounds'],
          'ownedPets': legacyState['owned_pets'],
          'activeBackground': legacyState['active_background'],
          'activePet': legacyState['active_pet'],
        });
      }
      await _persist();
    } catch (error) {
      persistenceError = error.toString();
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void _readCloudState(Map<String, dynamic> data) {
    _readState({
      'coins': data['coins'],
      'loginStreak': data['login_streak'],
      'petHunger': data['pet_hunger'],
      'petAffection': data['pet_affection'],
      'lastDailyClaim': data['last_daily_claim'],
      'ownedBackgrounds': data['owned_backgrounds'],
      'ownedPets': data['owned_pets'],
      'activeBackground': data['active_background'],
      'activePet': data['active_pet'],
    });
    adminFreePurchases = data['admin_free_purchases'] == true;
  }

  Future<Map<String, dynamic>> _applyCloudAction(
    String action, {
    Map<String, dynamic> payload = const {},
  }) async {
    final result = await _api.performEconomyAction(action, payload: payload);
    final state = result['economy'];
    if (state is! Map<String, dynamic>) {
      throw const FormatException('Supabase no devolvió el estado actualizado.');
    }
    _readCloudState(state);
    await _persist();
    persistenceError = null;
    notifyListeners();
    return result;
  }

"""
s = s[:i] + new_load + s[j:]
p.write_text(s, encoding="utf-8")

# Route every signed-in economy mutation through server-validated actions.
edit(
"mobile/lib/core/services/gisam_economy.dart",
"""  Future<int> claimDailyReward() async {
    if (!dailyRewardAvailable) return 0;
""",
"""  Future<int> claimDailyReward() async {
    if (_cloudMode) {
      final result = await _applyCloudAction('claim_daily');
      return (result['reward'] as num?)?.toInt() ?? 0;
    }
    if (!dailyRewardAvailable) return 0;
"""
)
edit(
"mobile/lib/core/services/gisam_economy.dart",
"""  Future<void> careForPet(String action) async {
    final oldHunger = petHunger;
""",
"""  Future<void> careForPet(String action) async {
    if (_cloudMode) {
      await _applyCloudAction('care', payload: {'care_action': action});
      switch (action) {
        case 'feed':
          showPetAction(GisamPetAction.eat);
        case 'play':
          showPetAction(GisamPetAction.play);
        case 'bath':
          showPetAction(GisamPetAction.bath);
      }
      return;
    }
    final oldHunger = petHunger;
"""
)
edit(
"mobile/lib/core/services/gisam_economy.dart",
"""  Future<void> selectBackground(String assetPath) async {
    if (!ownedBackgrounds.contains(assetPath)) {
""",
"""  Future<void> selectBackground(String assetPath) async {
    if (_cloudMode) {
      await _applyCloudAction(
        'select_background',
        payload: {'asset_path': assetPath},
      );
      return;
    }
    if (!ownedBackgrounds.contains(assetPath)) {
"""
)
edit(
"mobile/lib/core/services/gisam_economy.dart",
"""  Future<bool> buyBackground(GisamBackgroundOption option) async {
    if (ownedBackgrounds.contains(option.assetPath)) return false;
""",
"""  Future<bool> buyBackground(GisamBackgroundOption option) async {
    if (_cloudMode) {
      final result = await _applyCloudAction(
        'buy_background',
        payload: {'asset_path': option.assetPath},
      );
      return result['success'] == true;
    }
    if (ownedBackgrounds.contains(option.assetPath)) return false;
"""
)
edit(
"mobile/lib/core/services/gisam_economy.dart",
"""  Future<bool> adoptPet(GisamPetOption pet) async {
    if (ownedPets.contains(pet.id)) {
""",
"""  Future<bool> adoptPet(GisamPetOption pet) async {
    if (_cloudMode) {
      final result = await _applyCloudAction(
        'adopt_pet',
        payload: {'pet_id': pet.id},
      );
      return result['success'] == true || ownedPets.contains(pet.id);
    }
    if (ownedPets.contains(pet.id)) {
"""
)
edit(
"mobile/lib/core/services/gisam_economy.dart",
"""  Future<void> selectPet(String? petId) async {
    if (petId != null && !ownedPets.contains(petId)) {
""",
"""  Future<void> selectPet(String? petId) async {
    if (_cloudMode) {
      await _applyCloudAction(
        'select_pet',
        payload: {'pet_id': petId ?? ''},
      );
      return;
    }
    if (petId != null && !ownedPets.contains(petId)) {
"""
)
edit(
"mobile/lib/core/services/gisam_economy.dart",
"""  }) async {
    final completedBars = score ~/ 10;
""",
"""  }) async {
    if (_cloudMode) {
      final result = await _applyCloudAction(
        'complete_minigame',
        payload: {'score': score, 'round_id': roundId},
      );
      return (result['reward'] as num?)?.toInt() ?? 0;
    }
    final completedBars = score ~/ 10;
"""
)
print("Flutter economy now reads and writes signed-in user state through Supabase-backed API.")
