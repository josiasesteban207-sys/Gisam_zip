import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../backgrounds.dart';
import 'api_service.dart';

enum GisamPetAction {
  idle,
  walk,
  eat,
  sleep,
  happy,
  sad,
  play,
  bath,
  celebrate
}

class GisamPetOption {
  final String id;
  final String name;
  final String personality;
  final String sprite;
  final List<String> idleFrames;
  final List<String> walkFrames;
  final List<String> eatFrames;
  final List<String> sleepFrames;
  final List<String> playFrames;
  final List<String> bathFrames;
  final int price;
  final Duration idleFrameDuration;
  final Duration walkFrameDuration;
  final Duration actionFrameDuration;

  const GisamPetOption({
    required this.id,
    required this.name,
    required this.personality,
    required this.sprite,
    required this.idleFrames,
    required this.walkFrames,
    required this.eatFrames,
    required this.sleepFrames,
    required this.playFrames,
    required this.bathFrames,
    required this.price,
    this.idleFrameDuration = const Duration(milliseconds: 520),
    this.walkFrameDuration = const Duration(milliseconds: 180),
    this.actionFrameDuration = const Duration(milliseconds: 220),
  });

  bool get isVectorPet => const {'bunny', 'bird', 'dog', 'dragon', 'snake'}.contains(id);

  List<String> framesFor(GisamPetAction action) => switch (action) {
        GisamPetAction.idle => idleFrames,
        GisamPetAction.walk => walkFrames,
        GisamPetAction.eat => eatFrames,
        GisamPetAction.sleep => sleepFrames,
        GisamPetAction.happy || GisamPetAction.sad => const [],
        GisamPetAction.play => playFrames,
        GisamPetAction.celebrate => playFrames.length > 1 ? playFrames : idleFrames,
        GisamPetAction.bath => bathFrames,
      };

  bool supportsAnimation(GisamPetAction action) =>
      framesFor(action).length > 1 ||
      (isVectorPet && action != GisamPetAction.sleep);

  Duration sequenceDurationFor(GisamPetAction action) => isVectorPet
      ? switch (action) {
          GisamPetAction.walk => const Duration(milliseconds: 900),
          GisamPetAction.idle => const Duration(milliseconds: 1800),
          _ => const Duration(milliseconds: 1100),
        }
      : frameDurationFor(action) * framesFor(action).length;

  Duration frameDurationFor(GisamPetAction action) => switch (action) {
        GisamPetAction.idle => idleFrameDuration,
        GisamPetAction.walk => walkFrameDuration,
        _ => actionFrameDuration,
      };
}

enum GisamPetActionPriority { idle, spontaneous, activity, user }

/// Coordinates one pet action at a time and inserts long rests between walks.
class GisamPetStateMachine extends ChangeNotifier {
  GisamPetStateMachine({
    math.Random? random,
    Duration Function()? idlePauseDuration,
    Duration Function()? walkDuration,
  })  : _random = random ?? math.Random(),
        _idlePauseDuration = idlePauseDuration,
        _walkDuration = walkDuration;

  final math.Random _random;
  final Duration Function()? _idlePauseDuration;
  final Duration Function()? _walkDuration;
  Timer? _actionTimer;
  Timer? _wanderTimer;
  GisamPetOption? pet;
  GisamPetAction currentAction = GisamPetAction.idle;
  GisamPetAction previousAction = GisamPetAction.idle;
  GisamPetAction? nextAction;
  GisamPetActionPriority currentPriority = GisamPetActionPriority.idle;
  GisamPetActionPriority? nextPriority;
  Duration currentDuration = Duration.zero;
  int revision = 0;
  bool isWandering = false;

  void setPet(GisamPetOption? nextPet) {
    if (pet?.id == nextPet?.id) return;
    _actionTimer?.cancel();
    _wanderTimer?.cancel();
    pet = nextPet;
    previousAction = currentAction;
    currentAction = GisamPetAction.idle;
    currentPriority = GisamPetActionPriority.idle;
    nextAction = null;
    nextPriority = null;
    currentDuration = Duration.zero;
    revision++;
    if (isWandering) _scheduleNextWalk();
    notifyListeners();
  }

