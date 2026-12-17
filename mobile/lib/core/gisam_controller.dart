import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/gisam_models.dart';
import 'services/api_service.dart';
import 'services/user_service.dart';

class GisamController extends ChangeNotifier {
  final ApiService api;
  final UserService users;

  GisamController({
    ApiService? api,
    UserService? users,
  })  : api = api ?? ApiService(),
        users = users ??
            UserService(
              baseUrl: ApiService.baseUrl,
            );

  String userId = '';

  GisamProgress progress = const GisamProgress();

  List<GisamMission> missions = [];

  List<dynamic> friends = [];

  bool loading = true;

  String? error;

  Future<void> init({String? initialUserId}) async {
    try {
      userId = initialUserId ?? await users.getUserId();

      await refreshProfile();
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> useUser(String nextUserId) async {
    userId = nextUserId;
    try {
      await refreshProfile();
      error = null;
    } catch (e) {
      error = e.toString();
      notifyListeners();
    }
  }

  Future<void> refreshProfile() async {
    if (userId == 'usuario_demo') {
      await _loadGuestProfile();
    } else {
      final data = await api.getProfile(userId);
      progress = GisamProgress.fromJson(data['progress']);
      missions = (data['missions'] as List<dynamic>)
          .map((e) => GisamMission.fromJson(e))
          .toList();
    }

    if (userId == 'usuario_demo') {
      friends = [];
    } else {
      friends = await api.getFriends(userId);
    }

    notifyListeners();
  }

  Future<Map<String, dynamic>> chat(
    String message, {
    String? emotion,
    double emotionConfidence = 0.0,
    String? conversationId,
  }) async {
    final chatUserId = userId;
    if (chatUserId == 'usuario_demo') {
      throw StateError('Inicia sesión con Google para usar el chat.');
    }
    final data = await api.sendMessage(
      chatUserId,
      message,
      emotion: emotion,
      emotionConfidence: emotionConfidence,
      conversationId: conversationId,
    );
    final persistenceWarnings = <String>[];
    try {
      // Keep mission credit attached to the account that sent the message,
      // even if the user signs out or switches accounts while the request is
      // still in flight.
      await api.completeMission(chatUserId, 'chat');
    } catch (error) {
      persistenceWarnings.add('No se registró el progreso del chat: $error');
    }

    if (userId == chatUserId) {
      try {
        await refreshProfile();
      } catch (error) {
        persistenceWarnings.add('No se actualizó el perfil: $error');
      }
    }

    return {
      ...data,
      if (persistenceWarnings.isNotEmpty)
        'persistence_warning': persistenceWarnings.join('\n'),
    };
  }

  Future<Map<String, dynamic>> chatStream(
    String message, {
    String? emotion,
    double emotionConfidence = 0.0,
    String? conversationId,
    required void Function(String chunk) onChunk,
  }) async {
    final chatUserId = userId;
    if (chatUserId == 'usuario_demo') {
      throw StateError('Inicia sesión con Google para usar el chat.');
    }
    final data = await api.sendMessageStream(
      chatUserId,
      message,
      emotion: emotion,
      emotionConfidence: emotionConfidence,
      conversationId: conversationId,
      onChunk: onChunk,
    );
    final warnings = <String>[];
    try {
      await api.completeMission(chatUserId, 'chat');
    } catch (error) {
      warnings.add('No se registró el progreso del chat: $error');
    }
    if (userId == chatUserId) {
      try {
        await refreshProfile();
      } catch (error) {
        warnings.add('No se actualizó el perfil: $error');
      }
    }
    return {
      ...data,
      if (warnings.isNotEmpty) 'persistence_warning': warnings.join('\\n'),
    };
  }

  Future<void> completeMission(
    String id,
  ) async {
    if (userId == 'usuario_demo') {
      await _completeGuestMission(id);
    } else {
      await api.completeMission(userId, id);
    }
    await refreshProfile();
  }

  Future<void> adminSetOwnProgress({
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
    String friendId,
  ) async {
    if (userId == 'usuario_demo') {
      throw StateError('Inicia sesión con Google para agregar amistades.');
    } else {
      await api.linkFriend(userId, friendId);
    }

    await refreshProfile();
  }

  static const _defaultMissions = [
    GisamMission(id: 'chat', title: 'Hablar con GISAM', xp: 50),
    GisamMission(id: 'tree', title: 'Cuidar el árbol', xp: 30),
    GisamMission(id: 'activity', title: 'Completar una actividad', xp: 40),
    GisamMission(id: 'music', title: 'Completar una pausa musical', xp: 20),
    GisamMission(id: 'breathing', title: 'Respirar conscientemente', xp: 25),
    GisamMission(id: 'diary', title: 'Escribir en tu diario', xp: 25),
    GisamMission(id: 'gratitude', title: 'Practicar la gratitud', xp: 25),
  ];

  Future<void> _loadGuestProfile() async {
    final preferences = await SharedPreferences.getInstance();
    progress = GisamProgress(
      level: preferences.getInt('guest_level') ?? 1,
      xp: preferences.getInt('guest_xp') ?? 0,
      xpRequired: preferences.getInt('guest_xp_required') ?? 1000,
      water: preferences.getInt('guest_water') ?? 50,
      health: preferences.getInt('guest_health') ?? 50,
      happiness: preferences.getInt('guest_happiness') ?? 50,
    );
    final completed =
        preferences.getStringList('guest_completed_missions')?.toSet() ?? {};
    missions = _defaultMissions
        .map((mission) => mission.copyWith(
              completed: completed.contains(mission.id),
            ))
        .toList(growable: false);
  }

  Future<void> _completeGuestMission(String id) async {
    final matchingMissions =
        missions.where((mission) => mission.id == id).toList();
    if (matchingMissions.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Misión desconocida');
    }
    final mission = matchingMissions.first;
    if (mission.completed) return;

    var xp = progress.xp + mission.xp;
    var level = progress.level;
    var requiredXp = progress.xpRequired;
    while (xp >= requiredXp) {
      xp -= requiredXp;
      level++;
      requiredXp = 1000 + (level - 1) * 250;
    }
    progress = progress.copyWith(
      level: level,
      xp: xp,
      xpRequired: requiredXp,
      water: id == 'tree' ? (progress.water + 10).clamp(0, 100).toInt() : null,
      health: id == 'tree' ? (progress.health + 3).clamp(0, 100).toInt() : null,
      happiness: id == 'chat'
          ? (progress.happiness + 4).clamp(0, 100).toInt()
          : id == 'music'
              ? (progress.happiness + 2).clamp(0, 100).toInt()
              : null,
    );
    missions = missions
        .map((item) => item.id == id ? item.copyWith(completed: true) : item)
        .toList(growable: false);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt('guest_level', progress.level);
    await preferences.setInt('guest_xp', progress.xp);
    await preferences.setInt('guest_xp_required', progress.xpRequired);
    await preferences.setInt('guest_water', progress.water);
    await preferences.setInt('guest_health', progress.health);
    await preferences.setInt('guest_happiness', progress.happiness);
    await preferences.setStringList(
      'guest_completed_missions',
      missions.where((item) => item.completed).map((item) => item.id).toList(),
    );
  }
}