  bool request(
    GisamPetAction action, {
    GisamPetActionPriority priority = GisamPetActionPriority.user,
    Duration? duration,
  }) {
    if (action == GisamPetAction.idle) {
      return _requestIdle(priority);
    }
    final activePet = pet;
    if (activePet == null || !activePet.supportsAnimation(action)) return false;

    if (currentAction != GisamPetAction.idle &&
        priority.index < currentPriority.index) {
      return false;
    }
    if (currentAction != GisamPetAction.idle &&
        priority.index == currentPriority.index) {
      if (priority != GisamPetActionPriority.user || action == currentAction) {
        return false;
      }
      nextAction = action;
      nextPriority = priority;
      revision++;
      notifyListeners();
      return true;
    }

    _beginAction(
        action, priority, duration ?? activePet.sequenceDurationFor(action));
    return true;
  }

  bool _requestIdle(GisamPetActionPriority priority) {
    if (priority.index < currentPriority.index ||
        currentAction == GisamPetAction.idle) {
      return false;
    }
    _finishToIdle();
    return true;
  }

  void _beginAction(
    GisamPetAction action,
    GisamPetActionPriority priority,
    Duration duration,
  ) {
    _actionTimer?.cancel();
    _wanderTimer?.cancel();
    previousAction = currentAction;
    currentAction = action;
    currentPriority = priority;
    currentDuration = duration;
    nextAction = null;
    nextPriority = null;
    revision++;
    _actionTimer = Timer(duration, _completeAction);
    notifyListeners();
  }

  void _completeAction() {
    _actionTimer = null;
    final queuedAction = nextAction;
    final queuedPriority = nextPriority;
    if (queuedAction != null && queuedPriority != null) {
      final activePet = pet;
      if (activePet != null && activePet.supportsAnimation(queuedAction)) {
        _beginAction(
          queuedAction,
          queuedPriority,
          activePet.sequenceDurationFor(queuedAction),
        );
        return;
      }
    }
    _finishToIdle();
  }

  void _finishToIdle() {
    _actionTimer?.cancel();
    previousAction = currentAction;
    currentAction = GisamPetAction.idle;
    currentPriority = GisamPetActionPriority.idle;
    nextAction = null;
    nextPriority = null;
    currentDuration = Duration.zero;
    revision++;
    if (isWandering) _scheduleNextWalk();
    notifyListeners();
  }

  void startWandering() {
    if (pet?.supportsAnimation(GisamPetAction.walk) != true) return;
    isWandering = true;
    if (currentAction == GisamPetAction.idle) _scheduleNextWalk();
  }

  void stopWandering() {
    isWandering = false;
    _wanderTimer?.cancel();
    _wanderTimer = null;
    if (currentAction == GisamPetAction.walk &&
        currentPriority == GisamPetActionPriority.spontaneous) {
      _finishToIdle();
    }
  }

  void _scheduleNextWalk() {
    _wanderTimer?.cancel();
    final activePet = pet;
    if (!isWandering ||
        currentAction != GisamPetAction.idle ||
        activePet?.supportsAnimation(GisamPetAction.walk) != true) {
      return;
    }
    final pause = _idlePauseDuration?.call() ??
        Duration(milliseconds: 4200 + _random.nextInt(5000));
    currentDuration = pause;
    _wanderTimer = Timer(pause, () {
      final duration = _walkDuration?.call() ??
          Duration(milliseconds: 2500 + _random.nextInt(1700));
      request(
        GisamPetAction.walk,
        priority: GisamPetActionPriority.spontaneous,
        duration: duration,
      );
    });
  }

  @override
  void dispose() {
    _actionTimer?.cancel();
    _wanderTimer?.cancel();
    super.dispose();
  }
}

class GisamEconomy extends ChangeNotifier {
  GisamEconomy({bool cloudEnabled = false, ApiService? api})
      : _cloudEnabled = cloudEnabled,
        _api = api ?? ApiService() {
    petState.addListener(_onPetStateChanged);
  }
  final bool _cloudEnabled;
  final ApiService _api;
  bool _cloudMode = false;

  static final List<GisamPetOption> pets = List.unmodifiable([
    GisamPetOption(
      id: 'cat',
      name: 'Michi',
      personality: 'Curioso y juguetón',
      sprite: 'assets/themes/pets/mascotas/Gato/idle/theme 1.png',
      idleFrames: [
        'assets/themes/pets/mascotas/Gato/idle/theme 1.png',
        'assets/themes/pets/mascotas/Gato/idle/theme 2.png',
        'assets/themes/pets/mascotas/Gato/idle/theme 3.png',
        'assets/themes/pets/mascotas/Gato/idle/theme 4.png',
      ],
      walkFrames: _catFrames('caminar'),
      eatFrames: _catFrames('comer'),
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: _catFrames('bano'),
      price: 0,
    ),
    GisamPetOption(
      id: 'bunny',
      name: 'Nube',
      personality: 'Dulce, serena y curiosa',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 35,
    ),
    GisamPetOption(
      id: 'bird',
      name: 'Pipo',
      personality: 'Alegre y lleno de energía',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 50,
    ),
    GisamPetOption(
      id: 'dog',
      name: 'Kairo',
      personality: 'Leal, cariñoso y siempre dispuesto a jugar',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 45,
    ),
    GisamPetOption(
      id: 'dragon',
      name: 'Drakion',
      personality: 'Sabio, valiente y protector del jardín',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 90,
    ),
    GisamPetOption(
      id: 'snake',
      name: 'Sakura',
      personality: 'Tranquila, curiosa y llena de armonía',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 60,
    ),
  ]);

  static List<String> _catFrames(String action) {
    final folder = switch (action) {
      'caminar' => 'Caminata',
      'comer' => 'comer',
      'bano' => 'baño',
      _ => 'idle',
    };
    final count = action == 'caminar' ? 3 : 4;
    return List.generate(
      count,
      (index) =>
          'assets/themes/pets/mascotas/Gato/$folder/theme ${index + 1}${action == 'bano' && index == 2 ? ' ' : ''}.png',
      growable: false,
    );
  }

  String _userId = 'guest';
  int coins = 0;
  int loginStreak = 0;
  int petHunger = 70;
  int petAffection = 70;
  String? lastDailyClaim;
  Set<String> ownedBackgrounds = {GisamBackgrounds.defaultAssetPath};
  Set<String> ownedPets = {};
  String activeBackground = GisamBackgrounds.defaultAssetPath;
  String? activePet;
  bool isLoading = false;
  String? persistenceError;
  bool adminFreePurchases = false;

  Future<void> setAdminFreePurchases(bool enabled) async {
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
  final GisamPetStateMachine petState = GisamPetStateMachine();
  GisamPetAction get petAction => petState.currentAction;
  int get petActionRevision => petState.revision;

  /// Drives temporary visual reactions only; pet care stats remain unchanged.
  void showPetAction(
    GisamPetAction action, {
    GisamPetActionPriority priority = GisamPetActionPriority.user,
  }) {
    petState.request(action, priority: priority);
  }

  void startPetWandering() => petState.startWandering();
  void stopPetWandering() => petState.stopWandering();

  void _syncPetState() {
    final selected = pets.where((pet) => pet.id == activePet).toList();
    petState.setPet(selected.isEmpty ? null : selected.first);
  }

  @override
  void dispose() {
    petState.removeListener(_onPetStateChanged);
    petState.dispose();
    super.dispose();
  }

  Future<void> loadForUser(String userId) async {
    _userId = userId.isEmpty ? 'guest' : userId;
    _cloudMode = _cloudEnabled && _userId != 'guest' && _userId != 'usuario_demo';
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

  void _readState(Map<String, dynamic> data) {
    coins = (data['coins'] as num?)?.toInt() ?? 0;
    loginStreak = (data['loginStreak'] as num?)?.toInt() ?? 0;
    petHunger = ((data['petHunger'] as num?)?.toInt() ?? 70).clamp(0, 100);
    petAffection =
        ((data['petAffection'] as num?)?.toInt() ?? 70).clamp(0, 100);
    lastDailyClaim = data['lastDailyClaim'] as String?;
    ownedBackgrounds = {
      GisamBackgrounds.defaultAssetPath,
      ...((data['ownedBackgrounds'] as List<dynamic>?)?.whereType<String>() ??
          const <String>[]),
    };
    ownedPets =
        (data['ownedPets'] as List<dynamic>?)?.whereType<String>().toSet() ??
            {};
    final requestedBackground = data['activeBackground'] as String?;
    activeBackground = ownedBackgrounds.contains(requestedBackground)
        ? requestedBackground!
        : GisamBackgrounds.defaultAssetPath;
    final requestedPet = data['activePet'] as String?;
    activePet = ownedPets.contains(requestedPet) &&
            pets.any((pet) => pet.id == requestedPet)
        ? requestedPet
        : null;
    _syncPetState();
  }

  String _key(String field) => 'gisam_${_userId}_$field';

  Future<void> _persist() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_key('coins'), coins);
    await preferences.setInt(_key('loginStreak'), loginStreak);
    await preferences.setInt(_key('petHunger'), petHunger);
    await preferences.setInt(_key('petAffection'), petAffection);
    if (lastDailyClaim != null) {
      await preferences.setString(_key('lastDailyClaim'), lastDailyClaim!);
    } else {
      await preferences.remove(_key('lastDailyClaim'));
    }
    await preferences.setStringList(
        _key('backgrounds'), ownedBackgrounds.toList());
    await preferences.setStringList(_key('pets'), ownedPets.toList());
    await preferences.setString(_key('activeBackground'), activeBackground);
    if (activePet case final pet?) {
      await preferences.setString(_key('activePet'), pet);
    } else {
      await preferences.remove(_key('activePet'));
    }
  }

  String get _todayKey {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  bool get dailyRewardAvailable => lastDailyClaim != _todayKey;

  int get dailyRewardAmount => 15 + (loginStreak.clamp(0, 6) * 5);

  Future<int> claimDailyReward() async {
    if (_cloudMode) {
      final result = await _applyCloudAction('claim_daily');
      return (result['reward'] as num?)?.toInt() ?? 0;
    }
    if (!dailyRewardAvailable) return 0;
    final today = DateTime.now();
    final yesterday = today.subtract(const Duration(days: 1));
    final yesterdayKey =
        '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
    loginStreak = lastDailyClaim == yesterdayKey ? loginStreak + 1 : 1;
    final reward = dailyRewardAmount;
    coins += reward;
    lastDailyClaim = _todayKey;
    await _persist();
    notifyListeners();
    return reward;
  }

  Future<void> careForPet(String action) async {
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
    final oldAffection = petAffection;
    if (action == 'feed') {
      if (coins < 5) {
        throw StateError('Necesitas 5 monedas para alimentar a tu mascota.');
      }
      coins -= 5;
      petHunger = (petHunger + 25).clamp(0, 100);
      showPetAction(GisamPetAction.eat);
    } else if (action == 'play') {
      petAffection = (petAffection + 15).clamp(0, 100);
      showPetAction(GisamPetAction.play);
    } else if (action == 'bath') {
      petHunger = (petHunger - 3).clamp(0, 100);
      petAffection = (petAffection + 8).clamp(0, 100);
      showPetAction(GisamPetAction.bath);
    }
    try {
      await _persist();
      notifyListeners();
    } catch (_) {
      petHunger = oldHunger;
      petAffection = oldAffection;
      rethrow;
    }
  }

  Future<void> selectBackground(String assetPath) async {
    if (_cloudMode) {
      await _applyCloudAction(
        'select_background',
        payload: {'asset_path': assetPath},
      );
      return;
    }
    if (!ownedBackgrounds.contains(assetPath)) {
      throw StateError('Este fondo todavía no se ha desbloqueado.');
    }
    final previous = activeBackground;
    activeBackground = assetPath;
    try {
      await _persist();
      persistenceError = null;
      notifyListeners();
    } catch (error) {
      activeBackground = previous;
      persistenceError = error.toString();
      rethrow;
    }
  }

  Future<bool> buyBackground(GisamBackgroundOption option) async {
    if (_cloudMode) {
      final result = await _applyCloudAction(
        'buy_background',
        payload: {'asset_path': option.assetPath},
      );
      return result['success'] == true;
    }
    if (ownedBackgrounds.contains(option.assetPath)) return false;
    if (!adminFreePurchases && coins < option.price) return false;
    final oldCoins = coins;
    if (!adminFreePurchases) coins -= option.price;
    ownedBackgrounds = {...ownedBackgrounds, option.assetPath};
    try {
      await _persist();
      persistenceError = null;
      notifyListeners();
      return true;
    } catch (error) {
      coins = oldCoins;
      ownedBackgrounds = {...ownedBackgrounds}..remove(option.assetPath);
      persistenceError = error.toString();
      rethrow;
    }
  }

  Future<bool> adoptPet(GisamPetOption pet) async {
    if (_cloudMode) {
      final result = await _applyCloudAction(
        'adopt_pet',
        payload: {'pet_id': pet.id},
      );
      return result['success'] == true || ownedPets.contains(pet.id);
    }
    if (ownedPets.contains(pet.id)) {
      activePet = pet.id;
      _syncPetState();
      await _persist();
      notifyListeners();
      return true;
    }
    if (!adminFreePurchases && coins < pet.price) return false;
    final oldCoins = coins;
    if (!adminFreePurchases) coins -= pet.price;
    ownedPets = {...ownedPets, pet.id};
    activePet = pet.id;
    _syncPetState();
    try {
      await _persist();
      persistenceError = null;
      notifyListeners();
      return true;
    } catch (error) {
      coins = oldCoins;
      ownedPets = {...ownedPets}..remove(pet.id);
      activePet = null;
      persistenceError = error.toString();
      rethrow;
    }
  }

  Future<void> selectPet(String? petId) async {
    if (_cloudMode) {
      await _applyCloudAction(
        'select_pet',
        payload: {'pet_id': petId ?? ''},
      );
      return;
    }
    if (petId != null && !ownedPets.contains(petId)) {
      throw StateError('Primero debes adoptar esta mascota.');
    }
    final previous = activePet;
    activePet = petId;
    _syncPetState();
    try {
      await _persist();
      notifyListeners();
    } catch (error) {
      activePet = previous;
      persistenceError = error.toString();
      rethrow;
    }
  }

  Future<String> startMiniGame() async {
    final nonce = math.Random.secure().nextInt(1 << 32);
    return 'gisam-${DateTime.now().microsecondsSinceEpoch}-$nonce';
  }

  void _onPetStateChanged() => notifyListeners();

  Future<int> completeMiniGame({
    required int score,
    required String roundId,
  }) async {
    if (_cloudMode) {
      final result = await _applyCloudAction(
        'complete_minigame',
        payload: {'score': score, 'round_id': roundId},
      );
      return (result['reward'] as num?)?.toInt() ?? 0;
    }
    final completedBars = score ~/ 10;
    final reward = score < 5
        ? 0
        : score < 10
            ? 8
            : (15 + (completedBars > 1 ? completedBars - 1 : 0) * 5)
                .clamp(0, 75)
                .toInt();
    if (reward == 0) return 0;
    coins += reward;
    try {
      await _persist();
      persistenceError = null;
      notifyListeners();
      return reward;
    } catch (error) {
      coins -= reward;
      persistenceError = error.toString();
      rethrow;
    }
  }
}

